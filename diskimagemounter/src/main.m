/* DiskImageMounter (com.apple.DiskImageMounter) as a program on the Mac's AppKit: an agent without a Dock tile or a window of its own that
 * attaches the disk images it is asked to open (dmg, udif, img, iso, toast, cdr, dvdr, sparseimage, sparsebundle ...) with hdiutil attach, as the original does through
 * diskimages-helper, and shows the alert when an image cannot be opened.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>

@interface DMController : NSObject <NSApplicationDelegate>
@property (strong) dispatch_queue_t queue; @property int pending;
@end
@implementation DMController
- (instancetype)init { self = [super init]; _queue = dispatch_queue_create("diskimagemounter", DISPATCH_QUEUE_CONCURRENT); return self; }
- (void)application: (NSApplication *)app openFiles: (NSArray<NSString *> *)files {
	self.pending += (int)files.count;
	for (NSString *f in files) dispatch_async(self.queue, ^{
		NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/hdiutil"]; t.arguments = @[ @"attach", @"-plist", @"-autoopen", f ]; NSPipe *err = [NSPipe pipe]; t.standardOutput = NSFileHandle.fileHandleWithNullDevice; t.standardError = err;
		BOOL ok = [t launchAndReturnError: nil]; NSData *ed = ok ? [err.fileHandleForReading readDataToEndOfFile] : nil; if (ok) [t waitUntilExit];
		NSString *msg = ok && t.terminationStatus ? [[NSString alloc] initWithData: ed encoding: NSUTF8StringEncoding] : nil; BOOL failed = !ok || t.terminationStatus != 0;
		dispatch_async(dispatch_get_main_queue(), ^{
			if (failed) { NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: @"The disk image “%@” couldn’t be opened.", f.lastPathComponent]; a.informativeText = [msg stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @""; a.alertStyle = NSAlertStyleWarning; [a addButtonWithTitle: @"Eject"]; [a runModal]; }
			if (--self.pending == 0) [NSApp terminate: nil];
		});
	});
	[app replyToOpenOrPrint: NSApplicationDelegateReplySuccess];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (void)applicationDidFinishLaunching: (NSNotification *)n { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (self.pending == 0) [NSApp terminate: nil]; }); }
@end

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; DMController *c = [DMController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		[app run];
	}
	return 0;
}
