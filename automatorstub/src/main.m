/* Automator Application Stub (com.apple.Automator.Automator-Application-Stub): the stub every Automator "Application" is copied from; started on its own
 * (no workflow inside) it shows one critical alert panel, measured on the Mac VM (macOS 26.7.2, 2026-12-18): 260 x 227, the caution icon with the
 * Automator badge, the bold text `The document “<bundle name>.app” could not be opened because it is damaged or incomplete.` (no separate
 * informative text), one OK button.  OK quits.  The icon is the system stub's icon (read at run time) with the caution badge AppKit adds.
 * Not done: running the workflow of a real Automator application (needs the Automator runtime: Automator.framework / AMWorkflow).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"

@interface AppDelegate : NSObject <NSApplicationDelegate> @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleCritical;
	NSString *name = NSBundle.mainBundle.bundlePath.lastPathComponent; if (!name.length) name = @"Automator Application Stub.app";
	a.messageText = [NSString stringWithFormat: @"The document “%@” could not be opened because it is damaged or incomplete.", name];
	[a addButtonWithTitle: @"OK"];
	NSImage *i = PearSystemIcon(@"Automator Application Stub"); if (i) NSApp.applicationIconImage = i;
	[NSApp activateIgnoringOtherApps: YES]; [a runModal]; [NSApp terminate: nil];
}
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
