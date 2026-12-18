/* UnmountAssistantAgent (com.apple.UnmountAssistantAgent): "The disk wasn't ejected because one or more programs may be using it".
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18; Finder asked to eject a disk image that a process had its cwd on; AX tree, screen dump):
 *   standard window 507 x 177 at (386, 161), no title bar buttons; disk icon 66 x 66 at (19, 51); bold text 13 pt at (91, 51) 397 x 34
 *   "The disk “BusyVol” wasn't ejected because one or more programs may be using it."; second line 11 pt at (91, 91): "To eject the disk
 *   immediately, click the Force Eject button."; bottom row at y 132: Help (19, 134, 26 x 24), busy indicator (52, 138, 16 x 16) and "Trying to eject" (75, 137),
 *   Cancel (272, 132, 105 x 26), "Force Eject…" (383, 132, 105 x 26).  The texts are keys of the system app's Localizable.loctable (VOLUME_IN_USE,
 *   VOLUME_IN_USE_BY_*, QUIT_*_INFO, TRYING_TO_EJECT, FORCE_EJECT, VOLUME_FORCE_EJECT, CONFIRM_FORCEEJECT_INFO, CONFIRM_FORCE, VOLUME_WAS_EJECTED).
 * Mach services of the Mac job: com.apple.unmountassistant.useragent (this) and .sysagent (UASysAgent); their XPC messages were NOT captured, so this
 * program is started with  --volume /Volumes/NAME  (what a client such as Finder or our diskarbitrationd's user would pass).
 * It really unmounts through DiskArbitration (DADiskUnmount, then DADiskEject of the whole disk) every 2 seconds while the window is up, lists the GUI
 * applications that have files open on the volume (proc_listpidspath), and Force Eject… asks for confirmation and unmounts with kDADiskUnmountOptionForce.
 * Not done: the other-users / file sharing / disk image variants of the text, the Sharing Preferences button, the Finder action case.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <DiskArbitration/DiskArbitration.h>
#include <libproc.h>
#import "SystemBundle.h"

static NSString *T(NSString *key, NSString *fb) { return PearBundleString(@"/System/Library/CoreServices/UnmountAssistantAgent.app", @"Localizable", key, fb); }

@interface UAView : NSView @end
@implementation UAView - (BOOL)isFlipped { return YES; } @end

@interface UA : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) NSString *path, *name; @property (nonatomic) DASessionRef session;
@property (strong) NSTextField *head, *info, *status; @property (strong) NSProgressIndicator *spin; @property (strong) NSButton *force; @property (strong) NSTimer *timer;
@property (nonatomic) BOOL forcing, done;
- (void)failed;
@end

static void UnmountDone(DADiskRef disk, DADissenterRef dissenter, void *ctx);
static void EjectDone(DADiskRef disk, DADissenterRef dissenter, void *ctx) {
	UA *u = (__bridge UA *)ctx;
	dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate: u]; });   /* ejected (or not ejectable: the volume is unmounted all the same) */
}
static void UnmountDone(DADiskRef disk, DADissenterRef dissenter, void *ctx) {
	UA *u = (__bridge UA *)ctx;
	if (dissenter) { dispatch_async(dispatch_get_main_queue(), ^{ [u failed]; }); return; }
	DADiskRef whole = DADiskCopyWholeDisk(disk);
	if (whole) { DADiskEject(whole, kDADiskEjectOptionDefault, EjectDone, ctx); CFRelease(whole); }
	else dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate: u]; });
}

