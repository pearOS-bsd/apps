/* Stocks (com.apple.stocks) as a program on the Mac's AppKit: the welcome page, the floating watchlist panel (search field, ellipsis menu,
 * Business News row, a row for each symbol with name, sparkline, price and change pill), the news column (a section for each symbol)
 * and the symbol page (range selector, chart, key figures).  Written for pearOS (docs/development/DEFAULT-APPS.md).
 * Data: public endpoints that need no key (see data.h): Yahoo Finance chart endpoint (unofficial), CoinGecko, ECB via Frankfurter,
 * Finnhub with the user's own key.  The original asks Apple's own service, which we do not have.  The default watchlist is the
 * one the original shows on a new account (read on the Mac VM); the user's list is kept in the preferences (WatchlistSymbols). */
#import "menu.h"
#import "data.h"

static NSArray<NSDictionary *> *DefaultWatch(void) { /* symbol, label: as the original's first run lists them (accessibility tree, 2026-12-16) */
	return @[@{@"s": @"^DJI", @"l": @"Dow Jones"}, @{@"s": @"^GSPC", @"l": @"S&P 500"}, @{@"s": @"AAPL"}, @{@"s": @"BA"}, @{@"s": @"BRK-B"}, @{@"s": @"DIS"}, @{@"s": @"GE"}, @{@"s": @"HD"}, @{@"s": @"NKE"}];
}
static NSMutableArray<NSDictionary *> *Watch(void) {
	NSArray *w = [NSUserDefaults.standardUserDefaults arrayForKey: @"WatchlistItems"]; return [(w ?: DefaultWatch()) mutableCopy];
}
static NSString *Fmt(double v, int dec) { if (isnan(v)) return @"-"; static NSNumberFormatter *f; if (!f) { f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; } f.minimumFractionDigits = dec; f.maximumFractionDigits = dec; return [f stringFromNumber: @(v)]; }
static NSString *Signed(double v, int dec) { if (isnan(v)) return @"-"; return [NSString stringWithFormat: @"%@%@", v >= 0 ? @"+" : @"-", Fmt(fabs(v), dec)]; }
static NSString *Big(double v) { if (isnan(v)) return @"-"; if (v >= 1e12) return [NSString stringWithFormat: @"%@T", Fmt(v / 1e12, 2)]; if (v >= 1e9) return [NSString stringWithFormat: @"%@B", Fmt(v / 1e9, 2)]; if (v >= 1e6) return [NSString stringWithFormat: @"%@M", Fmt(v / 1e6, 2)]; return Fmt(v, 0); }
static NSString *Ago(NSDate *d) { if (!d) return @""; int m = (int)(-d.timeIntervalSinceNow / 60); if (m < 1) return @"now"; if (m < 60) return [NSString stringWithFormat: @"%dm ago", m]; if (m < 1440) return [NSString stringWithFormat: @"%dh ago", m / 60]; return [NSString stringWithFormat: @"%dd ago", m / 1440]; }
static NSColor *Up(void) { return [NSColor colorWithRed: 0.20 green: 0.78 blue: 0.35 alpha: 1]; }
static NSColor *Down(void) { return [NSColor colorWithRed: 1 green: 0.27 blue: 0.23 alpha: 1]; }
static NSString *Shown(NSString *s) { return [s hasPrefix: @"^"] ? [s substringFromIndex: 1] : s; }

@interface STFlip : NSView @end
@implementation STFlip - (BOOL)isFlipped { return YES; } @end

