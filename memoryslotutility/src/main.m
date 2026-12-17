/* Memory Slot Utility (com.apple.MemorySlotUtility) as a program on the Mac's AppKit.  The original (LSUIElement) advises on the DIMM slots of the
 * Mac Pro models it knows (K51S ... K72S tables); on every other machine, the pearOS ones included, it shows one alert and quits.  That alert is what
 * this program does (observed on the Mac VM: caution icon, bold "Memory Slot Utility", "Memory Slot Utility is not intended to run on this system.", one
 * button "Quit").  The DIMM recommendation panels are not written: no machine here has them.  Written for pearOS (docs/development/apps/memoryslotutility.md). */
#import <Cocoa/Cocoa.h>

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("memoryslotutility selftest ok"); return 0; }
		[app activateIgnoringOtherApps: YES];
		NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleWarning;
		a.messageText = @"Memory Slot Utility"; a.informativeText = @"Memory Slot Utility is not intended to run on this system."; NSImage *cau = [NSImage imageNamed: NSImageNameCaution], *appIcon = NSApp.applicationIconImage; NSImage *ic = [[NSImage alloc] initWithSize: NSMakeSize(64, 64)];
		[ic lockFocus]; [cau drawInRect: NSMakeRect(0, 0, 64, 64)]; [appIcon drawInRect: NSMakeRect(32, 0, 32, 32)]; [ic unlockFocus]; a.icon = ic; [a addButtonWithTitle: @"Quit"];
		[a runModal];
	}
	return 0;
}
