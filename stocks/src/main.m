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

@interface STFlip : NSView @end
@implementation STFlip - (BOOL)isFlipped { return YES; } @end

@interface STChart : NSView @property (copy) NSString *range; @end
@implementation STChart
- (void)drawRect: (NSRect)r {
	[NSColor.separatorColor setStroke]; NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = 0.5; CGFloat dash[] = {2, 3}; [p setLineDash: dash count: 2 phase: 0];
	for (int i = 0; i < 5; i++) { CGFloat y = NSHeight(self.bounds) * (i + 0.5) / 5; [p moveToPoint: NSMakePoint(0, y)]; [p lineToPoint: NSMakePoint(NSWidth(self.bounds), y)]; } [p stroke];
	NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.secondaryLabelColor};
	NSString *t = @"No data available"; NSSize z = [t sizeWithAttributes: a]; [t drawAtPoint: NSMakePoint((NSWidth(self.bounds) - z.width) / 2, (NSHeight(self.bounds) - z.height) / 2) withAttributes: a];
}
@end

@interface STApp : NSObject <NSApplicationDelegate, NSSearchFieldDelegate>
@end
@implementation STApp {
	NSWindow *_win; NSView *_bg, *_panel; NSScrollView *_side, *_main; NSTableView *_table; NSTextField *_sym, *_name, *_price; NSSegmentedControl *_range; STChart *_chart; NSMutableArray<NSString *> *_list; NSMutableArray<NSTextField *> *_vals; NSSplitView *_split; NSSearchField *_search; NSView *_welcome;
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
"Help\n  Stocks Help\n  ---\n  About Stocks & Privacy\n", self, @{@"Hide Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)]});
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Stocks"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.minSize = NSMakeSize(640, 400); _win.releasedWhenClosed = NO; _win.restorable = NO;
	/* plain views (a floating sidebar panel of 330 x 682 at 8 points from the edges, the news column on the right), as the original's accessibility tree and picture show */
	NSView *bg = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1024, 698)]; _win.contentView = bg; _bg = bg;
	_main = [[NSScrollView alloc] initWithFrame: NSMakeRect(346, 0, 678, 698)]; _main.drawsBackground = NO; _main.hasVerticalScroller = YES; _main.scrollerStyle = NSScrollerStyleOverlay; _main.automaticallyAdjustsContentInsets = NO; _main.contentInsets = NSEdgeInsetsZero; _main.contentView.drawsBackground = NO; _main.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [bg addSubview: _main];
	NSVisualEffectView *sv = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(8, 8, 330, 682)]; sv.material = NSVisualEffectMaterialSidebar; sv.blendingMode = NSVisualEffectBlendingModeWithinWindow; sv.state = NSVisualEffectStateActive; sv.wantsLayer = YES; sv.layer.cornerRadius = 22; sv.layer.masksToBounds = YES; sv.autoresizingMask = NSViewHeightSizable | NSViewMaxXMargin; [bg addSubview: sv]; _panel = sv;
	_search = [[NSSearchField alloc] initWithFrame: NSMakeRect(10, 592, 310, 36)]; _search.placeholderString = @"Stocks"; _search.delegate = self; _search.autoresizingMask = NSViewMinYMargin; [sv addSubview: _search];
	NSPopUpButton *more = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(276, 642, 48, 28) pullsDown: YES]; more.bordered = NO; more.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; [more addItemWithTitle: @""]; more.itemArray.firstObject.image = [NSImage imageWithSystemSymbolName: @"ellipsis" accessibilityDescription: @"More"]; for (NSString *t in @[@"New Watchlist", @"Manage Watchlists", @"Sort Watchlist By", @"Watchlist Shows"]) [more addItemWithTitle: t]; [sv addSubview: more];
	_side = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 40, 330, 546)]; _side.drawsBackground = NO; _side.hasVerticalScroller = YES; _side.automaticallyAdjustsContentInsets = NO; _side.contentInsets = NSEdgeInsetsZero; _side.contentView.drawsBackground = NO; _side.autoresizingMask = NSViewHeightSizable; [sv addSubview: _side];
	[self refresh]; if (![NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]) [self showWelcome]; [_win setFrame: NSMakeRect(128, 800 - 31 - 698, 1024, 698) display: NO]; [_win makeFirstResponder: nil];
}
- (NSTextField *)label: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r { NSTextField *x = [NSTextField labelWithString: t]; x.font = f; if (c) x.textColor = c; x.frame = r; return x; }
- (void)refresh {
	NSView *l = [[STFlip alloc] initWithFrame: NSMakeRect(0, 0, 330, 70 + _list.count * 61)];
	NSView *news = [[STFlip alloc] initWithFrame: NSMakeRect(8, 6, 314, 58)]; news.wantsLayer = YES; news.layer.cornerRadius = 14; news.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.25].CGColor; news.layer.borderWidth = 3; news.layer.borderColor = NSColor.controlAccentColor.CGColor; [l addSubview: news];
	[news addSubview: [self label: @"Business News" font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(14, 11, 250, 20)]]; [news addSubview: [self label: @"From the news sources of your choice" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(14, 33, 280, 15)]];
	for (NSUInteger i = 0; i < _list.count; i++) {
		NSString *s = _list[i]; CGFloat y = 70 + i * 61; NSView *r = [[STFlip alloc] initWithFrame: NSMakeRect(0, y, 330, 61)];
		[r addSubview: [self label: Shown(s) font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(24, 10, 140, 20)]];
		NSTextField *nm = [self label: NameOf(s) font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(24, 32, 140, 15)]; nm.lineBreakMode = NSLineBreakByTruncatingTail; [r addSubview: nm];
		NSTextField *p = [self label: @"-" font: [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold] color: nil frame: NSMakeRect(190, 9, 104, 20)]; p.alignment = NSTextAlignmentRight; [r addSubview: p];
		NSView *pill = [[STFlip alloc] initWithFrame: NSMakeRect(233, 32, 61, 20)]; pill.wantsLayer = YES; pill.layer.cornerRadius = 5; pill.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.5].CGColor; NSTextField *pc = [self label: @"-" font: [NSFont systemFontOfSize: 12 weight: NSFontWeightBold] color: NSColor.whiteColor frame: NSMakeRect(0, 2, 61, 16)]; pc.alignment = NSTextAlignmentCenter; [pill addSubview: pc]; [r addSubview: pill];
		NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(24, 60, 282, 1)]; line.boxType = NSBoxSeparator; [r addSubview: line]; [l addSubview: r];
	}
	_side.documentView = l;
	CGFloat W = 678; NSView *d = [[STFlip alloc] initWithFrame: NSMakeRect(0, 0, W, 90 + MAX(1, _list.count) * 434)];
	NSTextField *h = [self label: @"Stocks" font: [NSFont systemFontOfSize: 28 weight: NSFontWeightHeavy] color: nil frame: NSMakeRect(32, 60, 120, 36)]; [d addSubview: h];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"MMMM d"; [d addSubview: [self label: [f stringFromDate: NSDate.date] font: [NSFont systemFontOfSize: 28 weight: NSFontWeightHeavy] color: NSColor.tertiaryLabelColor frame: NSMakeRect(130, 60, 300, 36)]];
	for (NSUInteger i = 0; i < _list.count; i++) { CGFloat y = 132 + i * 434; NSString *s = _list[i];
		[d addSubview: [self label: Shown(s) font: [NSFont systemFontOfSize: 20 weight: NSFontWeightBold] color: nil frame: NSMakeRect(32, y, 140, 26)]];
		NSTextField *nm = [self label: NameOf(s) font: [NSFont systemFontOfSize: 20] color: NSColor.secondaryLabelColor frame: NSMakeRect(32 + [Shown(s) sizeWithAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 20 weight: NSFontWeightBold]}].width + 10, y, 400, 26)]; [d addSubview: nm];
		[d addSubview: [self label: @"-" font: [NSFont systemFontOfSize: 12 weight: NSFontWeightSemibold] color: nil frame: NSMakeRect(32, y + 28, 100, 16)]]; [d addSubview: [self label: @"No quotes available" font: [NSFont systemFontOfSize: 11] color: NSColor.secondaryLabelColor frame: NSMakeRect(32, y + 44, 200, 14)]];
		NSTextField *nn = [self label: @"No news available" font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(32, y + 120, 300, 18)]; [d addSubview: nn];
		NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(32, y + 366, W - 64, 1)]; line.boxType = NSBoxSeparator; [d addSubview: line];
		[d addSubview: [self label: [NSString stringWithFormat: @"MORE  %@", Shown(s)] font: [NSFont systemFontOfSize: 11 weight: NSFontWeightBold] color: NSColor.secondaryLabelColor frame: NSMakeRect(W - 32 - 160, y + 378, 160, 14)]]; }
	_main.documentView = d;
}
- (void)toggleSidebar: (id)s { BOOL hide = !_panel.hidden; _panel.hidden = hide; NSRect b = _bg.bounds; _main.frame = NSMakeRect(hide ? 0 : 346, 0, NSWidth(b) - (hide ? 0 : 346), NSHeight(b)); }
- (void)controlTextDidEndEditing: (NSNotification *)n {
	NSString *t = [_search.stringValue.uppercaseString stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!t.length || [_list containsObject: t]) return;
	[_list addObject: t]; [NSUserDefaults.standardUserDefaults setObject: _list forKey: @"WatchlistSymbols"]; _search.stringValue = @""; [self refresh];
}
- (void)showWelcome {
	/* positions are the original's, read with the accessibility API (window 1024 x 698): y here counts from the bottom */
	NSView *c = _win.contentView; NSView *w = [[NSView alloc] initWithFrame: c.bounds]; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.wantsLayer = YES; w.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; _welcome = w; _panel.hidden = YES; _main.hidden = YES;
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
- (void)dismissWelcome: (id)s { [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"]; [_welcome removeFromSuperview]; _welcome = nil; _panel.hidden = NO; _main.hidden = NO; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("watchlist: %lu symbols\n", (unsigned long)Watch().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; STApp *d = [STApp new]; a.delegate = d; [a run];
	}
	return 0;
}
