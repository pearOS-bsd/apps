/* Journal (com.apple.journal) as a program on the Mac's AppKit.  On the Mac VM (2026-12-17) the original starts with its menu bar
 * (Journal, File, Edit, Format, View, Entry, Window, Help) and no window of its own: no journal could be opened there (the entries
 * live in the original's store, which needs the account and its sync service).  This program shows exactly that: the same menus and
 * keys (MenuSpecData.h), dimmed where nothing can act, and no window.  Entries, the timeline, suggestions and the editor are not
 * written.  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface JNApp : NSObject <NSApplicationDelegate>
@end
@implementation JNApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Journal", @{}, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	[NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; JNApp *d = [JNApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
