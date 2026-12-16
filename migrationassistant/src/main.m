/* Migration Assistant (com.apple.MigrateAssistant) as a program on the Mac's AppKit: the introduction page of the assistant that transfers data from another Mac, a Windows PC, a Time Machine backup or a disk; Continue is not wired (no transfer is done).  The window, texts and buttons are those of the original on macOS 26.7.2 (compared on the Mac VM); the artwork is ours.
 * Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>

@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *window; @end
@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; return x; }
static NSRect Frame(CGFloat x, CGFloat top, CGFloat w, CGFloat h) { return NSMakeRect(x, NSScreen.screens.firstObject.frame.size.height - top - h, w, h); }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 800, 568) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO]; w.titlebarAppearsTransparent = YES; w.releasedWhenClosed = NO; [w setFrame: Frame(240, 100, 800, 600) display: NO]; self.window = w; w.restorable = NO;
	NSView *v = w.contentView; NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"square.and.arrow.down.on.square.fill" accessibilityDescription: nil]]; im.contentTintColor = NSColor.systemBlueColor; im.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 74 weight: NSFontWeightRegular]; im.frame = NSMakeRect(175, 395, 100, 100); [v addSubview: im];
	[v addSubview: L(@"Migration Assistant", [NSFont boldSystemFontOfSize: 15], NSColor.labelColor, NSMakeRect(175, 340, 460, 22))];
	[v addSubview: L(@"Migration Assistant helps you transfer your data, settings, and apps to this Mac from another Mac, a Windows PC, a Time Machine backup, or a disk. You can also transfer information from this Mac to another Mac.", [NSFont systemFontOfSize: 16], NSColor.secondaryLabelColor, NSMakeRect(175, 258, 450, 85))];
	[v addSubview: L(@"Any open apps will quit when you continue.", [NSFont systemFontOfSize: 16], NSColor.secondaryLabelColor, NSMakeRect(175, 218, 450, 24))];
	NSBox *bar = [[NSBox alloc] initWithFrame: NSMakeRect(0, 0, 800, 62)]; bar.boxType = NSBoxCustom; bar.fillColor = [NSColor colorWithWhite: 0.5 alpha: 1]; bar.borderWidth = 0; bar.contentViewMargins = NSZeroSize; [v addSubview: bar];
	NSButton *q = [NSButton buttonWithTitle: @"Quit" target: NSApp action: @selector(terminate:)]; q.frame = NSMakeRect(508, 14, 136, 34); [bar addSubview: q];
	NSButton *c = [NSButton buttonWithTitle: @"Continue" target: nil action: nil]; c.frame = NSMakeRect(652, 14, 136, 34); c.enabled = NO; [bar addSubview: c];
	[w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Migration Assistant");
		Add(a, @"About Migration Assistant", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Migration Assistant", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Migration Assistant", @selector(terminate:), @"q", 0);

		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);

		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Migration Assistant Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
