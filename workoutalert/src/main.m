/* WorkoutAlert-Mac (com.apple.WorkoutAlert-Mac 1.0): handles `com.apple.workout` files.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18) when started
 * with no file: one alert panel 260 x 234 (layer 8): the app icon, "Cannot Open Workout", "This workout cannot be opened on this device because the file
 * format is unsupported.", one OK button (the default); menus: app, Edit, View, Window, Help.  OK quits.  The texts come from the system app's
 * WorkoutAlertMac.loctable at run time (the English ones are the fallback); the icon is the system app's icon.
 * Not done: opening a real workout file (the original reads the `com.apple.workout` format; the Mac VM has no such file to observe).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"

@interface AppDelegate : NSObject <NSApplicationDelegate> @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSAlert *a = [NSAlert new];
	a.messageText = PearSystemString(@"WorkoutAlert-Mac", @"WorkoutAlertMac", @"WINDOW_TITLE", @"Cannot Open Workout");
	a.informativeText = PearSystemString(@"WorkoutAlert-Mac", @"WorkoutAlertMac", @"WINDOW_DESCRIPTION", @"This workout cannot be opened on this device because the file format is unsupported.");
	[a addButtonWithTitle: PearSystemString(@"WorkoutAlert-Mac", @"WorkoutAlertMac", @"WINDOW_BUTTON_MESSAGE", @"OK")];
	NSImage *i = PearSystemIcon(@"WorkoutAlert-Mac"); if (i) a.icon = i;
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
