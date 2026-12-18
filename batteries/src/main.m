/* Batteries (com.apple.Batteries 1.0, an iPad app run on the Mac, Dock tag "hidden", NSUserActivity ViewPossibleDevicesIntent): at launch one window
 * "Batteries", 1024 x 705 at (128,30), titled, with close, minimise and full-screen buttons and NOTHING in it: the accessibility tree is a chain of
 * five empty groups (iOSContentGroup) and no control.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18, no battery or accessory paired).  Menus:
 * Batteries, File (New Window, Close, Close All, Duplicate, Move, Rename, Export As), Edit, View (tab items, Enter Full Screen), Window, Help.
 * Ours: the same empty window and menus.  The original is the host of the batteries widget (BatteriesAvocadoWidgetExtension) and of the
 * ViewPossibleDevicesIntent: the window never shows more on the VM, so nothing is invented here.
 * Not done: the device list (needs accessory battery data), the widget extension, the intent.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"

static const char *kMenu =
"MENU \"Batteries\"\n"
"  \"About Batteries\"\n"
"  null\n"
"  \"Hide Batteries\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Batteries\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"New Window\" key=\"N\" mods=0\n"
"  null\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  null\n"
"  \"Duplicate\"\n"
"  \"Move\"\n"
"  \"Rename…\"\n"
"  \"Export As…\"\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"View\"\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"Batteries Help\" key=\"?\" mods=0\n";

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSMutableArray *wins; @end
@implementation AppDelegate
- (void)newWindow: (id)s {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 65, 1024, 705) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Batteries"; w.titlebarSeparatorStyle = NSTitlebarSeparatorStyleNone; w.releasedWhenClosed = NO; [self.wins addObject: w]; [w makeKeyAndOrderFront: nil];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n { self.wins = [NSMutableArray array]; [self newWindow: nil]; [NSApp activateIgnoringOtherApps: YES]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		AppDelegate *d = [AppDelegate new];
		app.mainMenu = MSBuild(kMenu, @"Batteries", @{@"New Window": @"newWindow:", @"Close": @"performClose:"}, d, nil);
		app.delegate = d; [app run];
	}
	return 0;
}
