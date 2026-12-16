/* Weather (com.apple.weather) as a program on the Mac's AppKit: sidebar with the list of locations (with search field), the main
 * view with the conditions header, the hourly strip, the 10-day list and the small panels (air quality, UV index, wind,
 * precipitation, feels like, humidity, visibility, pressure), toolbar with the sidebar toggle and the units menu.
 * Written for pearOS (docs/development/DEFAULT-APPS.md).  The forecasts come from Apple's WeatherKit service, which needs
 * credentials we do not have: every value shows "--".  The list of locations is kept in the preferences. */
#import <Cocoa/Cocoa.h>

static NSMutableArray<NSString *> *Places(void) {
	NSArray *a = [NSUserDefaults.standardUserDefaults arrayForKey: @"LocationNames"]; return [(a ?: @[@"Cupertino"]) mutableCopy];
}

@interface WXPanel : NSView
- (instancetype)initWithTitle: (NSString *)t symbol: (NSString *)s;
@end
@implementation WXPanel
- (instancetype)initWithTitle: (NSString *)t symbol: (NSString *)s {
	if (!(self = [super initWithFrame: NSZeroRect])) return nil; self.wantsLayer = YES; self.layer.cornerRadius = 12; self.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent: 0.06].CGColor;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: s accessibilityDescription: nil]]; iv.contentTintColor = NSColor.secondaryLabelColor;
	NSTextField *l = [NSTextField labelWithString: t.uppercaseString]; l.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; l.textColor = NSColor.secondaryLabelColor;
	NSTextField *v = [NSTextField labelWithString: @"--"]; v.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightMedium];
	for (NSView *x in @[iv, l, v]) { x.translatesAutoresizingMaskIntoConstraints = NO; [self addSubview: x]; }
	[NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: self.leadingAnchor constant: 12], [iv.topAnchor constraintEqualToAnchor: self.topAnchor constant: 10], [iv.widthAnchor constraintEqualToConstant: 14], [iv.heightAnchor constraintEqualToConstant: 14],
		[l.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 4], [l.centerYAnchor constraintEqualToAnchor: iv.centerYAnchor], [v.leadingAnchor constraintEqualToAnchor: self.leadingAnchor constant: 12], [v.topAnchor constraintEqualToAnchor: iv.bottomAnchor constant: 12]]];
	return self;
}
@end

