/* Automator Installer (com.apple.AutomatorInstaller) as a program on the Mac's AppKit.  The original is an LSUIElement application with no window
 * that takes the .workflow files it is asked to open (its document type, handler rank Owner).  From its strings (AMIAppDelegate): a URL that is not a
 * file URL is refused ("Can't open non-file URL"), a file whose type is not a workflow is refused ("... which is not a Workflow"), a workflow is
 * opened with the Automator application (openURLs:withApplicationAtURL:), a failure is shown with presentError:, and a timer ends the process.
 * Not written: the install of plugin-type workflows (Service, Folder Action, Print / Image Capture plug-ins ...) into ~/Library, which the original does
 * through Automator.framework's private plugin API; ours opens every workflow in Automator.  The timer's period of the original read from the Mac VM log: the process ended 5 s after launch (5 s here).
 * Written for pearOS (docs/development/apps/automatorinstaller.md). */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface AIApp : NSObject <NSApplicationDelegate>
@property (strong) NSTimer *shutdownTimer; @property int pending;
@end
@implementation AIApp
- (void)arm { [self.shutdownTimer invalidate]; self.shutdownTimer = [NSTimer scheduledTimerWithTimeInterval: 3 target: self selector: @selector(shutdown:) userInfo: nil repeats: NO]; [NSRunLoop.currentRunLoop addTimer: self.shutdownTimer forMode: NSRunLoopCommonModes]; }
- (void)shutdown: (NSTimer *)t { if (self.pending == 0) [NSApp terminate: nil]; else [self arm]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n { [self arm]; }
+ (BOOL)isWorkflow: (NSURL *)u {
	if (!u.isFileURL) { NSLog(@"Can't open non-file URL: %@!", u); return NO; }
	NSString *uti = nil; NSError *e = nil; UTType *t = [UTType typeWithFilenameExtension: u.pathExtension]; UTType *wf = [UTType typeWithIdentifier: @"com.apple.automator-workflow"];
	NSURLResourceKey k = NSURLContentTypeKey; id v = nil; if ([u getResourceValue: &v forKey: k error: &e] && v) t = v; uti = t.identifier;
	BOOL byExt = [u.pathExtension.lowercaseString isEqualToString: @"workflow"];
	if (!byExt && (!t || !wf || ![t conformsToType: wf])) { NSLog(@"URL %@ has UTI %@, which is not a Workflow.", u, uti); return NO; }
	return YES;
}
- (void)application: (NSApplication *)app openURLs: (NSArray<NSURL *> *)urls {
	NSURL *am = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier: @"com.apple.Automator"];
	for (NSURL *u in urls) {
		if (![AIApp isWorkflow: u]) continue;
		NSLog(@"Opening URL: %@", u); self.pending++;
		[NSWorkspace.sharedWorkspace openURLs: @[ u ] withApplicationAtURL: am configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: ^(NSRunningApplication *a, NSError *err) {
			dispatch_async(dispatch_get_main_queue(), ^{ if (err) { NSLog(@"Couldn't open URL %@ with Automator app @ %@: %@!", u, am, err); [NSApp activateIgnoringOtherApps: YES]; [NSApp presentError: err]; } self.pending--; [self arm]; });
		}];
	}
	[self arm];
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AIApp *d = [AIApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {
			NSURL *wf = [NSURL fileURLWithPath: @"/tmp/x.workflow"], *tx = [NSURL fileURLWithPath: @"/tmp/x.txt"], *web = [NSURL URLWithString: @"https://example.com/x.workflow"];
			BOOL ok = [AIApp isWorkflow: wf] && ![AIApp isWorkflow: tx] && ![AIApp isWorkflow: web]; printf("automatorinstaller selftest %s\n", ok ? "ok" : "FAILED"); return ok ? 0 : 1;
		}
		[app run];
	}
	return 0;
}
