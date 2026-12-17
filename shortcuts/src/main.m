/* Shortcuts (com.apple.shortcuts) as a program on the Mac's AppKit: the window of 1000 x 630, the sidebar (Gallery, Automation,
 * Library: All Shortcuts, Share Sheet, Quick Actions), the toolbar (new folder, sidebar, add, icon/list switch, search) and the
 * empty pages of the original with no shortcuts (read with the accessibility API and screenshots on the Mac VM, 2026-12-17).
 * Menus: titles and keys of the original (MenuSpecData.h).  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause.
 * Not done: the library (the original's Core Data store, Shortcuts.sqlite, is not decoded), the editor, running actions (the
 * actions are the apps' App Intents), the Gallery (Apple's service: the page shows the loading state the original shows). */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface SCFlip : NSView @end
@implementation SCFlip - (BOOL)isFlipped { return YES; } @end

/* a sidebar row: symbol, title, a blue pill when selected */
@interface SCRow : SCFlip @property (copy) NSString *title, *symbol; @property BOOL on; @property (weak) id target; @property NSInteger page; @end
@implementation SCRow
- (void)drawRect: (NSRect)r {
	NSColor *fg = NSColor.labelColor;
	if (_on) { [[NSColor controlAccentColor] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 0, 0) xRadius: 9 yRadius: 9] fill]; fg = NSColor.whiteColor; }
	NSImage *im = [NSImage imageWithSystemSymbolName: _symbol accessibilityDescription: nil];
	if (im) { NSImage *t = [im copy]; [t lockFocus]; [fg set]; NSRectFillUsingOperation(NSMakeRect(0, 0, t.size.width, t.size.height), NSCompositingOperationSourceIn); [t unlockFocus]; [t drawInRect: NSMakeRect(15, 8, 16, 16) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }
	[_title drawAtPoint: NSMakePoint(32, 7) withAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: fg}];
}
- (void)mouseDown: (NSEvent *)e { [_target performSelector: @selector(pick:) withObject: self]; }
@end

