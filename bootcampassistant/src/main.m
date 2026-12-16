/* Boot Camp Assistant (com.apple.bootcampassistant) as a program on the Mac's AppKit: the Introduction page of the assistant that installs Windows on an Intel Mac; Open Boot Camp Help opens the help, Continue is not wired (no partition is touched).  The window, texts and buttons are those of the original on macOS 26.7.2 (compared on the Mac VM); the artwork is ours.
 * Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>

@interface Diamonds : NSView @end
@implementation Diamonds
- (void)drawRect: (NSRect)r {
	for (int i = 0; i < 3; i++) { NSBezierPath *p = [NSBezierPath bezierPath]; CGFloat cx = i == 1 ? 100 : 20, cy = i == 0 ? 330 : (i == 1 ? 210 : 90), s = 86; [p moveToPoint: NSMakePoint(cx, cy + s)]; [p lineToPoint: NSMakePoint(cx + s, cy)]; [p lineToPoint: NSMakePoint(cx, cy - s)]; [p lineToPoint: NSMakePoint(cx - s, cy)]; [p closePath];
		NSGradient *g = [[NSGradient alloc] initWithStartingColor: [NSColor colorWithWhite: i == 0 ? 0.55 : 0.85 alpha: 1] endingColor: [NSColor colorWithWhite: i == 0 ? 0.15 : 0.55 alpha: 1]]; [g drawInBezierPath: p angle: 270]; [[NSColor colorWithWhite: 0.25 alpha: 1] set]; [p stroke]; }
}
@end
@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *window; @end
@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; return x; }
static NSRect Frame(CGFloat x, CGFloat top, CGFloat w, CGFloat h) { return NSMakeRect(x, NSScreen.screens.firstObject.frame.size.height - top - h, w, h); }

- (void)openHelp: (id)s { [NSApp showHelp: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 783, 526) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Boot Camp Assistant"; w.releasedWhenClosed = NO; w.restorable = NO; [w setFrame: Frame(55, 132, 783, 558) display: NO]; self.window = w;
	NSView *v = w.contentView; Diamonds *dm = [[Diamonds alloc] initWithFrame: NSMakeRect(0, 0, 175, 526)]; [v addSubview: dm];
	[v addSubview: L(@"Introduction", [NSFont boldSystemFontOfSize: 13], NSColor.labelColor, NSMakeRect(176, 488, 300, 18))];
	NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(173, 62, 594, 417)]; box.boxType = NSBoxCustom; box.fillColor = NSColor.textBackgroundColor; box.borderColor = [NSColor colorWithWhite: 0.6 alpha: 1]; box.borderWidth = 1; box.contentViewMargins = NSMakeSize(0, 0); [v addSubview: box];
	NSTextField *t = L(@"Boot Camp Assistant helps install Microsoft Windows on an Intel-based Mac by downloading the necessary support software, creating a partition on your disk for Windows, and then starting the Windows installer. Please click the Open Boot Camp Help button for instructions to finish installing Windows and the support software you downloaded.\n\nIMPORTANT:  Back up your disk before partitioning it or installing Windows. If you have a portable computer, make sure the power adapter is connected.", [NSFont systemFontOfSize: 13], NSColor.labelColor, NSMakeRect(4, 290, 586, 120)); [box addSubview: t];
	NSButton *h = [NSButton buttonWithTitle: @"Open Boot Camp Help" target: self action: @selector(openHelp:)]; h.frame = NSMakeRect(173, 14, 162, 28); [v addSubview: h];
	NSButton *c = [NSButton buttonWithTitle: @"Continue" target: nil action: nil]; c.frame = NSMakeRect(680, 14, 90, 28); [v addSubview: c];
	[w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Boot Camp Assistant");
		Add(a, @"About Boot Camp Assistant", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Boot Camp Assistant", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Boot Camp Assistant", @selector(terminate:), @"q", 0);

		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *ac = Top(bar, @"Action"); Add(ac, @"Print…", @selector(print:), @"p", 0);

		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Boot Camp Assistant Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
