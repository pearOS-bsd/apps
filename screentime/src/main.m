/* Screen Time (com.apple.ScreenTimeWidgetApplication) as a program on the Mac's AppKit.  The original, started by itself on macOS 26.7.2 (Mac VM, 2026-12-18), opens one empty 1024x705 window titled "Screen Time" at (128,30) with the menus Screen Time, File, Edit, Format, View, Window and Help; the widget content is drawn by the widget extension, not by the app.  This is the same empty window; no usage data is invented.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *window; @end
@implementation AppDel
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1024, 705) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Screen Time"; w.releasedWhenClosed = NO; w.restorable = NO;
	CGFloat top = NSScreen.screens.firstObject.frame.size.height; [w setFrame: NSMakeRect(128, top - 30 - 705, 1024, 705) display: NO];
	self.window = w; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Screen Time");
		Add(a, @"About Screen Time", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Screen Time", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Screen Time", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"Close", @selector(performClose:), @"w", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *fm = Top(bar, @"Format"); Add(fm, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", 0); Add(fm, @"Show Colors", @selector(orderFrontColorPanel:), @"C", NSEventModifierFlagCommand | NSEventModifierFlagShift);
		NSMenu *v = Top(bar, @"View"); Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Screen Time Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