@interface SCApp : NSObject <NSApplicationDelegate>
@end
@implementation SCApp {
	NSWindow *_win; NSView *_side, *_page, *_tool; NSArray<SCRow *> *_rows; NSInteger _cur; NSTextField *_title; NSSearchField *_search; NSButton *_add, *_back, *_fwd; NSSegmentedControl *_mode; NSProgressIndicator *_spin;
}
static NSArray *Pages(void) { return @[@"Gallery", @"Automation", @"All Shortcuts", @"Share Sheet", @"Quick Actions"]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Shortcuts", @{ @"New Shortcut": @"newShortcut:", @"Show Gallery": @"showPage:", @"Show Automations": @"showPage:", @"Show All Shortcuts": @"showPage:" }, self, @{ @"Show Gallery": @0, @"Show Automations": @1, @"Show All Shortcuts": @2 });
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if ([mi.title isEqual: @"Shortcuts"]) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	[self buildWindow]; [self show: [NSUserDefaults.standardUserDefaults integerForKey: @"SelectedPage"] == 0 ? 2 : [NSUserDefaults.standardUserDefaults integerForKey: @"SelectedPage"] - 1];
	[_win makeKeyAndOrderFront: nil]; [_win makeFirstResponder: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
- (void)showPage: (NSMenuItem *)i { [self show: i.tag]; }
- (void)newShortcut: (id)s { NSBeep(); /* the editor is not written */ }
- (NSTextField *)label: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r center: (BOOL)center {
	NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; if (center) x.alignment = NSTextAlignmentCenter; return x;
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(140, 800 - 48 - 630, 1000, 630) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"All Shortcuts"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(700, 400);
	NSView *bg = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1000, 630)]; _win.contentView = bg;
	_page = [[SCFlip alloc] initWithFrame: NSMakeRect(225, 0, 775, 630)]; _page.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [bg addSubview: _page];
	NSVisualEffectView *sv = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(8, 8, 217, 614)]; sv.material = NSVisualEffectMaterialSidebar; sv.blendingMode = NSVisualEffectBlendingModeBehindWindow; sv.state = NSVisualEffectStateActive; sv.wantsLayer = YES; sv.layer.cornerRadius = 24; sv.layer.masksToBounds = YES; sv.autoresizingMask = NSViewHeightSizable | NSViewMaxXMargin; [bg addSubview: sv]; _side = sv;
	NSView *l = [[SCFlip alloc] initWithFrame: NSMakeRect(0, 0, 217, 614)]; l.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sv addSubview: l];
	NSMutableArray *rows = [NSMutableArray array]; NSArray *sym = @[@"square.grid.2x2", @"checkmark.circle", @"square.stack", @"square.and.arrow.up", @"gearshape"]; CGFloat ys[] = {44, 76, 140, 172, 204};
	for (NSInteger i = 0; i < 5; i++) { SCRow *r = [[SCRow alloc] initWithFrame: NSMakeRect(10, ys[i], 197, 32)]; r.title = Pages()[i]; r.symbol = sym[i]; r.target = self; r.page = i; [l addSubview: r]; [rows addObject: r]; }
	_rows = rows;
	NSTextField *lib = [self label: @"Library" font: [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold] color: NSColor.tertiaryLabelColor frame: NSMakeRect(16, 126, 100, 14) center: NO]; [l addSubview: lib];
	/* toolbar items in the title bar */
	NSButton *folder = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"folder.badge.plus" accessibilityDescription: @"new folder"] target: nil action: NULL]; folder.bordered = NO; folder.frame = NSMakeRect(137, 12, 44, 28); folder.enabled = NO; folder.autoresizingMask = NSViewMinYMargin; [bg addSubview: folder positioned: NSWindowAbove relativeTo: sv];
	[bg addSubview: folder positioned: NSWindowAbove relativeTo: nil];
	NSButton *tg = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"] target: self action: @selector(toggleSidebar:)]; tg.bordered = NO; tg.frame = NSMakeRect(181, 600 - 0, 44, 28);
	tg.frame = NSMakeRect(181, 630 - 40, 44, 28); folder.frame = NSMakeRect(137, 630 - 40, 44, 28); tg.autoresizingMask = NSViewMinYMargin; folder.autoresizingMask = NSViewMinYMargin; [bg addSubview: tg];
	_title = [self label: @"" font: [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold] color: NSColor.labelColor frame: NSMakeRect(20, 18, 300, 20) center: NO]; [_page addSubview: _title];
	_search = [[NSSearchField alloc] initWithFrame: NSMakeRect(710 - 225 + 225 - 225 + 0, 12, 198, 28)]; _search.placeholderString = @"Search"; _search.autoresizingMask = NSViewMinXMargin; [_page addSubview: _search];
	_search.frame = NSMakeRect(775 - 198 - 7, 11, 198, 28);
	_add = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"add"] target: self action: @selector(newShortcut:)]; _add.bezelStyle = NSBezelStyleCircular; _add.frame = NSMakeRect(775 - 198 - 7 - 8 - 82 - 44 + 0, 8, 36, 36); _add.autoresizingMask = NSViewMinXMargin; [_page addSubview: _add];
	_mode = [NSSegmentedControl segmentedControlWithImages: @[[NSImage imageWithSystemSymbolName: @"square.grid.2x2" accessibilityDescription: @"icon view"], [NSImage imageWithSystemSymbolName: @"list.bullet" accessibilityDescription: @"list view"]] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(modeChanged:)]; _mode.selectedSegment = 0; _mode.frame = NSMakeRect(775 - 198 - 7 - 8 - 76, 11, 76, 28); _mode.autoresizingMask = NSViewMinXMargin; [_page addSubview: _mode];
	_back = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: @"back"] target: nil action: NULL]; _back.bezelStyle = NSBezelStyleCircular; _back.frame = NSMakeRect(8, 8, 36, 36); _back.enabled = NO; [_page addSubview: _back];
	_fwd = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: @"forward"] target: nil action: NULL]; _fwd.bezelStyle = NSBezelStyleCircular; _fwd.frame = NSMakeRect(44, 8, 36, 36); _fwd.enabled = NO; [_page addSubview: _fwd];
	NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(0, 51, 775, 1)]; line.boxType = NSBoxSeparator; line.autoresizingMask = NSViewWidthSizable; [_page addSubview: line];
	_spin = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(0, 0, 16, 16)]; _spin.style = NSProgressIndicatorStyleSpinning; _spin.controlSize = NSControlSizeSmall; _spin.displayedWhenStopped = NO;
}
- (void)toggleSidebar: (id)s { BOOL hide = !_side.hidden; _side.hidden = hide; _page.frame = NSMakeRect(hide ? 0 : 225, 0, hide ? 1000 : 775, 630); }
- (void)modeChanged: (id)s { /* icon and list view show the same empty page while the library is empty */ }
- (void)pick: (SCRow *)r { [self show: r.page]; }
- (void)show: (NSInteger)p {
	_cur = p; [NSUserDefaults.standardUserDefaults setInteger: p + 1 forKey: @"SelectedPage"];
	for (SCRow *r in _rows) { r.on = r.page == p; [r setNeedsDisplay: YES]; }
	_title.stringValue = Pages()[p]; _win.title = Pages()[p]; _title.frame = NSMakeRect(p == 0 ? 84 : 20, 18, 300, 20);
	_back.hidden = _fwd.hidden = p != 0; _add.hidden = p == 0; _mode.hidden = p == 1 || p == 0; _search.hidden = p == 1;
	for (NSView *v in [_page.subviews copy]) if ([v.identifier isEqual: @"content"]) [v removeFromSuperview];
	NSView *c = [[SCFlip alloc] initWithFrame: NSMakeRect(0, 52, NSWidth(_page.bounds), NSHeight(_page.bounds) - 52)]; c.identifier = @"content"; c.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [_page addSubview: c];
	CGFloat cx = NSWidth(c.bounds) / 2, cy = NSHeight(c.bounds) / 2;
	NSString *sym = nil, *head = nil, *body = nil; BOOL gallery = p == 0;
	if (p == 2) { sym = @"square.stack.3d.up.fill"; head = @"No Shortcuts"; body = @"Shortcuts you create, add from the Gallery, or import will appear here."; }
	if (p == 1) { sym = @"sparkles"; head = @"No Automations"; body = @"Make shortcuts run automatically."; }
	if (p == 3) { sym = @"square.and.arrow.up.fill"; head = @"No Shortcuts"; body = @"Shortcuts added to the Share Sheet will appear here."; }
	if (p == 4) { sym = @"gearshape.fill"; head = @"No Shortcuts"; body = @"Shortcuts added to the Services menu will appear here."; }
	if (gallery) {
		_spin.frame = NSMakeRect(cx - 8, cy - 52, 16, 16); [c addSubview: _spin]; [_spin startAnimation: nil];
		NSTextField *t = [self label: @"LOADING" font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor frame: NSMakeRect(cx - 50, cy - 32, 100, 14) center: YES]; [c addSubview: t]; return;
	}
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: sym accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 36 weight: NSFontWeightRegular]; iv.contentTintColor = [NSColor colorWithWhite: 0.78 alpha: 1]; iv.frame = NSMakeRect(cx - 30, cy - 88, 60, 50); [c addSubview: iv];
	NSTextField *h = [self label: head font: [NSFont systemFontOfSize: 24 weight: NSFontWeightBold] color: [NSColor colorWithWhite: 0.5 alpha: 1] frame: NSMakeRect(cx - 150, cy - 40, 300, 32) center: YES]; [c addSubview: h];
	NSTextField *b = [self label: body font: [NSFont systemFontOfSize: 13] color: [NSColor colorWithWhite: 0.55 alpha: 1] frame: NSMakeRect(cx - 130, cy + 4, 260, 34) center: YES]; [c addSubview: b];
	if (p == 2) { NSButton *g = [NSButton buttonWithTitle: @"Browse Gallery" target: self action: @selector(browseGallery:)]; g.bezelStyle = NSBezelStyleRounded; g.controlSize = NSControlSizeSmall; g.frame = NSMakeRect(cx - 57, cy + 48, 115, 24); [c addSubview: g]; }
}
- (void)browseGallery: (id)s { [self show: 0]; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; SCApp *d = [SCApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