@interface WXApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSSearchFieldDelegate>
@end
@implementation WXApp {
	NSWindow *_win; NSTableView *_table; NSMutableArray<NSString *> *_places; NSTextField *_city, *_temp, *_cond, *_hl; NSSearchField *_search;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_places = Places(); [self buildMenu]; [self buildWindow]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	void (^add)(NSString *, NSArray *) = ^(NSString *t, NSArray *items) {
		NSMenuItem *mi = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; mi.submenu = m;
		for (NSArray *i in items) { if (!i.count) { [m addItem: NSMenuItem.separatorItem]; continue; }
			NSMenuItem *x = [m addItemWithTitle: i[0] action: NSSelectorFromString(i[1]) keyEquivalent: i[2]]; if (i.count > 3) x.keyEquivalentModifierMask = [i[3] unsignedIntegerValue]; if ([i[1] isEqual: @"remove:"]) x.target = self; }
	};
	add(@"Weather", @[@[@"About Weather", @"orderFrontStandardAboutPanel:", @""], @[], @[@"Hide Weather", @"hide:", @"h"], @[@"Hide Others", @"hideOtherApplications:", @"h", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)], @[@"Show All", @"unhideAllApplications:", @""], @[], @[@"Quit Weather", @"terminate:", @"q"]]);
	add(@"File", @[@[@"Close Window", @"performClose:", @"w"]]);
	add(@"Edit", @[@[@"Undo", @"undo:", @"z"], @[@"Redo", @"redo:", @"Z"], @[], @[@"Cut", @"cut:", @"x"], @[@"Copy", @"copy:", @"c"], @[@"Paste", @"paste:", @"v"], @[@"Delete", @"remove:", @""], @[@"Select All", @"selectAll:", @"a"]]);
	add(@"View", @[@[@"Toggle Sidebar", @"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @[@"Enter Full Screen", @"toggleFullScreen:", @"f", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)]]);
	add(@"Window", @[@[@"Minimize", @"performMiniaturize:", @"m"], @[@"Zoom", @"performZoom:", @""]]);
	add(@"Help", @[]);
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 940, 660) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Weather"; _win.minSize = NSMakeSize(640, 420); _win.releasedWhenClosed = NO; _win.restorable = NO; _win.titlebarAppearsTransparent = YES;
	NSSplitViewController *sc = [NSSplitViewController new];
	NSViewController *sv = [NSViewController new]; NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 260, 660)];
	_table = [[NSTableView alloc] initWithFrame: ss.bounds]; _table.headerView = nil; _table.rowHeight = 64; _table.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: c]; _table.dataSource = self; _table.delegate = self; ss.documentView = _table; ss.drawsBackground = NO; sv.view = ss;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sv]; si.minimumThickness = 220; si.maximumThickness = 340; [sc addSplitViewItem: si];
	NSViewController *dc = [NSViewController new]; NSScrollView *ms = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 680, 660)]; ms.hasVerticalScroller = YES; ms.drawsBackground = NO;
	NSView *dv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 680, 900)]; ms.documentView = dv; dc.view = ms; dv.translatesAutoresizingMaskIntoConstraints = NO;
	_city = [NSTextField labelWithString: @""]; _city.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightRegular]; _city.alignment = NSTextAlignmentCenter;
	_temp = [NSTextField labelWithString: @"--°"]; _temp.font = [NSFont systemFontOfSize: 80 weight: NSFontWeightThin]; _temp.alignment = NSTextAlignmentCenter;
	_cond = [NSTextField labelWithString: @"Weather data is not available"]; _cond.font = [NSFont systemFontOfSize: 16]; _cond.textColor = NSColor.secondaryLabelColor; _cond.alignment = NSTextAlignmentCenter;
	_hl = [NSTextField labelWithString: @"H:--°  L:--°"]; _hl.font = [NSFont systemFontOfSize: 14]; _hl.alignment = NSTextAlignmentCenter;
	WXPanel *hourly = [[WXPanel alloc] initWithTitle: @"Hourly Forecast" symbol: @"clock"], *tenday = [[WXPanel alloc] initWithTitle: @"10-Day Forecast" symbol: @"calendar"];
	NSArray *small = @[@[@"Air Quality", @"aqi.medium"], @[@"UV Index", @"sun.max"], @[@"Sunrise", @"sunrise.fill"], @[@"Wind", @"wind"], @[@"Precipitation", @"drop.fill"], @[@"Feels Like", @"thermometer.medium"], @[@"Humidity", @"humidity"], @[@"Visibility", @"eye.fill"], @[@"Pressure", @"gauge.medium"]];
	NSMutableArray *panels = [NSMutableArray array]; for (NSArray *p in small) [panels addObject: [[WXPanel alloc] initWithTitle: p[0] symbol: p[1]]];
	NSMutableArray *rows = [NSMutableArray array]; for (NSUInteger i = 0; i < panels.count; i += 3) [rows addObject: [panels subarrayWithRange: NSMakeRange(i, 3)]];
	NSGridView *g = [NSGridView gridViewWithViews: rows]; g.rowSpacing = 12; g.columnSpacing = 12; for (NSUInteger i = 0; i < 3; i++) [g columnAtIndex: i].width = 200; for (NSUInteger i = 0; i < 3; i++) [g rowAtIndex: i].height = 110;
	for (NSView *v in @[_city, _temp, _cond, _hl, hourly, tenday, g]) { v.translatesAutoresizingMaskIntoConstraints = NO; [dv addSubview: v]; }
	[NSLayoutConstraint activateConstraints: @[
		[dv.widthAnchor constraintEqualToAnchor: ms.contentView.widthAnchor],
		[_city.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_city.topAnchor constraintEqualToAnchor: dv.topAnchor constant: 56],
		[_temp.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_temp.topAnchor constraintEqualToAnchor: _city.bottomAnchor constant: 0],
		[_cond.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_cond.topAnchor constraintEqualToAnchor: _temp.bottomAnchor constant: 0],
		[_hl.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [_hl.topAnchor constraintEqualToAnchor: _cond.bottomAnchor constant: 4],
		[hourly.leadingAnchor constraintEqualToAnchor: dv.leadingAnchor constant: 24], [hourly.trailingAnchor constraintEqualToAnchor: dv.trailingAnchor constant: -24], [hourly.topAnchor constraintEqualToAnchor: _hl.bottomAnchor constant: 28], [hourly.heightAnchor constraintEqualToConstant: 120],
		[tenday.leadingAnchor constraintEqualToAnchor: hourly.leadingAnchor], [tenday.trailingAnchor constraintEqualToAnchor: hourly.trailingAnchor], [tenday.topAnchor constraintEqualToAnchor: hourly.bottomAnchor constant: 12], [tenday.heightAnchor constraintEqualToConstant: 300],
		[g.centerXAnchor constraintEqualToAnchor: dv.centerXAnchor], [g.topAnchor constraintEqualToAnchor: tenday.bottomAnchor constant: 12], [g.bottomAnchor constraintEqualToAnchor: dv.bottomAnchor constant: -24]]];
	NSSplitViewItem *di = [NSSplitViewItem splitViewItemWithViewController: dc]; di.minimumThickness = 400; [sc addSplitViewItem: di];
	_win.contentViewController = sc; [_win setContentSize: NSMakeSize(940, 660)]; [_win center];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.delegate = self; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	[_table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
}
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"search"]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; _search = s.searchField; _search.placeholderString = @"Search for a city or airport"; _search.delegate = self; return s; }
	return nil;
}
- (void)controlTextDidEndEditing: (NSNotification *)n {
	NSString *t = [_search.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!t.length || [_places containsObject: t]) return;
	[_places addObject: t]; [NSUserDefaults.standardUserDefaults setObject: _places forKey: @"LocationNames"]; _search.stringValue = @""; [_table reloadData];
}
- (void)remove: (id)s { NSInteger r = _table.selectedRow; if (r < 0) return; [_places removeObjectAtIndex: r]; [NSUserDefaults.standardUserDefaults setObject: _places forKey: @"LocationNames"]; [_table reloadData]; [self tableViewSelectionDidChange: nil]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _places.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 260, 64)]; NSString *p = _places[r];
	NSTextField *a = [NSTextField labelWithString: p], *b = [NSTextField labelWithString: r == 0 ? @"My Location" : @""], *tm = [NSTextField labelWithString: @"--°"];
	a.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; b.font = [NSFont systemFontOfSize: 11]; b.textColor = NSColor.secondaryLabelColor; tm.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightLight]; tm.alignment = NSTextAlignmentRight;
	a.frame = NSMakeRect(12, 34, 150, 20); b.frame = NSMakeRect(12, 14, 150, 15); tm.frame = NSMakeRect(160, 22, 90, 34); [v addSubview: a]; [v addSubview: b]; [v addSubview: tm]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { NSInteger r = _table.selectedRow; _city.stringValue = r >= 0 ? _places[r] : @""; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("locations: %lu\n", (unsigned long)Places().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; WXApp *d = [WXApp new]; a.delegate = d; [a run];
	}
	return 0;
}