/* a line chart: the sparkline of a row (no axes) or the chart of the symbol page (axes and area) */
@interface STSpark : STFlip @property (copy) NSArray<NSNumber *> *vals; @property double base; @property BOOL big; @property (strong) NSColor *color; @end
@implementation STSpark
- (void)drawRect: (NSRect)r {
	NSArray *v = _vals; if (v.count < 2) return; double lo = 1e300, hi = -1e300; for (NSNumber *n in v) { lo = MIN(lo, n.doubleValue); hi = MAX(hi, n.doubleValue); }
	if (!isnan(_base)) { lo = MIN(lo, _base); hi = MAX(hi, _base); } if (hi - lo < 1e-9) { hi += 1; lo -= 1; }
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds); NSBezierPath *p = [NSBezierPath bezierPath];
	for (NSUInteger i = 0; i < v.count; i++) { NSPoint pt = NSMakePoint(W * i / (v.count - 1), H - 2 - (H - 4) * ([v[i] doubleValue] - lo) / (hi - lo)); if (i) [p lineToPoint: pt]; else [p moveToPoint: pt]; }
	NSBezierPath *a = [p copy]; [a lineToPoint: NSMakePoint(W, H)]; [a lineToPoint: NSMakePoint(0, H)]; [a closePath];
	NSGradient *g = [[NSGradient alloc] initWithStartingColor: [_color colorWithAlphaComponent: 0.35] endingColor: [_color colorWithAlphaComponent: 0]]; [g drawInBezierPath: a angle: 90];
	if (!isnan(_base)) { NSBezierPath *d = [NSBezierPath bezierPath]; CGFloat y = H - 2 - (H - 4) * (_base - lo) / (hi - lo); [d moveToPoint: NSMakePoint(0, y)]; [d lineToPoint: NSMakePoint(W, y)]; CGFloat dash[] = {2, 2}; [d setLineDash: dash count: 2 phase: 0]; d.lineWidth = 0.7; [[NSColor.tertiaryLabelColor colorWithAlphaComponent: 0.8] setStroke]; [d stroke]; }
	p.lineWidth = _big ? 1.6 : 1.2; p.lineJoinStyle = NSLineJoinStyleRound; [_color setStroke]; [p stroke];
}
@end

@interface STRow : STFlip @property (copy) NSString *sym; @property BOOL on; @property (weak) id target; @end
@implementation STRow
- (void)drawRect: (NSRect)r { if (_on) { NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 4, 2) xRadius: 12 yRadius: 12]; [[NSColor colorWithWhite: 0.5 alpha: 0.25] setFill]; [p fill]; } }
- (void)mouseDown: (NSEvent *)e { [_target performSelector: @selector(pickRow:) withObject: self]; }
@end

