/* Stocks (com.apple.stocks) as a program on the Mac's AppKit: the watchlist on the left (symbol, name, price, change), the detail on the
 * right (header, range selector, chart, key figures), toolbar with the sidebar toggle and the search field.  Written for pearOS
 * (docs/development/DEFAULT-APPS.md).  Quotes come from an online service of Apple's: not available here, prices show "-" and the
 * chart stays empty.  The watchlist is kept in the program's preferences. */
#import "menu.h"

static NSArray<NSString *> *Watch(void) {
	NSArray *w = [NSUserDefaults.standardUserDefaults arrayForKey: @"WatchlistSymbols"];
	return w ?: @[@"^DJI", @"^GSPC", @"^IXIC", @"AAPL", @"MSFT", @"GOOGL", @"AMZN", @"NVDA"];
}
static NSString *NameOf(NSString *s) {
	static NSDictionary *d; if (!d) d = @{@"^DJI": @"Dow Jones Industrial Average", @"^GSPC": @"S&P 500", @"^IXIC": @"Nasdaq Composite", @"AAPL": @"Apple Inc.", @"MSFT": @"Microsoft Corporation", @"GOOGL": @"Alphabet Inc.", @"AMZN": @"Amazon.com, Inc.", @"NVDA": @"NVIDIA Corporation"};
	return d[s] ?: s;
}
static NSString *Shown(NSString *s) { return [s hasPrefix: @"^"] ? [s substringFromIndex: 1] : s; }

@interface STChart : NSView @property (copy) NSString *range; @end
@implementation STChart
- (void)drawRect: (NSRect)r {
	[NSColor.separatorColor setStroke]; NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = 0.5; CGFloat dash[] = {2, 3}; [p setLineDash: dash count: 2 phase: 0];
	for (int i = 0; i < 5; i++) { CGFloat y = NSHeight(self.bounds) * (i + 0.5) / 5; [p moveToPoint: NSMakePoint(0, y)]; [p lineToPoint: NSMakePoint(NSWidth(self.bounds), y)]; } [p stroke];
	NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.secondaryLabelColor};
	NSString *t = @"No data available"; NSSize z = [t sizeWithAttributes: a]; [t drawAtPoint: NSMakePoint((NSWidth(self.bounds) - z.width) / 2, (NSHeight(self.bounds) - z.height) / 2) withAttributes: a];
}
@end

