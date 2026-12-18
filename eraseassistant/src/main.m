/* Erase Assistant (com.apple.EraseAssistant) as a program on the Mac's AppKit.  Started on the Mac VM (macOS 26.7.2, 2026-12-18) the original opens no window of the assistant but one 260x192 alert at (510,157) over the desktop: warning icon with the assistant's badge, the bold text "Erase Assistant is not supported on this Mac", and the buttons "Learn More" and "Quit"; menus Erase Assistant, Edit, Window, Help.  The assistant erases through the Apple-silicon/T2 secure-enclave erase path, which pearOS does not have, so the same alert is the true state here and nothing is erased.
 * Learn More opens Apple's page for erasing a Mac (address not verified against the original).
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *window; @end
@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.frame = r; return x; }
- (void)learnMore: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/erase-your-mac-mh27903/mac"]]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 260, 192) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; w.releasedWhenClosed = NO; w.restorable = NO; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES; w.level = NSModalPanelWindowLevel;
	CGFloat top = NSScreen.screens.firstObject.frame.size.height; [w setFrame: NSMakeRect(510, top - 157 - 192, 260, 192) display: NO]; self.window = w;
	NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 260, 192)]; v.material = NSVisualEffectMaterialPopover; v.blendingMode = NSVisualEffectBlendingModeBehindWindow; v.state = NSVisualEffectStateActive; v.wantsLayer = YES; v.layer.cornerRadius = 26; v.layer.masksToBounds = YES; w.contentView = v;
	NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"exclamationmark.triangle.fill" accessibilityDescription: nil]]; im.contentTintColor = NSColor.systemYellowColor; im.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 44 weight: NSFontWeightRegular]; im.frame = NSMakeRect(20, 106, 64, 64); [v addSubview: im];
	[v addSubview: L(@"Erase Assistant is not supported on this Mac", [NSFont boldSystemFontOfSize: 13], NSMakeRect(20, 56, 225, 40))];
	NSButton *lm = [NSButton buttonWithTitle: @"Learn More" target: self action: @selector(learnMore:)]; lm.bezelStyle = NSBezelStyleRounded; lm.frame = NSMakeRect(16, 14, 108, 32); [v addSubview: lm];
	NSButton *q = [NSButton buttonWithTitle: @"Quit" target: NSApp action: @selector(terminate:)]; q.bezelStyle = NSBezelStyleRounded; q.keyEquivalent = @"\r"; q.frame = NSMakeRect(134, 14, 110, 32); [v addSubview: q];
	[w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Erase Assistant");
		Add(a, @"About Erase Assistant", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Erase Assistant", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Erase Assistant", @selector(terminate:), @"q", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Erase Assistant Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