@interface STApp : NSObject <NSApplicationDelegate, NSSearchFieldDelegate>
@end
@implementation STApp {
	NSWindow *_win; NSSplitViewController *_splitVC; NSSplitViewItem *_sideItem; NSView *_bg, *_panel, *_welcome; NSScrollView *_side, *_main; NSSearchField *_search; NSTextField *_status;
	NSMutableArray<NSDictionary *> *_list; NSMutableDictionary<NSString *, SQuote *> *_quotes; NSMutableDictionary<NSString *, NSArray *> *_news; NSString *_sel; NSString *_range; SQuote *_detail; NSTimer *_timer; BOOL _pct; NSInteger _gen;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_list = Watch(); _quotes = [NSMutableDictionary dictionary]; _news = [NSMutableDictionary dictionary]; _range = @"1D"; _pct = [NSUserDefaults.standardUserDefaults boolForKey: @"ShowPercent"];
	[self buildMenu]; [self buildWindow]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	[self refreshQuotes]; _timer = [NSTimer scheduledTimerWithTimeInterval: 60 target: self selector: @selector(refreshQuotes) userInfo: nil repeats: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	PMenuBuild(@"Stocks\n  About Stocks\n  Data Source…\n  ---\n  ---\n  Provide Stocks Feedback\n  ---\n  Clear Recommendations Data\n  ---\n  Reset Identifier…\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Stocks\n  Hide Others\n  Show All\n  ---\n  Quit Stocks\n  Quit and Keep Windows\n"
"File\n  New Window\n  New Tab\n  New Watchlist\n  Manage Watchlists\n  ---\n  Share…\n  ---\n  Add to Watchlist\n  Add to Favorite Watchlists…\n    My Symbols\n  ---\n  Report a Concern\n  ---\n  Close\n  Close All\n"
"Edit\n  Undo\n  Redo\n  ---\n  Cut\n  Copy\n  Paste\n  Paste and Match Style\n  Delete\n  Select All\n  ---\n  Copy Link\n  ---\n  Search\n  ---\n  Spelling and Grammar\n    Show Spelling and Grammar\n    Check Document Now\n    ---\n    Check Spelling While Typing\n    Check Grammar With Spelling\n    Correct Spelling Automatically\n  Speech\n    Start Speaking\n    Stop Speaking\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
"View\n  Show Tab Bar\n  Show All Tabs\n  ---\n  Refresh\n  ---\n  Hide Sidebar\n  ---\n  Back\n  ---\n  Previous Story\n  Next Story\n  ---\n  Show Previous Watchlist\n  Show Next Watchlist\n  ---\n  Go to Favorite Watchlist\n    My Symbols\n  ---\n  Sort Watchlist By\n    Manual\n    Price Change\n    Percentage Change\n    Market Cap\n    Symbol\n    Name\n  Watchlist Shows\n    Price Change\n    Percentage Change\n    Market Cap\n    ---\n    Currency\n  ---\n  Actual Size\n  Zoom In\n  Make Text Bigger\n  Zoom Out\n  Make Text Smaller\n  ---\n  Hide Toolbar\n  Customize Toolbar…\n  ---\n  Enter Full Screen\n"
"Window\n  Minimize\n  Zoom\n  ---\n  Bring All to Front\n"
"Help\n  Stocks Help\n  ---\n  About Stocks & Privacy\n", self, @{@"Hide Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @"Refresh": @[@"refreshAction:", @"r", @(NSEventModifierFlagCommand)], @"Price Change": @[@"showChange:", @"", @0], @"Percentage Change": @[@"showPercent:", @"", @0], @"Data Source…": @[@"chooseSource:", @"", @0], @"Delete": @[@"delete:", @"", @0]});
}
- (NSTextField *)label: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r { NSTextField *x = [NSTextField labelWithString: t]; x.font = f; if (c) x.textColor = c; x.frame = r; return x; }
- (NSTextField *)wrap: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; if (c) x.textColor = c; x.frame = r; return x; }
#pragma mark Window
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Stocks"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.minSize = NSMakeSize(640, 400); _win.releasedWhenClosed = NO; _win.restorable = NO;
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around the sidebar's view */
	_main = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 678, 698)]; _main.drawsBackground = NO; _main.hasVerticalScroller = YES; _main.scrollerStyle = NSScrollerStyleOverlay; _main.automaticallyAdjustsContentInsets = NO; _main.contentInsets = NSEdgeInsetsZero; _main.contentView.drawsBackground = NO; _main.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *sv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 330, 698)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _panel = sv;
	_search = [[NSSearchField alloc] initWithFrame: NSMakeRect(10, 592, 310, 36)]; _search.placeholderString = @"Stocks"; _search.delegate = self; _search.autoresizingMask = NSViewMinYMargin; [sv addSubview: _search];
	NSPopUpButton *more = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(276, 642, 48, 28) pullsDown: YES]; more.bordered = NO; more.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; [more addItemWithTitle: @""]; more.itemArray.firstObject.image = [NSImage imageWithSystemSymbolName: @"ellipsis" accessibilityDescription: @"More options"]; [more addItemWithTitle: @"Data Source…"]; more.itemArray.lastObject.target = self; more.itemArray.lastObject.action = @selector(chooseSource:); [sv addSubview: more];
	_side = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 46, 330, 540)]; _side.drawsBackground = NO; _side.hasVerticalScroller = YES; _side.automaticallyAdjustsContentInsets = NO; _side.contentInsets = NSEdgeInsetsZero; _side.contentView.drawsBackground = NO; _side.autoresizingMask = NSViewHeightSizable; [sv addSubview: _side];
	_status = [self label: @"" font: [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold] color: NSColor.secondaryLabelColor frame: NSMakeRect(18, 14, 300, 16)]; [sv addSubview: _status];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = _main;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 260; si.maximumThickness = 420; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"STTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_splitVC = svc; _sideItem = si; _win.contentViewController = svc; [_win setFrame: keep display: NO]; _bg = svc.view;
	[self rebuildSidebar]; [self rebuildMain];
	if (![NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]) [self showWelcome];
	[_win setFrame: NSMakeRect(128, 800 - 31 - 698, 1024, 698) display: NO]; [_win makeFirstResponder: nil];
}
- (void)toggleSidebar: (id)s { [_splitVC toggleSidebar: s]; }
#pragma mark Data
- (void)refreshAction: (id)s { [self refreshQuotes]; }
- (void)refreshQuotes { [self fetchFrom: 0 generation: ++_gen]; if (_sel) [self loadDetail]; }
- (void)fetchFrom: (NSUInteger)i generation: (NSInteger)g { /* one symbol after the other: the endpoints throttle bursts */
	if (i >= _list.count || g != _gen) return; NSString *sym = _list[i][@"s"];
	FetchQuote(sym, @"1D", ^(SQuote *q) { self->_quotes[sym] = q; [self rebuildSidebar]; if (!self->_sel) [self rebuildMain]; [self fetchFrom: i + 1 generation: g]; });
}
- (void)loadDetail {
	NSString *sym = _sel; FetchQuote(sym, _range, ^(SQuote *q) { if ([sym isEqual: self->_sel]) { self->_detail = q; [self rebuildMain]; } });
}
- (NSString *)sourceNote {
	NSMutableOrderedSet *s = [NSMutableOrderedSet orderedSet]; for (SQuote *q in _quotes.allValues) if (q.source && !q.error) [s addObject: q.source];
	NSInteger bad = 0; for (SQuote *q in _quotes.allValues) if (q.error) bad++;
	if (!s.count && bad) return @"Data unavailable"; return s.count ? [@"Data: " stringByAppendingString: [s.array componentsJoinedByString: @", "]] : @"";
}
#pragma mark Sidebar
- (void)rebuildSidebar {
	CGFloat y = 0; NSView *l = [[STFlip alloc] initWithFrame: NSMakeRect(0, 0, 330, 70 + _list.count * 61)];
	STRow *news = [[STRow alloc] initWithFrame: NSMakeRect(0, 6, 330, 64)]; news.sym = nil; news.on = _sel == nil; news.target = self; [l addSubview: news];
	[news addSubview: [self label: @"Business News" font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(18, 12, 250, 20)]]; [news addSubview: [self label: @"From Yahoo Finance" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(18, 34, 280, 15)]];
	y = 70;
	for (NSDictionary *it in _list) {
		NSString *sym = it[@"s"]; SQuote *q = _quotes[sym]; STRow *r = [[STRow alloc] initWithFrame: NSMakeRect(0, y, 330, 61)]; r.sym = sym; r.on = [sym isEqual: _sel]; r.target = self;
		[r addSubview: [self label: it[@"l"] ?: Shown(sym) font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(18, 9, 140, 20)]];
		NSTextField *nm = [self label: q.name ?: @"" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(18, 31, 130, 15)]; nm.lineBreakMode = NSLineBreakByTruncatingTail; [r addSubview: nm];
		if (q.series.count > 1) { STSpark *sp = [[STSpark alloc] initWithFrame: NSMakeRect(150, 16, 60, 28)]; sp.vals = q.series; sp.base = q.prev; sp.color = q.change >= 0 ? Up() : Down(); [r addSubview: sp]; }
		NSTextField *p = [self label: q && !q.error ? Fmt(q.price, 2) : (q ? @"–" : @"") font: [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold] color: nil frame: NSMakeRect(212, 8, 98, 20)]; p.alignment = NSTextAlignmentRight; [r addSubview: p];
		if (q && !q.error) { NSView *pill = [[STFlip alloc] initWithFrame: NSMakeRect(251, 32, 59, 20)]; pill.wantsLayer = YES; pill.layer.cornerRadius = 5; pill.layer.backgroundColor = (q.change >= 0 ? Up() : Down()).CGColor;
			NSString *t = _pct ? [NSString stringWithFormat: @"%@%%", Signed(q.changePercent, 2)] : Signed(q.change, 2); NSTextField *pc = [self label: t font: [NSFont systemFontOfSize: 12 weight: NSFontWeightBold] color: NSColor.whiteColor frame: NSMakeRect(0, 2, 59, 16)]; pc.alignment = NSTextAlignmentCenter; [pill addSubview: pc]; [r addSubview: pill]; }
		NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(18, 60, 294, 1)]; line.boxType = NSBoxSeparator; [r addSubview: line]; [l addSubview: r]; y += 61;
	}
	NSPoint sc = _side.contentView.bounds.origin; _side.documentView = l; [_side.contentView scrollToPoint: sc]; _status.stringValue = [self sourceNote];
}
- (void)pickRow: (STRow *)r { _sel = r.sym; _detail = nil; [self rebuildSidebar]; [self rebuildMain]; if (_sel) [self loadDetail]; }
#pragma mark Main column
- (void)rebuildMain {
	CGFloat W = NSWidth(_main.frame); STFlip *d = [[STFlip alloc] initWithFrame: NSMakeRect(0, 0, W, 800)];
	if (_sel) { [self buildDetail: d width: W]; _main.documentView = d; return; }
	[d addSubview: [self label: @"Stocks" font: [NSFont systemFontOfSize: 28 weight: NSFontWeightHeavy] color: nil frame: NSMakeRect(40, 60, 120, 36)]];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"MMMM d"; [d addSubview: [self label: [f stringFromDate: NSDate.date] font: [NSFont systemFontOfSize: 28 weight: NSFontWeightHeavy] color: NSColor.tertiaryLabelColor frame: NSMakeRect(134, 60, 300, 36)]];
	CGFloat y = 114; CGFloat cw = (W - 80 - 24) / 2;
	for (NSDictionary *it in _list) {
		NSString *sym = it[@"s"]; SQuote *q = _quotes[sym]; if (!_news[sym]) { _news[sym] = @[]; FetchNews(sym, ^(NSArray *n) { self->_news[sym] = n; if (!self->_sel) [self rebuildMain]; }); }
		[d addSubview: [self label: it[@"l"] ?: Shown(sym) font: [NSFont systemFontOfSize: 20 weight: NSFontWeightBold] color: nil frame: NSMakeRect(40, y, 160, 26)]];
		if (q.name) [d addSubview: [self label: q.name font: [NSFont systemFontOfSize: 20] color: NSColor.secondaryLabelColor frame: NSMakeRect(40 + [(it[@"l"] ?: Shown(sym)) sizeWithAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 20 weight: NSFontWeightBold]}].width + 10, y, 420, 26)]];
		if (q && !q.error) { [d addSubview: [self label: Fmt(q.price, 2) font: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold] color: nil frame: NSMakeRect(40, y + 30, 90, 17)]]; [d addSubview: [self label: Signed(q.change, 2) font: [NSFont systemFontOfSize: 12] color: q.change >= 0 ? Up() : Down() frame: NSMakeRect(130, y + 31, 80, 16)]];
			[d addSubview: [self label: [q.state isEqual: @"live"] ? @"Live" : @"At Close" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(40, y + 48, 120, 14)]]; }
		else if (q.error) [d addSubview: [self label: [NSString stringWithFormat: @"Quote unavailable (%@)", q.error] font: [NSFont systemFontOfSize: 12] color: NSColor.secondaryLabelColor frame: NSMakeRect(40, y + 32, 400, 16)]];
		CGFloat ay = y + 76; NSArray *news = _news[sym];
		for (NSUInteger i = 0; i < MIN((NSUInteger)4, news.count); i++) { SNews *n = news[i]; CGFloat ax = 40 + (i % 2) * (cw + 24), by = ay + (i / 2) * 138;
			[d addSubview: [self label: n.publisher ?: @"" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(ax, by, cw, 14)]];
			NSTextField *t = [self wrap: n.title font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(ax, by + 16, cw, 60)]; t.maximumNumberOfLines = 3; [d addSubview: t];
			[d addSubview: [self label: Ago(n.date) font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(ax, by + 96, 100, 14)]];
			NSButton *hit = [[NSButton alloc] initWithFrame: NSMakeRect(ax, by, cw, 112)]; hit.bordered = NO; hit.title = @""; hit.target = self; hit.action = @selector(openLink:); hit.toolTip = n.link; [d addSubview: hit]; }
		CGFloat ey = ay + (MIN((NSUInteger)4, news.count) > 2 ? 2 : (news.count ? 1 : 0)) * 138; NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(40, ey + 6, W - 80, 1)]; line.boxType = NSBoxSeparator; [d addSubview: line];
		NSButton *more = [NSButton buttonWithTitle: [NSString stringWithFormat: @"MORE  %@  ▸", it[@"l"] ?: Shown(sym)] target: self action: @selector(openMore:)]; more.bordered = NO; more.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightBold]; more.toolTip = sym; more.frame = NSMakeRect(W - 40 - 220, ey + 16, 220, 18); more.alignment = NSTextAlignmentRight; [d addSubview: more];
		y = ey + 52;
	}
	d.frame = NSMakeRect(0, 0, W, MAX(y + 40, 400)); _main.documentView = d;
}
- (void)openLink: (NSButton *)b { if (b.toolTip) [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: b.toolTip]]; }
- (void)openMore: (NSButton *)b { NSString *s = b.toolTip; if (s) [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: [@"https://finance.yahoo.com/quote/" stringByAppendingString: Enc(s)]]]; }
#pragma mark Symbol page
- (void)buildDetail: (NSView *)d width: (CGFloat)W {
	SQuote *h = _quotes[_sel]; SQuote *q = _detail ?: h; NSDictionary *it = nil; for (NSDictionary *x in _list) if ([x[@"s"] isEqual: _sel]) it = x;
	[d addSubview: [self label: it[@"l"] ?: Shown(_sel) font: [NSFont systemFontOfSize: 28 weight: NSFontWeightHeavy] color: nil frame: NSMakeRect(40, 60, W - 80, 36)]];
	[d addSubview: [self label: h.name ?: @"" font: [NSFont systemFontOfSize: 15] color: NSColor.secondaryLabelColor frame: NSMakeRect(40, 98, W - 80, 20)]];
	if (h && !h.error) { NSTextField *p = [self label: [NSString stringWithFormat: @"%@ %@", Fmt(h.price, 2), h.currency ?: @""] font: [NSFont systemFontOfSize: 28 weight: NSFontWeightMedium] color: nil frame: NSMakeRect(40, 124, W - 80, 36)]; [d addSubview: p];
		[d addSubview: [self label: [NSString stringWithFormat: @"%@  (%@%%)   %@", Signed(h.change, 2), Signed(h.changePercent, 2), [h.state isEqual: @"live"] ? @"Live" : @"At Close"] font: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold] color: h.change >= 0 ? Up() : Down() frame: NSMakeRect(40, 162, W - 80, 18)]]; }
	else [d addSubview: [self label: h.error ? [NSString stringWithFormat: @"Quote unavailable (%@)", h.error] : @"Loading…" font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(40, 130, W - 80, 18)]];
	NSSegmentedControl *rg = [NSSegmentedControl segmentedControlWithLabels: @[@"1D", @"1W", @"1M", @"3M", @"6M", @"1Y", @"2Y", @"5Y", @"10Y", @"MAX"] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(rangeChanged:)]; rg.selectedSegment = [@[@"1D", @"1W", @"1M", @"3M", @"6M", @"1Y", @"2Y", @"5Y", @"10Y", @"MAX"] indexOfObject: _range]; rg.frame = NSMakeRect((W - 420) / 2, 196, 420, 26); [d addSubview: rg];
	STSpark *ch = [[STSpark alloc] initWithFrame: NSMakeRect(40, 236, W - 80, 260)]; ch.big = YES; ch.vals = q.series; ch.base = [_range isEqual: @"1D"] ? q.prev : NAN; double first = q.series.count ? [q.series.firstObject doubleValue] : NAN, last = q.series.count ? [q.series.lastObject doubleValue] : NAN; ch.color = [_range isEqual: @"1D"] ? (h.change >= 0 || isnan(h.change) ? Up() : Down()) : ((isnan(first) || last >= first) ? Up() : Down()); [d addSubview: ch];
	if (q.series.count < 2) { NSTextField *nd = [self label: q.error ?: (_detail ? @"No chart data for this range" : @"Loading…") font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(40, 350, W - 80, 18)]; nd.alignment = NSTextAlignmentCenter; [d addSubview: nd]; }
	NSArray *rows = @[@[@"Open", Fmt(h.open, 2)], @[@"High", Fmt(h.high, 2)], @[@"Low", Fmt(h.low, 2)], @[@"Prev Close", Fmt(h.prev, 2)], @[@"Volume", Big(h.volume)], @[@"Mkt Cap", Big(h.mcap)], @[@"52W High", Fmt(h.w52h, 2)], @[@"52W Low", Fmt(h.w52l, 2)]];
	for (NSUInteger i = 0; i < rows.count; i++) { CGFloat x = 40 + (i % 2) * ((W - 80) / 2 + 12), y = 520 + (i / 2) * 26; CGFloat cw = (W - 80) / 2 - 12;
		[d addSubview: [self label: rows[i][0] font: [NSFont systemFontOfSize: 12] color: NSColor.secondaryLabelColor frame: NSMakeRect(x, y, 100, 16)]]; NSTextField *v = [self label: rows[i][1] font: [NSFont systemFontOfSize: 12] color: nil frame: NSMakeRect(x + 100, y, cw - 100, 16)]; v.alignment = NSTextAlignmentRight; [d addSubview: v]; }
	[d addSubview: [self label: [NSString stringWithFormat: @"Source: %@%@", h.source ?: @"-", [h.source isEqual: @"Yahoo Finance"] ? @" (unofficial endpoint, can be blocked)" : @""] font: [NSFont systemFontOfSize: 11] color: NSColor.tertiaryLabelColor frame: NSMakeRect(40, 640, W - 80, 14)]];
	d.frame = NSMakeRect(0, 0, W, 700);
}
- (void)rangeChanged: (NSSegmentedControl *)s { _range = [s labelForSegment: s.selectedSegment]; [self loadDetail]; }
#pragma mark Search, watchlist, source
- (void)controlTextDidEndEditing: (NSNotification *)n {
	NSString *t = [_search.stringValue.uppercaseString stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!t.length) return; _search.stringValue = @"";
	for (NSDictionary *it in _list) if ([it[@"s"] isEqual: t]) return;
	FetchQuote(t, @"1D", ^(SQuote *q) {
		if (q.error || isnan(q.price)) { NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: @"No results for “%@”.", t]; a.informativeText = q.error ?: @""; [a beginSheetModalForWindow: self->_win completionHandler: nil]; return; }
		self->_quotes[t] = q; [self->_list addObject: @{@"s": t}]; [NSUserDefaults.standardUserDefaults setObject: self->_list forKey: @"WatchlistItems"]; [self rebuildSidebar]; if (!self->_sel) [self rebuildMain];
	});
}
- (void)delete: (id)s { if (!_sel) return; NSString *x = _sel; for (NSDictionary *it in [_list copy]) if ([it[@"s"] isEqual: x]) [_list removeObject: it]; [NSUserDefaults.standardUserDefaults setObject: _list forKey: @"WatchlistItems"]; _sel = nil; [self rebuildSidebar]; [self rebuildMain]; }
- (void)showChange: (id)s { _pct = NO; [NSUserDefaults.standardUserDefaults setBool: NO forKey: @"ShowPercent"]; [self rebuildSidebar]; }
- (void)showPercent: (id)s { _pct = YES; [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"ShowPercent"]; [self rebuildSidebar]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { if ([i.parentItem.title isEqual: @"Watchlist Shows"]) { if ([i.title isEqual: @"Price Change"]) i.state = !_pct; if ([i.title isEqual: @"Percentage Change"]) i.state = _pct; } return YES; }
- (void)chooseSource: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Data Source"; a.informativeText = @"Quotes come from public endpoints that need no key: Yahoo Finance (unofficial, can be blocked), CoinGecko for crypto (BTC-USD), ECB rates via Frankfurter for currencies (EURUSD=X). Finnhub works with your own key.";
	NSPopUpButton *pop = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(0, 30, 300, 26)]; [pop addItemsWithTitles: @[@"Automatic (by symbol)", @"Yahoo Finance only", @"Finnhub (own key)"]]; NSString *m = [NSUserDefaults.standardUserDefaults stringForKey: @"DataSource"]; [pop selectItemAtIndex: [m isEqual: @"yahoo"] ? 1 : ([m isEqual: @"finnhub"] ? 2 : 0)];
	NSTextField *key = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 300, 24)]; key.placeholderString = @"Finnhub API key"; key.stringValue = [NSUserDefaults.standardUserDefaults stringForKey: @"FinnhubKey"] ?: @"";
	NSView *acc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 300, 60)]; [acc addSubview: pop]; [acc addSubview: key]; a.accessoryView = acc; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"];
	if ([a runModal] != NSAlertFirstButtonReturn) return; NSUserDefaults *u = NSUserDefaults.standardUserDefaults; [u setObject: @[@"auto", @"yahoo", @"finnhub"][pop.indexOfSelectedItem] forKey: @"DataSource"]; [u setObject: key.stringValue forKey: @"FinnhubKey"]; [self refreshQuotes];
}
- (void)showWelcome {
	/* positions are the original's, read with the accessibility API (window 1024 x 698): y here counts from the bottom */
	NSView *c = _win.contentView; NSView *w = [[NSView alloc] initWithFrame: c.bounds]; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.wantsLayer = YES; w.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; _welcome = w; _sideItem.collapsed = YES; _main.hidden = YES;
	NSColor *blue = [NSColor colorWithRed: 0.2 green: 0.62 blue: 1 alpha: 1];
	NSTextField *a = [NSTextField labelWithString: @"Welcome to"], *b = [NSTextField labelWithString: @"Stocks"]; a.font = b.font = [NSFont systemFontOfSize: 56 weight: NSFontWeightHeavy]; b.textColor = blue; a.alignment = b.alignment = NSTextAlignmentCenter; a.frame = NSMakeRect(337, 565, 350, 66); b.frame = NSMakeRect(337, 499, 350, 66); [w addSubview: a]; [w addSubview: b];
	NSArray *rows = @[@[@"chart.line.uptrend.xyaxis", @"Market Data", @"View stock quotes, interactive charts, and other financial metrics.", @466, @422], @[@"newspaper", @"Business News", @"Read the latest stories driving the market.", @385, @341], @[@"laptopcomputer.and.iphone", @"On All Your Devices", @"Use iCloud to view your symbols and watchlists across your devices.", @307, @263]];
	for (NSArray *r in rows) {
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: r[0] accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 44 weight: NSFontWeightLight]; iv.contentTintColor = blue; iv.frame = NSMakeRect(250, [r[3] doubleValue] - 20, 90, 70); [w addSubview: iv];
		NSTextField *t = [NSTextField labelWithString: r[1]]; t.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightSemibold]; t.frame = NSMakeRect(365, [r[3] doubleValue], 303, 22); [w addSubview: t];
		NSTextField *d = [NSTextField wrappingLabelWithString: r[2]]; d.font = [NSFont systemFontOfSize: 15]; d.frame = NSMakeRect(365, [r[4] doubleValue], 392, 44); [w addSubview: d]; }
	NSImageView *pi = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"person.2.fill" accessibilityDescription: @"Personal Data Use"]]; pi.contentTintColor = blue; pi.frame = NSMakeRect(292, 163, 34, 24); [w addSubview: pi];
	NSTextField *p = [NSTextField wrappingLabelWithString: @"Stocks uses the symbols you add to show quotes and news.  Your watchlists stay on this computer."]; p.font = [NSFont systemFontOfSize: 10.5]; p.textColor = NSColor.secondaryLabelColor; p.frame = NSMakeRect(292, 107, 440, 52); [w addSubview: p];
	NSButton *go = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(dismissWelcome:)]; go.bezelStyle = NSBezelStyleRounded; go.keyEquivalent = @"\r"; go.frame = NSMakeRect(332, 40, 360, 35); go.controlSize = NSControlSizeLarge; [w addSubview: go];
	[c addSubview: w];
}
- (void)dismissWelcome: (id)s { [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"]; [_welcome removeFromSuperview]; _welcome = nil; _sideItem.collapsed = NO; _main.hidden = NO; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("watchlist: %lu symbols\n", (unsigned long)Watch().count); return 0; }
		if (argc > 2 && !strcmp(argv[1], "--quote")) { __block BOOL done = NO; FetchQuote([NSString stringWithUTF8String: argv[2]], @"1D", ^(SQuote *q) { printf("%s %s price %f prev %f points %lu source %s error %s\n", q.symbol.UTF8String, q.name.UTF8String, q.price, q.prev, (unsigned long)q.series.count, q.source.UTF8String, q.error.UTF8String); done = YES; }); while (!done) [NSRunLoop.currentRunLoop runMode: NSDefaultRunLoopMode beforeDate: [NSDate dateWithTimeIntervalSinceNow: 0.2]]; return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; STApp *d = [STApp new]; a.delegate = d; [a run];
	}
	return 0;
}
