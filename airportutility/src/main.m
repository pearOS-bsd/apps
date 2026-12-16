/* AirPort Utility (com.apple.airport.airportutility) as a program on the Mac's AppKit: the main window that shows the Internet and the AirPort base stations found on the network (none here), with the Other Wi-Fi Devices button.  The window, texts and buttons are those of the original on macOS 26.7.2 (compared on the Mac VM); the artwork is ours.
 * Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>

@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *window; @end
@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; return x; }
static NSRect Frame(CGFloat x, CGFloat top, CGFloat w, CGFloat h) { return NSMakeRect(x, NSScreen.screens.firstObject.frame.size.height - top - h, w, h); }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 696, 500) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.title = @"AirPort Utility"; w.releasedWhenClosed = NO; w.restorable = NO; w.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua]; [w setFrame: Frame(340, 176, 696, 532) display: NO]; self.window = w;
	NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 696, 500)]; v.material = NSVisualEffectMaterialUnderWindowBackground; v.blendingMode = NSVisualEffectBlendingModeBehindWindow; v.state = NSVisualEffectStateActive; w.contentView = v;
	NSButton *o = [NSButton buttonWithTitle: @"Other Wi-Fi Devices" target: nil action: nil]; o.bezelStyle = NSBezelStyleRounded; o.frame = NSMakeRect(20, 456, 146, 26); [v addSubview: o];
	NSImageView *g = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"globe" accessibilityDescription: @"Internet"]]; g.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 104 weight: NSFontWeightUltraLight]; g.contentTintColor = [NSColor colorWithWhite: 0.85 alpha: 1]; g.frame = NSMakeRect(274, 270, 140, 140); [v addSubview: g];
	NSView *dot = [[NSView alloc] initWithFrame: NSMakeRect(300, 243, 12, 12)]; dot.wantsLayer = YES; dot.layer.backgroundColor = NSColor.systemGreenColor.CGColor; dot.layer.cornerRadius = 6; [v addSubview: dot];
	NSTextField *t = [NSTextField labelWithString: @"Internet"]; t.font = [NSFont boldSystemFontOfSize: 17]; t.textColor = NSColor.whiteColor; t.frame = NSMakeRect(320, 237, 100, 24); [v addSubview: t];
	[w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"AirPort Utility");
		Add(a, @"About AirPort Utility", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide AirPort Utility", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit AirPort Utility", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"Close", @selector(performClose:), @"w", 0);

		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *bs = Top(bar, @"Base Station"); Add(bs, @"Rescan", nil, @"r", 0);

		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"AirPort Utility Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
