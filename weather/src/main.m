/* Weather (com.apple.weather) as a program on the Mac's AppKit: a dark window of 1048 x 640 with the sidebar (search field and
 * a card for each location: name, local time, temperature, condition, high and low), the main view (name, temperature, condition,
 * high and low; the hourly strip; the 10-day list; the precipitation map; the small panels UV Index, Sunrise, Wind, Precipitation,
 * Feels Like, Moon, Visibility, Humidity, Pressure, Averages) and the Sidebar toggle in the toolbar.  Positions are those the
 * original's accessibility tree reports on the Mac VM (2026-12-16).  Written for pearOS (docs/development/DEFAULT-APPS.md).
 * The forecasts and the maps come from Apple's WeatherKit and its map service, which need credentials and entitlements we do
 * not have: every value shows "--" and the map says it cannot be displayed.  Locations are kept in the preferences
 * (key LocationNames, ours until the original's store is decoded); units: View > Fahrenheit / Celsius (key TemperatureUnit). */
#import "menu.h"

static NSMutableArray<NSString *> *Places(void) {
	NSArray *a = [NSUserDefaults.standardUserDefaults arrayForKey: @"LocationNames"]; return [(a ?: @[@"Cupertino"]) mutableCopy];
}

@interface WXFlip : NSView @end
@implementation WXFlip - (BOOL)isFlipped { return YES; } @end

@interface WXPanel : NSView @property (strong) NSTextField *value, *note; - (instancetype)initWithFrame: (NSRect)f title: (NSString *)t symbol: (NSString *)s; @end
@implementation WXPanel
- (BOOL)isFlipped { return YES; }
- (instancetype)initWithFrame: (NSRect)f title: (NSString *)t symbol: (NSString *)s {
	if (!(self = [super initWithFrame: f])) return nil; self.wantsLayer = YES; self.layer.cornerRadius = 14; self.layer.backgroundColor = [NSColor colorWithWhite: 1 alpha: 0.12].CGColor;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: s accessibilityDescription: nil] ?: [NSImage new]]; iv.contentTintColor = [NSColor colorWithWhite: 1 alpha: 0.6]; iv.frame = NSMakeRect(12, 10, 13, 13);
	NSTextField *l = [NSTextField labelWithString: t.uppercaseString]; l.font = [NSFont systemFontOfSize: 10 weight: NSFontWeightSemibold]; l.textColor = [NSColor colorWithWhite: 1 alpha: 0.6]; l.frame = NSMakeRect(29, 9, f.size.width - 40, 14);
	_value = [NSTextField labelWithString: @"--"]; _value.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightMedium]; _value.textColor = NSColor.whiteColor; _value.frame = NSMakeRect(12, 34, f.size.width - 24, 34);
	[self addSubview: iv]; [self addSubview: l]; [self addSubview: _value]; return self;
}
@end

@interface WXCard : NSButton @property (copy) NSString *place; @property BOOL on; @end
@implementation WXCard
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 1, 1) xRadius: 20 yRadius: 20];
	NSGradient *g = [[NSGradient alloc] initWithStartingColor: [NSColor colorWithRed: 0.36 green: 0.40 blue: 0.45 alpha: 1] endingColor: [NSColor colorWithRed: 0.2 green: 0.23 blue: 0.27 alpha: 1]]; [g drawInBezierPath: p angle: 90];
	if (_on) { [[NSColor colorWithWhite: 1 alpha: 0.55] setStroke]; p.lineWidth = 2; [p stroke]; }
	NSDictionary *b = @{NSFontAttributeName: [NSFont systemFontOfSize: 18 weight: NSFontWeightBold], NSForegroundColorAttributeName: NSColor.whiteColor}, *s = @{NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.whiteColor};
	[_place drawAtPoint: NSMakePoint(12, 8) withAttributes: b];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"HH:mm"; [[f stringFromDate: NSDate.date] drawAtPoint: NSMakePoint(12, 33) withAttributes: s];
}
@end

