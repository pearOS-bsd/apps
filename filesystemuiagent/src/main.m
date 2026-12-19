/* FileSystemUIAgent (com.apple.FileSystemUIAgent; job com.apple.FilesystemUI, inside KernelEventAgent.bundle): "The disk you attached was not readable by this computer."
 * MEASURED on the Mac VM (macOS 26.7.2, 2026-12-19): a 64 MB ext4 image attached as a USB mass storage device through QMP (blockdev-add + device_add usb-storage) raised an
 * alert of this agent about 10 s later: caution triangle, bold "The disk you attached was not readable by this computer.", three buttons stacked: "Eject" (default),
 * "Initialize…", "Ignore"; window about 260 x 260 at (510, 123) (read from the screen dump; its AX tree was not read).  Picture filesystemuiagent-window.png.
 * Eject asks DiskArbitration to eject the disk; Initialize… opens Disk Utility (the Mac opens it with the disk selected, not done here); Ignore quits.
 * Started as  FileSystemUIAgent --disk /dev/diskN  (what the unreadable-disk event of our d/darwin/diskarbitrationd would pass: not wired).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <DiskArbitration/DiskArbitration.h>

static void EjectDone(DADiskRef d, DADissenterRef x, void *c) { dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate: nil]; }); }

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *dev = nil; for (int i = 1; i + 1 < argc; i++) if (!strcmp(argv[i], "--disk")) dev = @(argv[i + 1]);
		if (!dev) { fprintf(stderr, "usage: FileSystemUIAgent --disk /dev/diskN\n"); return 2; }
		NSAlert *al = [NSAlert new]; al.alertStyle = NSAlertStyleCritical; al.messageText = @"The disk you attached was not readable by this computer.";
		al.icon = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/AlertCautionBadgeIcon.icns"] ?: [NSImage imageNamed: NSImageNameCaution];
		[al addButtonWithTitle: @"Eject"]; [al addButtonWithTitle: @"Initialize…"]; [al addButtonWithTitle: @"Ignore"];
		[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole]; [NSApp activateIgnoringOtherApps: YES];
		NSModalResponse r = [al runModal];
		if (r == NSAlertFirstButtonReturn) {
			DASessionRef s = DASessionCreate(kCFAllocatorDefault); DASessionScheduleWithRunLoop(s, CFRunLoopGetMain(), kCFRunLoopCommonModes);
			DADiskRef d = DADiskCreateFromBSDName(kCFAllocatorDefault, s, [dev stringByReplacingOccurrencesOfString: @"/dev/" withString: @""].UTF8String);
			if (d) { DADiskEject(d, kDADiskEjectOptionDefault, EjectDone, NULL); [app run]; } else fprintf(stderr, "FileSystemUIAgent: no such disk %s\n", dev.UTF8String);
		} else if (r == NSAlertSecondButtonReturn) [[NSWorkspace sharedWorkspace] launchApplication: @"Disk Utility"];
	}
	return 0;
}