@interface STApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate>
@end
@implementation STApp {
	NSWindow *_win; NSTableView *_table; NSTextField *_sym, *_name, *_price; NSSegmentedControl *_range; STChart *_chart; NSMutableArray<NSString *> *_list; NSMutableArray<NSTextField *> *_vals; NSSplitView *_split; NSSearchField *_search; NSView *_welcome;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_list = [Watch() mutableCopy]; [self buildMenu]; [self buildWindow];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	PMenuBuild(@"Stocks\n  About Stocks\n  ---\n  ---\n  Provide Stocks Feedback\n  ---\n  Clear Recommendations Data\n  ---\n  Reset Identifier…\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Stocks\n  Hide Others\n  Show All\n  ---\n  Quit Stocks\n  Quit and Keep Windows\n"
"File\n  New Window\n  New Tab\n  New Watchlist\n  Manage Watchlists\n  ---\n  Share…\n  ---\n  Add to Watchlist\n  Add to Favorite Watchlists…\n    My Symbols\n  ---\n  Report a Concern\n  ---\n  Close\n  Close All\n"
"Edit\n  Undo\n  Redo\n  ---\n  Cut\n  Copy\n  Paste\n  Paste and Match Style\n  Delete\n  Select All\n  ---\n  Copy Link\n  ---\n  Search\n  ---\n  Spelling and Grammar\n    Show Spelling and Grammar\n    Check Document Now\n    ---\n    Check Spelling While Typing\n    Check Grammar With Spelling\n    Correct Spelling Automatically\n  Speech\n    Start Speaking\n    Stop Speaking\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
"View\n  Show Tab Bar\n  Show All Tabs\n  ---\n  Refresh\n  ---\n  Hide Sidebar\n  ---\n  Back\n  ---\n  Previous Story\n  Next Story\n  ---\n  Show Previous Watchlist\n  Show Next Watchlist\n  ---\n  Go to Favorite Watchlist\n    My Symbols\n  ---\n  Sort Watchlist By\n    Manual\n    Price Change\n    Percentage Change\n    Market Cap\n    Symbol\n    Name\n  Watchlist Shows\n    Price Change\n    Percentage Change\n    Market Cap\n    ---\n    Currency\n  ---\n  Actual Size\n  Zoom In\n  Make Text Bigger\n  Zoom Out\n  Make Text Smaller\n  ---\n  Hide Toolbar\n  Customize Toolbar…\n  ---\n  Enter Full Screen\n"
"Window\n  Minimize\n  Zoom\n  ---\n  Bring All to Front\n"
"Help\n  Stocks Help\n  ---\n  About Stocks & Privacy\n", self, @{@"Delete": @[@"remove:", @"", @0]});
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Stocks"; _win.minSize = NSMakeSize(560, 400); [_win center]; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.titlebarAppearsTransparent = YES;
	NSSplitViewController *sc = [NSSplitViewController new];
	// sidebar
	NSViewController *sv = [NSViewController new]; NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 280, 600)];
	_table = [[NSTableView alloc] initWithFrame: ss.bounds]; _table.headerView = nil; _table.rowHeight = 56; _table.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: c]; _table.dataSource = self; _table.delegate = self; ss.documentView = _table; ss.drawsBackground = NO; sv.view = ss;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sv]; si.minimumThickness = 240; si.maximumThickness = 400; [sc addSplitViewItem: si];
	// detail
	NSViewController *dc = [NSViewController new]; NSView *dv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 540, 600)]; dc.view = dv;
	_sym = [NSTextField labelWithString: @""]; _sym.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightBold];
	_name = [NSTextField labelWithString: @""]; _name.textColor = NSColor.secondaryLabelColor;
	_price = [NSTextField labelWithString: @"-"]; _price.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightMedium]; _price.alignment = NSTextAlignmentRight;
	_range = [NSSegmentedControl segmentedControlWithLabels: @[@"1D", @"1W", @"1M", @"3M", @"6M", @"1Y", @"2Y", @"5Y", @"10Y", @"MAX"] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(rangeChanged:)]; _range.selectedSegment = 0;
	_chart = [[STChart alloc] initWithFrame: NSZeroRect];
	NSArray *keys = @[@"Open", @"High", @"Low", @"Volume", @"P/E", @"Mkt Cap", @"52W High", @"52W Low", @"Avg Vol", @"Yield"]; NSMutableArray *grid = [NSMutableArray array]; _vals = [NSMutableArray array];
	NSMutableArray *rows = [NSMutableArray array];
	for (NSUInteger i = 0; i < keys.count; i += 2) {
		NSMutableArray *row = [NSMutableArray array];
		for (NSUInteger k = i; k < i + 2; k++) { NSTextField *l = [NSTextField labelWithString: keys[k]]; l.textColor = NSColor.secondaryLabelColor; l.font = [NSFont systemFontOfSize: 12]; NSTextField *v = [NSTextField labelWithString: @"-"]; v.font = [NSFont systemFontOfSize: 12]; v.alignment = NSTextAlignmentRight; [_vals addObject: v]; [row addObject: l]; [row addObject: v]; }
		[rows addObject: row];
	}
	NSGridView *g = [NSGridView gridViewWithViews: rows]; g.rowSpacing = 6; g.columnSpacing = 12; [g columnAtIndex: 1].xPlacement = NSGridCellPlacementTrailing; [g columnAtIndex: 3].xPlacement = NSGridCellPlacementTrailing; g.translatesAutoresizingMaskIntoConstraints = NO; (void)grid;
	for (NSView *v in @[_sym, _name, _price, _range, _chart]) { v.translatesAutoresizingMaskIntoConstraints = NO; [dv addSubview: v]; } [dv addSubview: g];
	[NSLayoutConstraint activateConstraints: @[
		[_sym.leadingAnchor constraintEqualToAnchor: dv.leadingAnchor constant: 24], [_sym.topAnchor constraintEqualToAnchor: dv.topAnchor constant: 52],
		[_name.leadingAnchor constraintEqualToAnchor: _sym.leadingAnchor], [_name.topAnchor constraintEqualToAnchor: _sym.bottomAnchor constant: 2],
		[_price.trailingAnchor constraintEqualToAnchor: dv.trailingAnchor constant: -24], [_price.centerYAnchor constraintEqualToAnchor: _sym.centerYAnchor],
		[_range.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_range.topAnchor constraintEqualToAnchor: _name.bottomAnchor constant: 16],
		[_chart.leadingAnchor constraintEqualToAnchor: dv.leadingAnchor constant: 24], [_chart.trailingAnchor constraintEqualToAnchor: dv.trailingAnchor constant: -24], [_chart.topAnchor constraintEqualToAnchor: _range.bottomAnchor constant: 12], [_chart.heightAnchor constraintEqualToConstant: 240],
		[g.leadingAnchor constraintEqualToAnchor: dv.leadingAnchor constant: 24], [g.trailingAnchor constraintEqualToAnchor: dv.trailingAnchor constant: -24], [g.topAnchor constraintEqualToAnchor: _chart.bottomAnchor constant: 16]]];
	NSSplitViewItem *di = [NSSplitViewItem splitViewItemWithViewController: dc]; di.minimumThickness = 320; [sc addSplitViewItem: di];
	_win.contentViewController = sc; [_win setFrame: NSMakeRect(128, 800 - 31 - 698, 1024, 698) display: NO];
	// toolbar
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.delegate = (id)self; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	[_table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
	if (![NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]) [self showWelcome];
}
- (void)showWelcome {
	/* positions are the original's, read with the accessibility API (window 1024 x 698): y here counts from the bottom */
	NSView *c = _win.contentView; NSView *w = [[NSView alloc] initWithFrame: c.bounds]; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.wantsLayer = YES; w.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; _welcome = w;
	NSColor *blue = [NSColor colorWithRed: 0.2 green: 0.62 blue: 1 alpha: 1];
	NSTextField *a = [NSTextField labelWithString: @"Welcome to"], *b = [NSTextField labelWithString: @"Stocks"]; a.font = b.font = [NSFont systemFontOfSize: 56 weight: NSFontWeightHeavy]; b.textColor = blue; a.alignment = b.alignment = NSTextAlignmentCenter; a.frame = NSMakeRect(337, 565, 350, 66); b.frame = NSMakeRect(337, 499, 350, 66); [w addSubview: a]; [w addSubview: b];
	NSArray *rows = @[@[@"chart.line.uptrend.xyaxis", @"Market Data", @"View stock quotes, interactive charts, and other financial metrics.", @466, @422], @[@"newspaper", @"Business News", @"Read the latest stories driving the market.", @385, @363], @[@"laptopcomputer.and.iphone", @"On All Your Devices", @"Use iCloud to view your symbols and watchlists across your devices.", @307, @263]];
	for (NSArray *r in rows) {
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: r[0] accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 44 weight: NSFontWeightLight]; iv.contentTintColor = blue; iv.frame = NSMakeRect(250, [r[3] doubleValue] - 20, 90, 70); [w addSubview: iv];
		NSTextField *t = [NSTextField labelWithString: r[1]]; t.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightSemibold]; t.frame = NSMakeRect(365, [r[3] doubleValue], 303, 22); [w addSubview: t];
		NSTextField *d = [NSTextField wrappingLabelWithString: r[2]]; d.font = [NSFont systemFontOfSize: 15]; d.frame = NSMakeRect(365, [r[4] doubleValue], 392, 44); [w addSubview: d]; }
	NSImageView *pi = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"person.2.fill" accessibilityDescription: @"Personal Data Use"]]; pi.contentTintColor = blue; pi.frame = NSMakeRect(292, 163, 34, 24); [w addSubview: pi];
	NSTextField *p = [NSTextField wrappingLabelWithString: @"Stocks uses the symbols you add to show quotes and news.  Your watchlists stay on this computer."]; p.font = [NSFont systemFontOfSize: 10.5]; p.textColor = NSColor.secondaryLabelColor; p.frame = NSMakeRect(292, 107, 440, 52); [w addSubview: p];
	NSButton *go = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(dismissWelcome:)]; go.bezelStyle = NSBezelStyleRounded; go.keyEquivalent = @"\r"; go.frame = NSMakeRect(332, 40, 360, 35); go.controlSize = NSControlSizeLarge; [w addSubview: go];
	[c addSubview: w];
}
- (void)dismissWelcome: (id)s { [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"]; [_welcome removeFromSuperview]; _welcome = nil; }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"search", @"add"]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; _search = s.searchField; _search.placeholderString = @"Search"; _search.delegate = self; s.label = @"Search"; return s; }
	if ([i isEqual: @"add"]) { NSToolbarItem *a = [[NSToolbarItem alloc] initWithItemIdentifier: i]; a.image = [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: nil]; a.label = @"Add"; a.target = self; a.action = @selector(addSymbol:); return a; }
	return nil;
}
- (void)addSymbol: (id)s { [_win makeFirstResponder: _search]; }
- (void)controlTextDidEndEditing: (NSNotification *)n {
	NSString *t = [_search.stringValue.uppercaseString stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!t.length || [_list containsObject: t]) return;
	[_list addObject: t]; [NSUserDefaults.standardUserDefaults setObject: _list forKey: @"WatchlistSymbols"]; _search.stringValue = @""; [_table reloadData];
}
- (void)remove: (id)s { NSInteger r = _table.selectedRow; if (r < 0) return; [_list removeObjectAtIndex: r]; [NSUserDefaults.standardUserDefaults setObject: _list forKey: @"WatchlistSymbols"]; [_table reloadData]; [self tableViewSelectionDidChange: nil]; }
- (void)rangeChanged: (id)s { _chart.needsDisplay = YES; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _list.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSString *s = _list[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 280, 56)];
	NSTextField *a = [NSTextField labelWithString: Shown(s)], *b = [NSTextField labelWithString: NameOf(s)], *p = [NSTextField labelWithString: @"-"];
	a.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; b.font = [NSFont systemFontOfSize: 11]; b.textColor = NSColor.secondaryLabelColor; b.lineBreakMode = NSLineBreakByTruncatingTail; p.font = [NSFont systemFontOfSize: 15]; p.alignment = NSTextAlignmentRight;
	a.frame = NSMakeRect(12, 30, 130, 20); b.frame = NSMakeRect(12, 10, 140, 15); p.frame = NSMakeRect(170, 30, 98, 20);
	NSTextField *ch = [NSTextField labelWithString: @"-"]; ch.font = [NSFont systemFontOfSize: 12]; ch.alignment = NSTextAlignmentCenter; ch.textColor = NSColor.secondaryLabelColor; ch.frame = NSMakeRect(188, 8, 80, 18);
	[v addSubview: a]; [v addSubview: b]; [v addSubview: p]; [v addSubview: ch]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	NSInteger r = _table.selectedRow; NSString *s = r >= 0 ? _list[r] : nil; _sym.stringValue = s ? Shown(s) : @""; _name.stringValue = s ? NameOf(s) : @""; _price.stringValue = s ? @"-" : @"";
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("watchlist: %lu symbols\n", (unsigned long)Watch().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; STApp *d = [STApp new]; a.delegate = d; [a run];
	}
	return 0;
}
