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

/* an entry of the sidebar's source list: a section header or a page (symbol, title) */
@interface SCRow : NSObject @property (copy) NSString *title, *symbol; @property BOOL header; @property NSInteger page; @end
@implementation SCRow
@end

@interface SCApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation SCApp {
	NSWindow *_win; NSSplitViewController *_splitVC; NSView *_side, *_page, *_tool; NSArray<SCRow *> *_rows; NSTableView *_list; NSInteger _cur; NSTextField *_title; NSSearchField *_search; NSButton *_add, *_back, *_fwd; NSSegmentedControl *_mode; NSProgressIndicator *_spin;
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
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around the sidebar's view */
	_page = [[SCFlip alloc] initWithFrame: NSMakeRect(0, 0, 775, 630)]; _page.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *sv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 217, 630)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _side = sv;
	/* the source list: Gallery, Automation, the Library section header, All Shortcuts, Share Sheet, Quick Actions */
	NSMutableArray *rows = [NSMutableArray array]; NSArray *sym = @[@"square.grid.2x2", @"checkmark.circle", @"square.stack", @"square.and.arrow.up", @"gearshape"];
	for (NSInteger i = 0; i < 5; i++) { if (i == 2) { SCRow *h = [SCRow new]; h.header = YES; h.title = @"Library"; h.page = -1; [rows addObject: h]; } SCRow *r = [SCRow new]; r.title = Pages()[i]; r.symbol = sym[i]; r.page = i; [rows addObject: r]; }
	_rows = rows;
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 217, 630 - 44)]; ls.drawsBackground = NO; ls.hasVerticalScroller = YES; ls.autohidesScrollers = YES; ls.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	_list = [[NSTableView alloc] initWithFrame: ls.bounds]; _list.style = NSTableViewStyleSourceList; _list.headerView = nil; _list.backgroundColor = NSColor.clearColor; _list.floatsGroupRows = NO; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"s"]; lc.resizingMask = NSTableColumnAutoresizingMask; [_list addTableColumn: lc]; _list.dataSource = self; _list.delegate = self; ls.documentView = _list; [sv addSubview: ls];
	/* toolbar items in the title bar */
	NSButton *folder = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"folder.badge.plus" accessibilityDescription: @"new folder"] target: nil action: NULL]; folder.bordered = NO; folder.frame = NSMakeRect(137, 12, 44, 28); folder.enabled = NO; folder.autoresizingMask = NSViewMinYMargin;
	NSButton *tg = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"] target: self action: @selector(toggleSidebar:)]; tg.bordered = NO; tg.frame = NSMakeRect(181, 600 - 0, 44, 28);
	tg.frame = NSMakeRect(173, 630 - 40, 44, 28); folder.frame = NSMakeRect(129, 630 - 40, 44, 28); tg.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; folder.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; [sv addSubview: tg]; [sv addSubview: folder];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = _page;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 200; si.maximumThickness = 300; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"SCTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_splitVC = svc; _win.contentViewController = svc; [_win setFrame: keep display: NO]; [_win layoutIfNeeded]; [_list sizeLastColumnToFit];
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
- (void)toggleSidebar: (id)s { [_splitVC toggleSidebar: s]; }
- (void)modeChanged: (id)s { /* icon and list view show the same empty page while the library is empty */ }
#pragma mark Sidebar source list
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _rows.count; }
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)row { return _rows[row].header; }
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)row { return !_rows[row].header; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)row {
	SCRow *r = _rows[row]; NSTableCellView *v = [t makeViewWithIdentifier: r.header ? @"hdr" : @"item" owner: self];
	if (!v) {
		v = [NSTableCellView new]; v.identifier = r.header ? @"hdr" : @"item"; NSTextField *f = [NSTextField labelWithString: @""]; f.lineBreakMode = NSLineBreakByTruncatingTail; f.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: f]; v.textField = f;
		if (r.header) { f.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; f.textColor = NSColor.secondaryLabelColor; [NSLayoutConstraint activateConstraints: @[[f.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [f.trailingAnchor constraintEqualToAnchor: v.trailingAnchor], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; }
		else { NSImageView *iv = [NSImageView new]; iv.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: iv]; v.imageView = iv; [NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [iv.widthAnchor constraintEqualToConstant: 20], [f.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 7], [f.trailingAnchor constraintEqualToAnchor: v.trailingAnchor], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; }
	}
	v.textField.stringValue = r.title; if (!r.header) v.imageView.image = [NSImage imageWithSystemSymbolName: r.symbol accessibilityDescription: nil];
	return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	NSInteger row = _list.selectedRow; if (row < 0 || row >= (NSInteger)_rows.count) return;
	if (_rows[row].page != _cur) [self show: _rows[row].page];
}
- (void)show: (NSInteger)p {
	_cur = p; [NSUserDefaults.standardUserDefaults setInteger: p + 1 forKey: @"SelectedPage"];
	for (NSUInteger i = 0; i < _rows.count; i++) if (_rows[i].page == p && (NSInteger)i != _list.selectedRow) [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO];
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
