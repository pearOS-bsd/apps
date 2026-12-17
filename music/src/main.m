/* Music (com.apple.Music) as a program on the Mac's AppKit: the window of the original with its sidebar (floating panel), the content area,
 * the first-run page, the menu bar titles and the behaviour that needs no service.  Written for pearOS (docs/development/DEFAULT-APPS.md)
 * from what the original shows on the Mac VM (accessibility tree and screenshots, 2026-12-16).  Window frame, sidebar rows and menus are the original's (accessibility tree read after the first-run dialog).
 * The configuration of this program (frame, sidebar, first-run page, menus) is the JSON string below. */
#import "menu.h"
#import "../../common/SafeSymbol.h"

static NSDictionary *Cfg(void) {
	static NSDictionary *d;
	if (!d) d = [NSJSONSerialization JSONObjectWithData: [@"{\"name\": \"Music\", \"frame\": [150, 60, 980, 600], \"title\": \"Music\", \"sidebarWidth\": 200, \"searchPlaceholder\": \"\", \"accent\": [1.0, 0.18, 0.33], \"titleFollowsSelection\": false, \"player\": true, \"items\": [[\"item\", \"search\", \"Search\", \"magnifyingglass\"], [\"item\", \"Home\", \"Home\", \"house\"], [\"item\", \"Radio\", \"Radio\", \"dot.radiowaves.left.and.right\"], [\"header\", \"h1\", \"Library\"], [\"item\", \"Recently Added\", \"Recently Added\", \"clock\"], [\"item\", \"Artists\", \"Artists\", \"music.mic\"], [\"item\", \"Albums\", \"Albums\", \"square.stack\"], [\"item\", \"Songs\", \"Songs\", \"music.note\"], [\"header\", \"h2\", \"Store\"], [\"item\", \"iTunes Store\", \"Store\", \"bag\"], [\"header\", \"h3\", \"Playlists\"], [\"item\", \"All Playlists\", \"All Playlists\", \"music.note.list\"]], \"footer\": [\"Apple Account\", \"Sign In\"], \"message\": \"The store, streaming, radio and recommendations are Apple's online services, which we do not have.\", \"files\": {\"Songs\": {\"dir\": \"~/Music\", \"exts\": [\"m4a\", \"mp3\", \"aac\", \"wav\", \"aif\", \"aiff\", \"flac\"]}}, \"sheet\": {\"style\": \"dialog\", \"symbol\": \"music.note\", \"heading\": [\"Welcome to Music\"], \"headingSize\": 26, \"body\": \"The home for music on your computer. All the music you've added or purchased is right here.\", \"privacy\": \"Music uses your listening activity to personalize your experience.  See how your data is managed in Settings.\", \"primary\": \"Start Listening\", \"buttonWidth\": 200}, \"menus\": \"Music\\n  About Music\\n  ---\\n  Settings…\\n  ---\\n  Services\\n    No Services Apply\\n    Services Settings…\\n  ---\\n  Hide Music\\n  Hide Others\\n  Show All\\n  ---\\n  Quit Music\\n  Quit and Keep Windows\\nFile\\n  New\\n    Playlist\\n    Playlist from Selection\\n    Smart Playlist\\n    Playlist Folder\\n    Genius Playlist\\n  Open Stream URL…\\n  Close\\n  Close All\\n  ---\\n  Library\\n    Update Cloud Library\\n    Update Genius\\n    Turn On Genius\\n    ---\\n    Organize Library…\\n    Export Library…\\n    ---\\n    Import Playlist…\\n    Export Playlist…\\n    Show Duplicate Items\\n    Show Exact Duplicate Items\\n    ---\\n    Get Album Artwork\\n    Get Track Names\\n  Import…\\n  Burn Playlist to Disc…\\n  ---\\n  Show in Finder\\n  Convert\\n    Convert ID3 Tags…\\n    Convert\\n    Convert…\\n    ---\\n    Create iPod or iPhone Version\\n    Create iPad or Apple TV Version\\n  ---\\n  Page Setup…\\n  Print…\\nEdit\\n  Undo\\n  Redo\\n  ---\\n  Cut\\n  Copy\\n  Paste\\n  ---\\n  Select All\\n  ---\\n  AutoFill\\n    Contact…\\n    Passwords…\\n    Credit Card…\\n  Start Dictation…\\n  Emoji & Symbols\\nSong\\n  Add to Library\\n  Add to Playlist\\n  Add to Device\\n  Share\\n  ---\\n  Play Next\\n  Add to Queue\\n  Create Station\\n  ---\\n  Get Info…\\n  Rating\\n    None\\n    ★\\n    ★★\\n    ★★★\\n    ★★★★\\n    ★★★★★\\n  ---\\n  Show Artist in Library\\n  Show Album in Library\\n  Show Movie in Library\\n  Show TV Show in Library\\n  Show in Apple Music\\n  Show in iTunes Store\\n  Show in Playlist\\n  ---\\n  Remove from Playlist\\n  Delete from Library\\n  Download\\n  Remove Download\\nView\\n  All Music\\n  Only Downloaded Music\\n  All Items\\n  Only Downloaded Items\\n  ---\\n  Sort By\\n  Filter By\\n  Show View Options\\n  Show Filter Field\\n  ---\\n  ---\\n  Show Playing Next\\n  Show Lyrics\\n  Show Status Bar\\n  Enter Full Screen\\nControls\\n  Play\\n  Stop\\n  Next Track\\n  Previous Track\\n  Genius Shuffle\\n  Go to Current Song\\n  ---\\n  Increase Volume\\n  Set Volume to Maximum\\n  Decrease Volume\\n  Set Volume to Minimum\\n  ---\\n  Shuffle\\n    On\\n    Off\\n    ---\\n    Songs\\n    Albums\\n    Groupings\\n  Repeat\\n    Off\\n    All\\n    One\\n  ---\\n  Back\\nAccount\\n  Sign In…\\n  ---\\n  Join Apple Music…\\n  Upgrade to Family…\\n  Add Family Members…\\n  Manage Family…\\n  Notifications…\\n  Find Friends Settings…\\n  Apps With Access…\\n  Authorizations\\n    Authorize This Computer…\\n    Deauthorize This Computer…\\n  ---\\n  Redeem…\\n  Wish List\\n  Purchased\\n  Check for Available Downloads…\\nWindow\\n  Minimize\\n  Zoom\\n  ---\\n  Music\\n  Equalizer\\n  MiniPlayer\\n  Activity\\n  ---\\n  Visualizer\\n  Visualizer Settings\\n    Visualizer\\n    Classic Visualizer\\n    ---\\n    Options…\\n  ---\\n  Switch to MiniPlayer\\n  Now Playing\\n  ---\\n  Bring All to Front\\nHelp\\n  Music Help\\n  ---\\n  Keyboard Shortcuts\\n  ---\\n  Service and Support\\n\"}" dataUsingEncoding: NSUTF8StringEncoding] options: 0 error: nil];
	return d;
}
static NSColor *Accent(void) { NSArray *a = Cfg()[@"accent"]; return [NSColor colorWithRed: [a[0] doubleValue] green: [a[1] doubleValue] blue: [a[2] doubleValue] alpha: 1]; }
static NSArray<NSString *> *FilesFor(NSDictionary *spec) {
	NSString *dir = [spec[@"dir"] stringByExpandingTildeInPath]; NSMutableArray *r = [NSMutableArray array]; NSArray *ext = spec[@"exts"];
	NSDirectoryEnumerator *e = [NSFileManager.defaultManager enumeratorAtPath: dir];
	for (NSString *f in e) { if ([ext containsObject: f.pathExtension.lowercaseString]) { [r addObject: [dir stringByAppendingPathComponent: f]]; if (r.count >= 2000) break; } }
	return [r sortedArrayUsingSelector: @selector(localizedCaseInsensitiveCompare:)];
}