@implementation UA
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments;
	for (NSUInteger i = 1; i + 1 < a.count; i++) if ([a[i] isEqual: @"--volume"]) self.path = a[i + 1];
	if (!self.path) { fprintf(stderr, "usage: UnmountAssistantAgent --volume /Volumes/NAME\n"); exit(2); }
	self.name = [[NSFileManager defaultManager] displayNameAtPath: self.path];
	self.session = DASessionCreate(kCFAllocatorDefault); DASessionScheduleWithRunLoop(self.session, CFRunLoopGetMain(), kCFRunLoopCommonModes);
	[self build]; [self refreshText];
	self.timer = [NSTimer scheduledTimerWithTimeInterval: 2 target: self selector: @selector(attempt) userInfo: nil repeats: YES];
	[self attempt];
}
static NSString *Fmt(NSString *f, NSArray *args) {
	NSString *s = f;
	for (NSUInteger i = 0; i < args.count; i++) { s = [s stringByReplacingOccurrencesOfString: [NSString stringWithFormat: @"%%%lu$@", (unsigned long)i + 1] withString: args[i]]; }
	return [s stringByReplacingOccurrencesOfString: @"%@" withString: args.firstObject ?: @""];
}
- (NSArray<NSString *> *)guiUsers {   /* names of the regular applications that have a file open on the volume */
	int cnt = proc_listpidspath(PROC_ALL_PIDS, 0, self.path.fileSystemRepresentation, 0, NULL, 0); if (cnt <= 0) return @[];
	pid_t *pids = calloc((size_t)cnt + 64, sizeof(pid_t));
	cnt = proc_listpidspath(PROC_ALL_PIDS, 0, self.path.fileSystemRepresentation, 0, pids, (int)(((size_t)cnt + 64) * sizeof(pid_t)));
	NSMutableOrderedSet *names = [NSMutableOrderedSet orderedSet];
	for (int i = 0; i < cnt / (int)sizeof(pid_t); i++) {
		NSRunningApplication *r = [NSRunningApplication runningApplicationWithProcessIdentifier: pids[i]];
		if (r && r.activationPolicy == NSApplicationActivationPolicyRegular && r.localizedName) [names addObject: r.localizedName];
	}
	free(pids); return names.array;
}
- (void)refreshText {
	NSArray *g = [self guiUsers]; NSString *h, *i;
	if (g.count == 0) { h = Fmt(T(@"VOLUME_IN_USE", @"The disk “%@” wasn’t ejected because one or more programs may be using it."), @[self.name]); i = T(@"TRYING_TO_EJECT_INFO", @"To eject the disk immediately, click the Force Eject button."); }
	else if (g.count == 1) { h = Fmt(T(@"VOLUME_IN_USE_BY_1GUIPROC", @"The disk “%1$@” couldn’t be ejected because “%2$@” is using it."), @[self.name, g[0]]); i = T(@"QUIT_ONE_INFO", @"Quit that application and try to eject the disk again."); }
	else if (g.count == 2) { h = Fmt(T(@"VOLUME_IN_USE_BY_2GUIPROCS", @"The disk “%1$@” couldn’t be ejected because “%2$@” and “%3$@” are using it."), @[self.name, g[0], g[1]]); i = T(@"QUIT_MULTIPLE_INFO", @"Quit those applications and try to eject the disk again."); }
	else { h = Fmt(T(@"VOLUME_IN_USE_BY_3GUIPROCS", @"The disk “%1$@” couldn’t be ejected because “%2$@” and other applications are using it."), @[self.name, g[0]]); i = T(@"QUIT_MULTIPLE_INFO", @"Quit those applications and try to eject the disk again."); }
	self.head.stringValue = h; self.info.stringValue = i;
}
- (void)attempt {
	if (self.forcing) return;
	DADiskRef d = DADiskCreateFromVolumePath(kCFAllocatorDefault, self.session, (__bridge CFURLRef)[NSURL fileURLWithPath: self.path]);
	if (!d) { [NSApp terminate: nil]; return; }   /* already gone */
	DADiskUnmount(d, kDADiskUnmountOptionDefault, UnmountDone, (__bridge void *)self); CFRelease(d);
}
- (void)failed { if (!self.forcing) [self refreshText]; }
static NSButton *Btn(NSString *t, NSRect f, id target, SEL a) { NSButton *b = [NSButton buttonWithTitle: t target: target action: a]; b.frame = NSInsetRect(f, 1, 1); b.bezelStyle = NSBezelStyleRounded; return b; }
- (void)build {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(386, 800 - 161 - 177, 507, 177) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win = w; w.releasedWhenClosed = NO;
	for (NSWindowButton k = NSWindowCloseButton; k <= NSWindowZoomButton; k++) [w standardWindowButton: k].hidden = YES;
	UAView *v = [[UAView alloc] initWithFrame: NSMakeRect(0, 0, 507, 177)]; w.contentView = v;
	NSImageView *ic = [[NSImageView alloc] initWithFrame: NSMakeRect(20, 52, 64, 64)]; ic.image = [[NSWorkspace sharedWorkspace] iconForFile: self.path]; [v addSubview: ic];
	self.head = [NSTextField wrappingLabelWithString: @""]; self.head.font = [NSFont boldSystemFontOfSize: 13]; self.head.frame = NSMakeRect(91, 51, 397, 34); [v addSubview: self.head];
	self.info = [NSTextField wrappingLabelWithString: @""]; self.info.font = [NSFont systemFontOfSize: 11]; self.info.frame = NSMakeRect(91, 91, 397, 16); [v addSubview: self.info];
	NSButton *help = [NSButton buttonWithTitle: @"" target: self action: @selector(help:)]; help.bezelStyle = NSBezelStyleHelpButton; help.frame = NSMakeRect(20, 135, 24, 22); [v addSubview: help];
	self.spin = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(52, 138, 16, 16)]; self.spin.style = NSProgressIndicatorStyleSpinning; self.spin.indeterminate = YES; [self.spin startAnimation: nil]; [v addSubview: self.spin];
	self.status = [NSTextField labelWithString: T(@"TRYING_TO_EJECT", @"Trying to eject")]; self.status.frame = NSMakeRect(75, 137, 89, 18); [v addSubview: self.status];
	[v addSubview: Btn(T(@"CANCEL", @"Cancel"), NSMakeRect(272, 132, 105, 26), self, @selector(cancel:))];
	self.force = Btn(T(@"FORCE_EJECT", @"Force Eject…"), NSMakeRect(383, 132, 105, 26), self, @selector(force:)); [v addSubview: self.force];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)help: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mh27944"]]; }
- (void)cancel: (id)s { [NSApp terminate: nil]; }
- (void)force: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = Fmt(T(@"VOLUME_FORCE_EJECT", @"Are you sure you want to eject “%@”?"), @[self.name]);
	a.informativeText = T(@"CONFIRM_FORCEEJECT_INFO", @"Ejecting the disk might cause problems with the disk or the information on it.");
	[a addButtonWithTitle: T(@"CANCEL", @"Cancel")]; [a addButtonWithTitle: T(@"CONFIRM_FORCE", @"Force Eject")];
	[a beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse r) {
		if (r != NSAlertSecondButtonReturn) return;
		self.forcing = YES;
		DADiskRef d = DADiskCreateFromVolumePath(kCFAllocatorDefault, self.session, (__bridge CFURLRef)[NSURL fileURLWithPath: self.path]);
		if (d) { DADiskUnmount(d, kDADiskUnmountOptionForce, UnmountDone, (__bridge void *)self); CFRelease(d); }
	}];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; UA *d = [UA new]; app.delegate = d; [app run]; }
	return 0;
}
