/* Clock (com.apple.clock) as a program on the Mac's AppKit: the World Clock, Alarms, Stopwatch and Timers pages in a dark window with the tab bar in the toolbar and the Add button.
 * World Clock draws our own map frame (meridians and the day/night curve; no continents), analog faces and the cities' times; Alarms are stored in the preferences, the Stopwatch counts with laps and
 * the Timers count down.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import <UserNotifications/UserNotifications.h>

#pragma mark Analog face

@interface FaceView : NSView @property (strong) NSTimeZone *zone; @end
@implementation FaceView
- (void)drawRect: (NSRect)r {
	NSRect b = NSInsetRect(self.bounds, 2, 2); [[NSColor blackColor] set]; [[NSBezierPath bezierPathWithOvalInRect: b] fill];
	NSPoint c = NSMakePoint(NSMidX(b), NSMidY(b)); CGFloat R = b.size.width / 2;
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: R * 0.17 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.whiteColor };
	for (int i = 1; i <= 12; i++) { NSString *s = @(i).stringValue; NSSize z = [s sizeWithAttributes: at]; double a = M_PI / 2 - i * M_PI / 6; [s drawAtPoint: NSMakePoint(c.x + cos(a) * R * 0.76 - z.width / 2, c.y + sin(a) * R * 0.76 - z.height / 2) withAttributes: at]; }
	NSCalendar *cal = [NSCalendar calendarWithIdentifier: NSCalendarIdentifierGregorian]; cal.timeZone = self.zone ?: NSTimeZone.localTimeZone; NSDateComponents *d = [cal components: NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate: NSDate.date];
	double hr = (d.hour % 12 + d.minute / 60.0) / 12, mn = (d.minute + d.second / 60.0) / 60, sc = d.second / 60.0;
	void (^hand)(double, double, CGFloat, NSColor *) = ^(double f, double len, CGFloat w, NSColor *col) { double a = M_PI / 2 - f * 2 * M_PI; NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = w; p.lineCapStyle = NSLineCapStyleRound; [p moveToPoint: c]; [p lineToPoint: NSMakePoint(c.x + cos(a) * R * len, c.y + sin(a) * R * len)]; [col set]; [p stroke]; };
	hand(hr, 0.5, 3.5, NSColor.whiteColor); hand(mn, 0.75, 3, NSColor.whiteColor); hand(sc, 0.8, 1.2, [NSColor colorWithRed: 1 green: 0.45 blue: 0.1 alpha: 1]);
	[[NSColor colorWithRed: 1 green: 0.45 blue: 0.1 alpha: 1] set]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x - 3, c.y - 3, 6, 6)] fill];
}
@end

#pragma mark Map

@interface MapView : NSView @end
@implementation MapView
- (void)drawRect: (NSRect)r {
	[[NSColor colorWithWhite: 0.03 alpha: 1] set]; NSRectFill(self.bounds);
	[[NSColor colorWithWhite: 0.2 alpha: 1] set]; for (int i = 1; i < 12; i++) NSRectFill(NSMakeRect(self.bounds.size.width * i / 12, 0, 1, self.bounds.size.height));
	NSCalendar *cal = [NSCalendar calendarWithIdentifier: NSCalendarIdentifierGregorian]; cal.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0]; NSDateComponents *d = [cal components: NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitDay fromDate: NSDate.date];
	double lon0 = -((d.hour + d.minute / 60.0) / 24 - 0.5) * 360;     // longitude under the sun
	NSBezierPath *p = [NSBezierPath bezierPath]; NSInteger doy = [cal ordinalityOfUnit: NSCalendarUnitDay inUnit: NSCalendarUnitYear forDate: NSDate.date]; double decl = -23.44 * cos(2 * M_PI * (doy + 10) / 365.0) * M_PI / 180;
	for (int x = 0; x <= self.bounds.size.width; x += 4) { double lon = (x / self.bounds.size.width - 0.5) * 360, h = (lon - lon0) * M_PI / 180; double lat = atan(-cos(h) / tan(decl)) * 180 / M_PI; NSPoint pt = NSMakePoint(x, (lat / 180 + 0.5) * self.bounds.size.height); x ? [p lineToPoint: pt] : [p moveToPoint: pt]; }
	[[NSColor colorWithWhite: 0.85 alpha: 1] set]; p.lineWidth = 1; [p stroke];
}
@end

#pragma mark Controller

@interface CKController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSWindow *window; @property (strong) NSSegmentedControl *tabs; @property (strong) NSView *pages; @property (strong) NSArray<NSView *> *views;
@property (strong) NSStackView *tiles; @property (strong) NSMutableArray<FaceView *> *faces; @property (strong) NSTimer *tick;
@property (strong) NSMutableArray<NSMutableDictionary *> *alarms; @property (strong) NSTableView *alarmTable; @property (strong) NSTextField *swLabel; @property (strong) NSButton *swStart, *swLap; @property (strong) NSMutableArray<NSString *> *laps; @property (strong) NSTableView *lapTable;
@property NSTimeInterval swElapsed; @property (strong) NSDate *swStarted; @property (strong) NSTextField *tmLabel; @property (strong) NSDatePicker *tmPicker; @property (strong) NSButton *tmStart; @property (strong) NSDate *tmEnd; @property NSTimeInterval tmLeft;
@end

@implementation CKController
- (NSString *)stopwatchText: (NSTimeInterval)t { int m = (int)(t / 60), s = (int)t % 60, cs = (int)((t - floor(t)) * 100); return [NSString stringWithFormat: @"%02d:%02d,%02d", m, s, cs]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1024, 666) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua]; w.titlebarAppearsTransparent = YES; w.releasedWhenClosed = NO; w.restorable = NO; w.minSize = NSMakeSize(620, 420);
	[w setFrame: NSMakeRect(128, NSScreen.screens.firstObject.frame.size.height - 31 - 698, 1024, 698) display: NO]; self.window = w;
	NSView *root = w.contentView; CGFloat H = root.frame.size.height; root.wantsLayer = YES; root.layer.backgroundColor = [NSColor colorWithWhite: 0.11 alpha: 1].CGColor;
	NSSegmentedControl *sg = [NSSegmentedControl segmentedControlWithLabels: @[ @"World Clock", @"Alarms", @"Stopwatch", @"Timers" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tabChanged:)]; sg.selectedSegment = 0; sg.frame = NSMakeRect(314, H - 71, 394, 28); sg.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [root addSubview: sg]; self.tabs = sg;
	NSButton *plus = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"Add"] target: self action: @selector(add:)]; plus.bezelStyle = NSBezelStyleCircular; plus.frame = NSMakeRect(1024 - 52, H - 71, 36, 28); plus.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [root addSubview: plus];
	NSView *pages = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1024, H - 83)]; pages.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [root addSubview: pages]; self.pages = pages;
	// World Clock
	NSView *wc = [[NSView alloc] initWithFrame: pages.bounds]; wc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; MapView *map = [[MapView alloc] initWithFrame: NSMakeRect(0, 223, 1024, pages.bounds.size.height - 223)]; map.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [wc addSubview: map];
	NSStackView *st = [[NSStackView alloc] initWithFrame: NSMakeRect(15, 0, 994, 223)]; st.orientation = NSUserInterfaceLayoutOrientationHorizontal; st.alignment = NSLayoutAttributeTop; st.spacing = 14; st.edgeInsets = NSEdgeInsetsMake(10, 0, 0, 0); [wc addSubview: st]; self.tiles = st; self.faces = [NSMutableArray array];
	[self reloadZones];
	// Alarms
	NSView *al = [[NSView alloc] initWithFrame: pages.bounds]; al.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.alarms = [NSMutableArray array]; for (NSDictionary *d in [NSUserDefaults.standardUserDefaults arrayForKey: @"alarms"] ?: @[]) [self.alarms addObject: [d mutableCopy]];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: al.bounds]; sc.hasVerticalScroller = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.dataSource = self; t.delegate = self; t.headerView = nil; t.rowHeight = 64; t.backgroundColor = NSColor.clearColor; t.identifier = @"alarms"; NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"a"]; [t addTableColumn: c]; sc.documentView = t; sc.drawsBackground = NO; [al addSubview: sc]; self.alarmTable = t;
	// Stopwatch
	NSView *sw = [[NSView alloc] initWithFrame: pages.bounds]; sw.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.swLabel = [NSTextField labelWithString: @"00:00,00"]; self.swLabel.font = [NSFont monospacedDigitSystemFontOfSize: 84 weight: NSFontWeightThin]; self.swLabel.alignment = NSTextAlignmentCenter; self.swLabel.frame = NSMakeRect(212, 400, 600, 110); self.swLabel.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: self.swLabel];
	self.swLap = [NSButton buttonWithTitle: @"Lap" target: self action: @selector(lap:)]; self.swLap.frame = NSMakeRect(412, 340, 90, 32); self.swLap.enabled = NO; self.swLap.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: self.swLap];
	self.swStart = [NSButton buttonWithTitle: @"Start" target: self action: @selector(startStop:)]; self.swStart.frame = NSMakeRect(522, 340, 90, 32); self.swStart.bezelColor = NSColor.systemGreenColor; self.swStart.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: self.swStart];
	self.laps = [NSMutableArray array]; NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(212, 20, 600, 300)]; ls.drawsBackground = NO; ls.hasVerticalScroller = YES; ls.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewHeightSizable; NSTableView *lt = [[NSTableView alloc] initWithFrame: ls.bounds]; lt.dataSource = self; lt.delegate = self; lt.headerView = nil; lt.identifier = @"laps"; lt.backgroundColor = NSColor.clearColor; [lt addTableColumn: [[NSTableColumn alloc] initWithIdentifier: @"l"]]; ls.documentView = lt; [sw addSubview: ls]; self.lapTable = lt;
	// Timers
	NSView *tm = [[NSView alloc] initWithFrame: pages.bounds]; tm.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.tmLabel = [NSTextField labelWithString: @"00:00:00"]; self.tmLabel.font = [NSFont monospacedDigitSystemFontOfSize: 84 weight: NSFontWeightThin]; self.tmLabel.alignment = NSTextAlignmentCenter; self.tmLabel.frame = NSMakeRect(212, 360, 600, 110); self.tmLabel.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: self.tmLabel];
	NSDatePicker *dp = [[NSDatePicker alloc] initWithFrame: NSMakeRect(412, 300, 200, 30)]; dp.datePickerStyle = NSDatePickerStyleTextField; dp.datePickerElements = NSDatePickerElementFlagHourMinuteSecond; dp.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0]; dp.dateValue = [NSDate dateWithTimeIntervalSince1970: 300]; dp.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: dp]; self.tmPicker = dp;
	self.tmStart = [NSButton buttonWithTitle: @"Start" target: self action: @selector(timerStart:)]; self.tmStart.frame = NSMakeRect(467, 250, 90, 32); self.tmStart.bezelColor = NSColor.systemGreenColor; self.tmStart.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: self.tmStart];
	self.views = @[ wc, al, sw, tm ]; [pages addSubview: wc];
	self.tick = [NSTimer scheduledTimerWithTimeInterval: 0.05 target: self selector: @selector(update) userInfo: nil repeats: YES]; [w makeKeyAndOrderFront: nil];
}
- (void)reloadZones {
	for (NSView *v in [self.tiles.arrangedSubviews copy]) [self.tiles removeArrangedSubview: v], [v removeFromSuperview]; [self.faces removeAllObjects];
	NSArray *zones = [NSUserDefaults.standardUserDefaults arrayForKey: @"worldClocks"] ?: @[ NSTimeZone.localTimeZone.name ];
	for (NSString *zn in zones) { NSTimeZone *z = [NSTimeZone timeZoneWithName: zn]; if (!z) continue; NSView *card = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 186, 218)]; card.wantsLayer = YES; card.layer.backgroundColor = [NSColor colorWithWhite: 0.16 alpha: 1].CGColor; card.layer.cornerRadius = 18;
		FaceView *f = [[FaceView alloc] initWithFrame: NSMakeRect(33, 82, 120, 120)]; f.zone = z; [card addSubview: f]; [self.faces addObject: f]; card.identifier = zn;
		NSDateFormatter *df = [NSDateFormatter new]; df.timeZone = z; df.dateFormat = @"HH:mm"; NSString *city = [[zn componentsSeparatedByString: @"/"].lastObject stringByReplacingOccurrencesOfString: @"_" withString: @" "];
		NSInteger off = (z.secondsFromGMT - NSTimeZone.localTimeZone.secondsFromGMT) / 3600; NSString *rel = off == 0 ? @"Today, +0 HRS" : [NSString stringWithFormat: @"%@, %+ld HRS", off > 0 ? @"Tomorrow" : @"Yesterday", (long)off];
		NSTextField *l1 = [NSTextField labelWithString: [NSString stringWithFormat: @"%@, %@", city, [df stringFromDate: NSDate.date]]]; l1.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightSemibold]; l1.alignment = NSTextAlignmentCenter; l1.frame = NSMakeRect(4, 54, 178, 16); l1.tag = 7; [card addSubview: l1];
		NSTextField *l2 = [NSTextField labelWithString: rel]; l2.font = [NSFont systemFontOfSize: 12]; l2.textColor = NSColor.secondaryLabelColor; l2.alignment = NSTextAlignmentCenter; l2.frame = NSMakeRect(4, 36, 178, 16); [card addSubview: l2];
		[card.widthAnchor constraintEqualToConstant: 186].active = YES; [card.heightAnchor constraintEqualToConstant: 218].active = YES; [self.tiles addArrangedSubview: card]; }
}
- (void)update {
	for (FaceView *f in self.faces) [f setNeedsDisplay: YES];
	if (self.swStarted) self.swLabel.stringValue = [self stopwatchText: self.swElapsed + [NSDate.date timeIntervalSinceDate: self.swStarted]];
	if (self.tmEnd) { NSTimeInterval left = [self.tmEnd timeIntervalSinceNow]; if (left <= 0) { self.tmEnd = nil; self.tmLeft = 0; self.tmStart.title = @"Start"; self.tmLabel.stringValue = @"00:00:00"; NSBeep(); } else self.tmLabel.stringValue = [NSString stringWithFormat: @"%02d:%02d:%02d", (int)ceil(left) / 3600, ((int)ceil(left) / 60) % 60, (int)ceil(left) % 60]; }
}
- (void)tabChanged: (NSSegmentedControl *)s { for (NSView *v in self.pages.subviews) [v removeFromSuperview]; NSView *v = self.views[s.selectedSegment]; v.frame = self.pages.bounds; [self.pages addSubview: v]; }
- (void)add: (id)s {
	if (self.tabs.selectedSegment == 1) { [self.alarms addObject: [@{ @"hour": @7, @"minute": @0, @"label": @"Alarm", @"on": @YES } mutableCopy]]; [self saveAlarms]; [self.alarmTable reloadData]; }
	else if (self.tabs.selectedSegment == 0) { NSAlert *a = [NSAlert new]; a.messageText = @"Add a city"; a.informativeText = @"Time zone identifier, for example Europe/London:"; NSTextField *f = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 240, 24)]; a.accessoryView = f; [a addButtonWithTitle: @"Add"]; [a addButtonWithTitle: @"Cancel"];
		if ([a runModal] == NSAlertFirstButtonReturn && [NSTimeZone timeZoneWithName: f.stringValue]) { NSMutableArray *z = [([NSUserDefaults.standardUserDefaults arrayForKey: @"worldClocks"] ?: @[ NSTimeZone.localTimeZone.name ]) mutableCopy]; [z addObject: f.stringValue]; [NSUserDefaults.standardUserDefaults setObject: z forKey: @"worldClocks"]; [self reloadZones]; } }
}
- (void)saveAlarms { [NSUserDefaults.standardUserDefaults setObject: self.alarms forKey: @"alarms"]; }
- (void)startStop: (id)s { if (self.swStarted) { self.swElapsed += [NSDate.date timeIntervalSinceDate: self.swStarted]; self.swStarted = nil; self.swStart.title = @"Start"; self.swLap.title = @"Reset"; } else { self.swStarted = NSDate.date; self.swStart.title = @"Stop"; self.swLap.title = @"Lap"; self.swLap.enabled = YES; } }
- (void)lap: (id)s { if (self.swStarted) { [self.laps insertObject: self.swLabel.stringValue atIndex: 0]; [self.lapTable reloadData]; } else { self.swElapsed = 0; [self.laps removeAllObjects]; [self.lapTable reloadData]; self.swLabel.stringValue = @"00:00,00"; self.swLap.title = @"Lap"; self.swLap.enabled = NO; } }
- (void)timerStart: (id)s { if (self.tmEnd) { self.tmEnd = nil; self.tmStart.title = @"Start"; return; } NSTimeInterval t = [self.tmPicker.dateValue timeIntervalSince1970]; if (t <= 0) return; self.tmEnd = [NSDate dateWithTimeIntervalSinceNow: t]; self.tmStart.title = @"Cancel"; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return [t.identifier isEqual: @"alarms"] ? self.alarms.count : self.laps.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 600, 64)];
	if ([t.identifier isEqual: @"alarms"]) { NSDictionary *a = self.alarms[r]; NSTextField *x = [NSTextField labelWithString: [NSString stringWithFormat: @"%02d:%02d", [a[@"hour"] intValue], [a[@"minute"] intValue]]]; x.font = [NSFont systemFontOfSize: 40 weight: NSFontWeightLight]; x.frame = NSMakeRect(24, 8, 160, 48); [v addSubview: x]; NSTextField *l = [NSTextField labelWithString: a[@"label"]]; l.textColor = NSColor.secondaryLabelColor; l.frame = NSMakeRect(190, 22, 300, 20); [v addSubview: l]; NSSwitch *sw = [NSSwitch new]; sw.state = [a[@"on"] boolValue] ? NSControlStateValueOn : NSControlStateValueOff; sw.frame = NSMakeRect(520, 18, 40, 24); sw.tag = r; sw.target = self; sw.action = @selector(alarmToggled:); [v addSubview: sw]; }
	else { NSTextField *x = [NSTextField labelWithString: [NSString stringWithFormat: @"Lap %lu   %@", (unsigned long)(self.laps.count - r), self.laps[r]]]; x.font = [NSFont monospacedDigitSystemFontOfSize: 14 weight: NSFontWeightRegular]; x.frame = NSMakeRect(10, 6, 500, 20); [v addSubview: x]; }
	return v;
}
- (void)alarmToggled: (NSSwitch *)s { self.alarms[s.tag][@"on"] = @(s.state == NSControlStateValueOn); [self saveAlarms]; }
- (void)applicationWillTerminate: (NSNotification *)n { [self saveAlarms]; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; CKController *c = [CKController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Clock");
		Add(a, @"About Clock", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Clock", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Clock", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); [Add(f, @"New", @selector(add:), @"n", 0) setTarget: c]; Add(f, @"Close", @selector(performClose:), @"w", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *v = Top(bar, @"View"); Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Clock Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