@interface PFlip : NSView @end
@implementation PFlip - (BOOL)isFlipped { return YES; } @end

/* one entry of the sidebar's source list: a section header or an item */
@interface PRow : NSObject
@property (copy) NSString *key, *title, *symbol; @property BOOL header;
@end
@implementation PRow
@end

@interface PApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation PApp {
	NSWindow *_win; NSView *_bg, *_panel; id _overlay; PFlip *_content; NSSplitViewController *_splitVC; NSSplitViewItem *_sideItem; NSTableView *_srcList; NSMutableArray<PRow *> *_rows; NSString *_sel; NSArray *_files; NSTableView *_table;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	PMenuBuild(Cfg()[@"menus"], self, @{@"Hide Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @"Show Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)]});
	[self buildWindow]; [_win makeKeyAndOrderFront: nil]; [_win makeFirstResponder: nil]; [NSApp activateIgnoringOtherApps: YES];
	if (![NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]) [self showFirstRun];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSTextField *)label: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r {
	NSTextField *x = [NSTextField labelWithString: t]; x.font = f; if (c) x.textColor = c; x.frame = r; return x;
}
- (NSTextField *)wrap: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r {
	NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; if (c) x.textColor = c; x.frame = r; return x;
}
#pragma mark Window
- (void)buildWindow {
	NSDictionary *c = Cfg(); NSArray *f = c[@"frame"]; CGFloat W = [f[2] doubleValue], H = [f[3] doubleValue], sw = [c[@"sidebarWidth"] doubleValue];
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, W, H) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = c[@"title"]; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.minSize = NSMakeSize(640, 400); _win.releasedWhenClosed = NO; _win.restorable = NO;
	CGFloat sh = NSScreen.screens.firstObject.frame.size.height; [_win setFrame: NSMakeRect([f[0] doubleValue], sh - [f[1] doubleValue] - H, W, H) display: NO];
	/* the standard AppKit layout: NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around its view */
	NSView *mainv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, W - sw, H)];
	_content = [[PFlip alloc] initWithFrame: mainv.bounds]; _content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [mainv addSubview: _content];
	CGFloat ph = H; NSView *p = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, sw, ph)]; p.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _panel = p;
	NSButton *tg = [NSButton buttonWithImage: [NSImage pearSymbol: @"sidebar.left" accessibilityDescription: @"Sidebar"] target: self action: @selector(toggleSidebar:)]; tg.bordered = NO; tg.frame = NSMakeRect(sw - 44, ph - 52, 44, 52); tg.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [p addSubview: tg];
	CGFloat top = 44, bottom = [c[@"footer"] count] ? 64 : 8;
	if ([c[@"searchPlaceholder"] length]) { NSSearchField *s = [[NSSearchField alloc] initWithFrame: NSMakeRect(12, ph - 44 - 30, sw - 24, 30)]; s.placeholderString = c[@"searchPlaceholder"]; s.autoresizingMask = NSViewMinYMargin; [p addSubview: s]; top = 84; }
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, bottom, sw, ph - bottom - top)]; ss.drawsBackground = NO; ss.hasVerticalScroller = NO; ss.automaticallyAdjustsContentInsets = NO; ss.contentInsets = NSEdgeInsetsZero; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [p addSubview: ss];
	_srcList = [[NSTableView alloc] initWithFrame: ss.bounds]; _srcList.style = NSTableViewStyleSourceList; _srcList.headerView = nil; _srcList.backgroundColor = NSColor.clearColor; _srcList.floatsGroupRows = NO; NSTableColumn *sc0 = [[NSTableColumn alloc] initWithIdentifier: @"s"]; sc0.resizingMask = NSTableColumnAutoresizingMask; [_srcList addTableColumn: sc0]; _srcList.dataSource = self; _srcList.delegate = self; ss.documentView = _srcList;
	if ([c[@"footer"] count]) {
		NSImageView *av = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"person.crop.circle.fill" accessibilityDescription: @"account"]]; av.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 26 weight: NSFontWeightRegular]; av.contentTintColor = NSColor.tertiaryLabelColor; av.frame = NSMakeRect(12, 16, 38, 32); [p addSubview: av];
		[p addSubview: [self label: c[@"footer"][0] font: [NSFont systemFontOfSize: 13] color: nil frame: NSMakeRect(56, 30, sw - 70, 17)]]; [p addSubview: [self label: c[@"footer"][1] font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor frame: NSMakeRect(56, 15, sw - 70, 14)]];
	}
	NSMutableArray *rows = [NSMutableArray array]; _rows = rows;
	for (NSArray *it in c[@"items"]) { PRow *r = [PRow new]; r.header = [it[0] isEqual: @"header"]; r.key = it[1]; r.title = it[2]; r.symbol = it.count > 3 ? it[3] : nil; [rows addObject: r]; }
	for (PRow *r in rows) if (!r.header && !_sel && ![r.key isEqual: @"search"]) { _sel = r.key; break; }
	NSViewController *sideVC = [NSViewController new]; sideVC.view = p; NSViewController *mainVC = [NSViewController new]; mainVC.view = mainv;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 180; si.maximumThickness = 320; si.preferredThicknessFraction = sw / W; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* the unified (empty) toolbar: the sidebar panel runs up to the top of the window, the traffic lights sit in it, as in the original */
	_splitVC = svc; _sideItem = si; _win.contentViewController = svc; [_win setFrame: keep display: NO]; _bg = svc.view;
	[_srcList reloadData]; for (NSUInteger i = 0; i < rows.count; i++) if ([_rows[i].key isEqual: _sel]) [_srcList selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO];
	[_win layoutIfNeeded]; [_srcList sizeLastColumnToFit]; [self select: _sel ?: @""];
	if ([c[@"player"] boolValue]) [self buildPlayer: W sidebar: sw into: mainv];
}
- (void)buildPlayer: (CGFloat)W sidebar: (CGFloat)sw into: (NSView *)host {
	NSView *pl = [[NSView alloc] initWithFrame: NSMakeRect(30, 21, W - sw - 60, 50)]; pl.wantsLayer = YES; pl.layer.cornerRadius = 16; pl.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.18].CGColor; pl.autoresizingMask = NSViewWidthSizable;
	NSArray *g = @[@"shuffle", @"backward.fill", @"play.fill", @"forward.fill", @"repeat"]; CGFloat cx = 22;
	for (NSString *s in g) { NSImageView *v = [NSImageView imageViewWithImage: [NSImage pearSymbol: s accessibilityDescription: nil]]; v.contentTintColor = NSColor.tertiaryLabelColor; v.frame = NSMakeRect(cx, 14, 24, 22); [pl addSubview: v]; cx += 44; }
	[host addSubview: pl];
}
- (void)toggleSidebar: (id)s { [_splitVC toggleSidebar: s]; }
#pragma mark Sidebar source list
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)row { return t == _srcList && _rows[row].header; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)row { return t == _srcList ? 32 : t.rowHeight; }      /* the original's source list: rows of 32 points, a section header takes 32 with its text low in it (measured on the Mac VM) */
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)row { return t != _srcList || !_rows[row].header; }
- (NSView *)sourceCell: (PRow *)r row: (NSInteger)row {
	NSTableCellView *v = [_srcList makeViewWithIdentifier: r.header ? @"hdr" : @"item" owner: self];
	if (!v) {
		v = [NSTableCellView new]; v.identifier = r.header ? @"hdr" : @"item"; NSTextField *f = [NSTextField labelWithString: @""]; f.lineBreakMode = NSLineBreakByTruncatingTail; f.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: f]; v.textField = f;
		if (r.header) { f.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; f.textColor = NSColor.secondaryLabelColor; [NSLayoutConstraint activateConstraints: @[[f.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [f.trailingAnchor constraintEqualToAnchor: v.trailingAnchor], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor constant: 7]]]; }
		else { NSImageView *iv = [NSImageView new]; iv.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: iv]; v.imageView = iv; [NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [iv.widthAnchor constraintEqualToConstant: 20], [f.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 7], [f.trailingAnchor constraintEqualToAnchor: v.trailingAnchor], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; }
	}
	v.textField.stringValue = r.title ?: @"";
	if (!r.header) { BOOL on = [r.key isEqual: _sel]; NSImage *im = r.symbol ? [NSImage pearSymbol: r.symbol accessibilityDescription: nil] : nil; v.imageView.image = im; v.imageView.contentTintColor = on ? Accent() : NSColor.secondaryLabelColor; v.textField.textColor = on ? Accent() : NSColor.labelColor; }
	return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	if (n.object != _srcList) return;
	NSInteger row = _srcList.selectedRow; if (row < 0 || row >= (NSInteger)_rows.count || [_rows[row].key isEqual: _sel]) return;
	[self select: _rows[row].key];
}
- (void)select: (NSString *)key {
	NSString *old = _sel; _sel = key; NSString *title = key; NSMutableIndexSet *redo = [NSMutableIndexSet indexSet];
	for (NSUInteger i = 0; i < _rows.count; i++) { PRow *r = _rows[i]; if ([r.key isEqual: key]) { title = r.title; [redo addIndex: i]; } if ([r.key isEqual: old]) [redo addIndex: i]; }
	[_srcList reloadDataForRowIndexes: redo columnIndexes: [NSIndexSet indexSetWithIndex: 0]];
	if ([Cfg()[@"titleFollowsSelection"] boolValue]) _win.title = title;
	for (NSView *v in [_content.subviews copy]) [v removeFromSuperview];
	NSDictionary *spec = Cfg()[@"files"][key]; CGFloat W = NSWidth(_content.frame), H = NSHeight(_content.frame);
	if (spec) {
		_files = FilesFor(spec); NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 52, W, H - 52 - 90)]; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sc.hasVerticalScroller = YES; sc.drawsBackground = NO;
		_table = [[NSTableView alloc] initWithFrame: sc.bounds]; NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"n"]; tc.title = title; tc.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: tc]; _table.dataSource = self; _table.delegate = self; _table.target = self; _table.doubleAction = @selector(openFile:); _table.style = NSTableViewStyleInset; sc.documentView = _table;
		[_content addSubview: sc]; NSTextField *h = [self label: title font: [NSFont systemFontOfSize: 26 weight: NSFontWeightBold] color: nil frame: NSMakeRect(28, 52 - 44, 400, 32)]; [_content addSubview: h]; sc.frame = NSMakeRect(0, 56, W, H - 56 - 90);
		if (!_files.count) [_content addSubview: [self label: [NSString stringWithFormat: @"No items found in %@.", spec[@"dir"]] font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(0, H / 2 - 10, W, 18)]];
		for (NSView *v in _content.subviews) if ([v isKindOfClass: NSTextField.class] && v.frame.origin.y > 100) ((NSTextField *)v).alignment = NSTextAlignmentCenter;
		return;
	}
	BOOL map = [Cfg()[@"map"] boolValue];
	if (map) { _content.wantsLayer = YES; _content.layer.backgroundColor = [NSColor colorWithRed: 0.78 green: 0.84 blue: 0.88 alpha: 1].CGColor;
		NSArray *ic = @[@"map.fill", @"location", @"plus", @"minus"]; for (NSUInteger i = 0; i < ic.count; i++) { NSButton *b = [NSButton buttonWithImage: [NSImage pearSymbol: ic[i] accessibilityDescription: nil] target: nil action: NULL]; b.bezelStyle = NSBezelStyleCircular; b.frame = NSMakeRect(W - 48, 60 + i * 44, 34, 34); b.autoresizingMask = NSViewMinXMargin; b.enabled = NO; [_content addSubview: b]; } }
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: [self symbolFor: key] ?: @"questionmark" accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 56 weight: NSFontWeightLight]; iv.contentTintColor = Accent(); iv.frame = NSMakeRect(0, H / 2 - 110, W - (map ? 0 : 0), 70); iv.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin; [_content addSubview: iv];
	NSTextField *t = [self label: title font: [NSFont systemFontOfSize: 22 weight: NSFontWeightBold] color: nil frame: NSMakeRect(0, H / 2 - 30, W, 28)]; t.alignment = NSTextAlignmentCenter; t.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin; [_content addSubview: t];
	NSTextField *m = [self wrap: Cfg()[@"message"] font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(W / 2 - 200, H / 2 + 6, 400, 60)]; m.alignment = NSTextAlignmentCenter; m.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [_content addSubview: m];
}
- (NSString *)symbolFor: (NSString *)key { for (PRow *r in _rows) if ([r.key isEqual: key]) return r.symbol; return nil; }
#pragma mark Files
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == _srcList ? (NSInteger)_rows.count : (NSInteger)_files.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if (t == _srcList) return [self sourceCell: _rows[r] row: r];
	NSTextField *x = [NSTextField labelWithString: [_files[r] lastPathComponent].stringByDeletingPathExtension]; x.lineBreakMode = NSLineBreakByTruncatingTail; return x;
}
- (void)openFile: (id)s { NSInteger r = _table.clickedRow; if (r >= 0 && r < (NSInteger)_files.count) [NSWorkspace.sharedWorkspace openURL: [NSURL fileURLWithPath: _files[r]]]; }
#pragma mark First run
- (NSView *)iconView: (NSString *)sym size: (CGFloat)sz {
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, sz, sz)]; v.wantsLayer = YES; v.layer.cornerRadius = sz * 0.22; v.layer.masksToBounds = YES; NSColor *a = Accent();
	CAGradientLayer *g = [CAGradientLayer layer]; g.frame = v.bounds; g.colors = @[(id)[a blendedColorWithFraction: 0.35 ofColor: NSColor.whiteColor].CGColor, (id)a.CGColor]; [v.layer addSublayer: g];
	NSImageView *i = [NSImageView imageViewWithImage: [NSImage pearSymbol: sym accessibilityDescription: nil]]; i.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: sz * 0.5 weight: NSFontWeightRegular]; i.contentTintColor = NSColor.whiteColor; i.frame = v.bounds; [v addSubview: i]; return v;
}
- (void)showFirstRun {
	NSDictionary *s = Cfg()[@"sheet"]; NSString *style = s[@"style"]; BOOL page = [style isEqual: @"page"], dialog = [style isEqual: @"dialog"];
	CGFloat w = page ? NSWidth(_bg.bounds) : (dialog ? 586 : 482), h = page ? NSHeight(_bg.bounds) : (dialog ? 476 : 600);
	PFlip *v = [[PFlip alloc] initWithFrame: NSMakeRect(0, 0, w, h)]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	CGFloat mx = page ? 280 : (dialog ? 68 : 60), cw = page ? 340 : w - 2 * mx; NSColor *acc = Accent(); NSArray *lines = s[@"heading"];
	CGFloat y = page ? 40 : (dialog ? 80 : 100);
	if ([s[@"symbol"] length]) { NSView *ic = [self iconView: s[@"symbol"] size: page ? 56 : 70]; ic.frame = NSMakeRect(mx, y, NSWidth(ic.frame), NSHeight(ic.frame)); [v addSubview: ic]; y += (page ? 56 : 70) + (page ? 14 : 36); }
	else y = h / 2 - 110;
	CGFloat hs = [s[@"headingSize"] doubleValue] ?: 17, lh = hs * 1.25;
	for (NSUInteger i = 0; i < lines.count; i++) { NSTextField *t = [self label: lines[i] font: [NSFont systemFontOfSize: hs weight: page ? NSFontWeightHeavy : NSFontWeightBold] color: ([s[@"twoColor"] boolValue] && i == lines.count - 1) ? acc : nil frame: NSMakeRect(mx, y, cw, lh)]; if (!page && !dialog && !s[@"symbol"]) t.alignment = NSTextAlignmentCenter; [v addSubview: t]; y += lh; }
	y += 8; NSTextField *b = [self wrap: s[@"body"] font: [NSFont systemFontOfSize: page ? 15 : 13] color: nil frame: NSMakeRect(mx, y, cw, 56)]; if (!s[@"symbol"]) b.alignment = NSTextAlignmentCenter; [v addSubview: b];
	if ([s[@"note"] length]) [v addSubview: [self label: s[@"note"] font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor frame: NSMakeRect(mx, y + 62, cw, 14)]];
	if ([s[@"privacy"] length]) { CGFloat py = page ? 468 : h - (dialog ? 181 : 258); NSImageView *pi = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"person.2.fill" accessibilityDescription: @"Personal Data Use"]]; pi.contentTintColor = acc; pi.frame = NSMakeRect(mx - 2, py, 34, 24); [v addSubview: pi]; [v addSubview: [self wrap: s[@"privacy"] font: [NSFont systemFontOfSize: 10.5] color: NSColor.secondaryLabelColor frame: NSMakeRect(mx, py + 30, cw, 70)]]; }
	NSButton *go = [NSButton buttonWithTitle: s[@"primary"] target: self action: @selector(dismissFirstRun:)]; go.bezelStyle = NSBezelStyleRounded; go.controlSize = NSControlSizeLarge; go.bezelColor = acc; go.keyEquivalent = @"\r";
	CGFloat bw = [s[@"buttonWidth"] doubleValue] ?: 140, bh = dialog ? 28 : (page ? 38 : 36), by = page ? 600 : h - (dialog ? 50 : 72);
	go.frame = NSMakeRect(page ? 318 : (w - bw) / 2 + ([s[@"secondary"] length] ? 60 : 0), by, bw, bh); [v addSubview: go];
	if ([s[@"secondary"] length]) { NSButton *no = [NSButton buttonWithTitle: s[@"secondary"] target: self action: @selector(dismissFirstRun:)]; no.bordered = NO; no.frame = NSMakeRect(w / 2 - 190, by + 8, 80, 18); [v addSubview: no]; }
	if (page) { v.wantsLayer = YES; v.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; _overlay = v; v.frame = _bg.bounds; [_bg addSubview: v]; _sideItem.collapsed = YES; _content.hidden = YES; return; }
	NSWindow *sh = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, w, h) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; sh.contentView = v; _overlay = sh; [_win beginSheet: sh completionHandler: nil];
}
- (void)dismissFirstRun: (id)s {
	[NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"];
	if ([_overlay isKindOfClass: NSWindow.class]) [_win endSheet: (NSWindow *)_overlay]; else { [_overlay removeFromSuperview]; _sideItem.collapsed = NO; _content.hidden = NO; }
	_overlay = nil;
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("%s: %lu sidebar entries, menus %s\n", [Cfg()[@"name"] UTF8String], (unsigned long)[Cfg()[@"items"] count], [Cfg()[@"menus"] length] ? "ok" : "missing"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PApp *d = [PApp new]; a.delegate = d; [a run];
	}
	return 0;
}