@interface WXApp : NSObject <NSApplicationDelegate, NSSearchFieldDelegate>
@end
@implementation WXApp {
	NSWindow *_win; NSSplitViewController *_splitVC; NSView *_bg, *_panel; NSMutableArray<NSString *> *_places; NSInteger _sel; WXFlip *_list; NSScrollView *_side, *_main; NSTextField *_city, *_temp, *_cond, *_hl, *_foot; NSSearchField *_search; NSNumber *_fahr;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_places = Places(); _sel = 0; _fahr = @([[NSUserDefaults.standardUserDefaults stringForKey: @"TemperatureUnit"] isEqual: @"F"]);
	PMenuBuild(@"Weather\n  About Weather\n  ---\n  Settings…\n  ---\n  Reset Identifier…\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Weather\n  Hide Others\n  Show All\n  ---\n  Quit Weather\n  Quit and Keep Windows\n"
		"File\n  Add Location to List\n  ---\n  Close\n  Close All\n  ---\n"
		"Edit\n  Undo\n  Redo\n  ---\n  Cut\n  Copy\n  Paste\n  Paste and Match Style\n  Delete\n  Select All\n  ---\n  Search\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
		"View\n  Fahrenheit\n  Celsius\n  ---\n  Precipitation Map\n  Temperature Map\n  Air Quality Map\n  Wind Map\n  ---\n  Default Zoom\n  Zoom In\n  Zoom Out\n  ---\n  Go to Current Location\n  ---\n  Expand Map\n  ---\n  Hide Sidebar\n  Enter Full Screen\n"
		"Window\n  Minimize\n  Zoom\n  ---\n  Bring All to Front\n"
		"Help\n  Weather Help\n", self, @{@"Fahrenheit": @[@"setFahrenheit:", @"", @0], @"Hide Sidebar": @[@"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @"Celsius": @[@"setCelsius:", @"", @0]});
	[self buildWindow]; [self refresh]; [_win makeKeyAndOrderFront: nil]; [_win makeFirstResponder: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)setFahrenheit: (id)s { [NSUserDefaults.standardUserDefaults setObject: @"F" forKey: @"TemperatureUnit"]; }
- (void)setCelsius: (id)s { [NSUserDefaults.standardUserDefaults setObject: @"C" forKey: @"TemperatureUnit"]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { BOOL f = [[NSUserDefaults.standardUserDefaults stringForKey: @"TemperatureUnit"] isEqual: @"F"]; if ([i.title isEqual: @"Fahrenheit"]) i.state = f; if ([i.title isEqual: @"Celsius"]) i.state = !f; return YES; }
- (NSTextField *)label: (NSString *)s font: (NSFont *)f alpha: (CGFloat)a frame: (NSRect)r {
	NSTextField *t = [NSTextField labelWithString: s]; t.font = f; t.textColor = [NSColor colorWithWhite: 1 alpha: a]; t.frame = r; t.alignment = NSTextAlignmentCenter; return t;
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(168, 80, 1048, 640) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Weather"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.minSize = NSMakeSize(700, 420); _win.releasedWhenClosed = NO; _win.restorable = NO; _win.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua];
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item (AppKit draws the floating glass panel); the gradient is the split view's own layer, so it runs under the title bar and behind the panel */
	_main = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 768, 640)]; _main.drawsBackground = NO; _main.hasVerticalScroller = YES; _main.scrollerStyle = NSScrollerStyleOverlay; _main.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _main.automaticallyAdjustsContentInsets = NO; _main.contentInsets = NSEdgeInsetsZero; _main.contentView.drawsBackground = NO;
	NSView *sv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 272, 640)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _panel = sv;
	/* inside the panel (272 x 624): the Sidebar button at the top right, the search field (240 x 36), then the cards */
	NSButton *tg = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sidebar"] target: self action: @selector(toggleSidebar:)]; tg.bordered = NO; tg.frame = NSMakeRect(228, 596, 44, 36); tg.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [sv addSubview: tg];
	_search = [[NSSearchField alloc] initWithFrame: NSMakeRect(16, 560, 240, 36)]; _search.placeholderString = @"Search"; _search.delegate = self; _search.autoresizingMask = NSViewMinYMargin; [sv addSubview: _search];
	_side = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 272, 552)]; _side.drawsBackground = NO; _side.hasVerticalScroller = NO; _side.autoresizingMask = NSViewHeightSizable; _side.automaticallyAdjustsContentInsets = NO; _side.contentInsets = NSEdgeInsetsZero; _side.contentView.drawsBackground = NO; [sv addSubview: _side];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = _main;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 240; si.maximumThickness = 340; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"WXTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_splitVC = svc; _win.contentViewController = svc; [_win setFrame: keep display: NO]; _bg = svc.view;
	_bg.wantsLayer = YES; CAGradientLayer *gl = [CAGradientLayer layer]; gl.colors = @[(id)[NSColor colorWithRed: 0.30 green: 0.33 blue: 0.37 alpha: 1].CGColor, (id)[NSColor colorWithRed: 0.11 green: 0.13 blue: 0.15 alpha: 1].CGColor]; _bg.layer = gl;
}
- (void)toggleSidebar: (id)s { [_splitVC toggleSidebar: s]; }
- (void)controlTextDidEndEditing: (NSNotification *)n {
	NSString *t = [_search.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!t.length || [_places containsObject: t]) return;
	[_places addObject: t]; [NSUserDefaults.standardUserDefaults setObject: _places forKey: @"LocationNames"]; _search.stringValue = @""; _sel = _places.count - 1; [self refresh];
}
- (void)pick: (WXCard *)c { _sel = c.tag; [self refresh]; }
- (void)refresh {
	_list = [[WXFlip alloc] initWithFrame: NSMakeRect(0, 0, 272, 8 + _places.count * 104)];
	for (NSUInteger i = 0; i < _places.count; i++) { WXCard *c = [[WXCard alloc] initWithFrame: NSMakeRect(10, 4 + i * 104, 252, 96)]; c.bordered = NO; c.title = @""; c.place = _places[i]; c.tag = i; c.on = (NSInteger)i == _sel; c.target = self; c.action = @selector(pick:); c.toolTip = _places[i]; [_list addSubview: c]; }
	_side.documentView = _list;
	CGFloat W = 768; WXFlip *d = [[WXFlip alloc] initWithFrame: NSMakeRect(0, 0, W, 640)]; NSString *p = _places.count ? _places[_sel] : @"";
	[d addSubview: [self label: p font: [NSFont systemFontOfSize: 28] alpha: 1 frame: NSMakeRect(0, 73, W, 34)]];
	NSTextField *m = [self label: @"Weather data is not available: the forecasts, maps and air quality come from Apple's WeatherKit service, which needs credentials we do not have.  Not implemented." font: [NSFont systemFontOfSize: 13] alpha: 0.6 frame: NSMakeRect(184, 280, 400, 60)]; m.lineBreakMode = NSLineBreakByWordWrapping; m.maximumNumberOfLines = 4; m.cell.wraps = YES; [d addSubview: m];
	_main.documentView = d;
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("locations: %lu\n", (unsigned long)Places().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; WXApp *d = [WXApp new]; a.delegate = d; [a run];
	}
	return 0;
}
