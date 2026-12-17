/* Clock (com.apple.clock) as a program on the Mac's AppKit: the World Clock, Alarms, Stopwatch and Timers pages in a dark window with the tab bar in the toolbar and the Add button.
 * World Clock draws our own map frame (meridians and the day/night curve; no continents), analog faces and the cities' times; Alarms are stored in the preferences, the Stopwatch counts with laps and
 * the Timers count down.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import <UserNotifications/UserNotifications.h>

static NSButton *Capsule(NSString *t, NSColor *fill, NSRect f, id target, SEL a) {
	NSButton *b = [NSButton buttonWithTitle: t target: target action: a]; b.bordered = NO; b.wantsLayer = YES; b.layer.cornerRadius = f.size.height / 2; b.layer.backgroundColor = fill.CGColor; b.frame = f;
	b.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{ NSForegroundColorAttributeName: NSColor.whiteColor, NSFontAttributeName: [NSFont systemFontOfSize: 13] }]; return b;
}
static void SetCapsule(NSButton *b, NSString *t, NSColor *fill, BOOL on) { b.layer.backgroundColor = fill.CGColor; b.enabled = on; b.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{ NSForegroundColorAttributeName: on ? NSColor.whiteColor : [NSColor colorWithWhite: 0.45 alpha: 1], NSFontAttributeName: [NSFont systemFontOfSize: 13] }]; }
#define GREEN [NSColor colorWithRed: 0.19 green: 0.8 blue: 0.35 alpha: 1]
#define GREY [NSColor colorWithWhite: 0.2 alpha: 1]
#define RED [NSColor colorWithRed: 1 green: 0.27 blue: 0.23 alpha: 1]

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
@property (strong) NSArray *emptyViews; @property NSInteger lastAlarmMinute; @property (strong) NSMutableArray<NSMutableDictionary *> *alarms; @property (strong) NSTableView *alarmTable; @property (strong) NSTextField *swLabel; @property (strong) NSButton *swStart, *swLap; @property (strong) NSMutableArray *laps, *lapTotals; @property (strong) NSTableView *lapTable;
@property NSTimeInterval swElapsed; @property (strong) NSDate *swStarted; @property (strong) NSTextField *tmLabel; @property (strong) NSMutableArray *tmSet; @property (strong) NSButton *tmStart, *tmCancel; @property (strong) NSDate *tmEnd; @property NSTimeInterval tmLeft;
@end

@implementation CKController
- (NSString *)stopwatchText: (NSTimeInterval)t { int m = (int)(t / 60), s = (int)t % 60, cs = (int)((t - floor(t)) * 100); return [NSString stringWithFormat: @"%02d:%02d.%02d", m, s, cs]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.lastAlarmMinute = -1;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1024, 666) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua]; w.titlebarAppearsTransparent = YES; w.releasedWhenClosed = NO; w.restorable = NO; w.minSize = NSMakeSize(620, 420);
	[w setFrame: NSMakeRect(128, NSScreen.screens.firstObject.frame.size.height - 31 - 698, 1024, 698) display: NO]; self.window = w;
	NSView *root = w.contentView; root.wantsLayer = YES; root.layer.backgroundColor = [NSColor colorWithWhite: 0.11 alpha: 1].CGColor;
	NSSegmentedControl *sg = [NSSegmentedControl segmentedControlWithLabels: @[ @"World Clock", @"Alarms", @"Stopwatch", @"Timers" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tabChanged:)]; sg.selectedSegment = 0; sg.selectedSegmentBezelColor = [NSColor colorWithWhite: 0.32 alpha: 1]; sg.translatesAutoresizingMaskIntoConstraints = NO; [root addSubview: sg]; self.tabs = sg;
	NSButton *plus = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"Add"] target: self action: @selector(add:)]; plus.bezelStyle = NSBezelStyleCircular; plus.translatesAutoresizingMaskIntoConstraints = NO; [root addSubview: plus];
	NSView *pages = [NSView new]; pages.translatesAutoresizingMaskIntoConstraints = NO; [root addSubview: pages]; self.pages = pages;
	[NSLayoutConstraint activateConstraints: @[ [sg.topAnchor constraintEqualToAnchor: root.topAnchor constant: 12], [sg.centerXAnchor constraintEqualToAnchor: root.centerXAnchor], [plus.topAnchor constraintEqualToAnchor: root.topAnchor constant: 12], [plus.trailingAnchor constraintEqualToAnchor: root.trailingAnchor constant: -16], [pages.topAnchor constraintEqualToAnchor: root.topAnchor constant: 52], [pages.leadingAnchor constraintEqualToAnchor: root.leadingAnchor], [pages.trailingAnchor constraintEqualToAnchor: root.trailingAnchor], [pages.bottomAnchor constraintEqualToAnchor: root.bottomAnchor] ]];
	[root layoutSubtreeIfNeeded]; CGFloat PH = pages.bounds.size.height;
	// World Clock
	NSView *wc = [[NSView alloc] initWithFrame: pages.bounds]; wc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; MapView *map = [[MapView alloc] initWithFrame: NSMakeRect(0, 223, 1024, pages.bounds.size.height - 223)]; map.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [wc addSubview: map];
	NSStackView *st = [[NSStackView alloc] initWithFrame: NSMakeRect(15, 0, 994, 223)]; st.orientation = NSUserInterfaceLayoutOrientationHorizontal; st.alignment = NSLayoutAttributeTop; st.spacing = 14; st.edgeInsets = NSEdgeInsetsMake(10, 0, 0, 0); [wc addSubview: st]; self.tiles = st; self.faces = [NSMutableArray array];
	[self reloadZones];
	// Alarms
	NSView *al = [[NSView alloc] initWithFrame: pages.bounds]; al.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.alarms = [NSMutableArray array]; for (NSDictionary *d in [NSUserDefaults.standardUserDefaults arrayForKey: @"alarms"] ?: @[]) [self.alarms addObject: [d mutableCopy]];
	NSImageView *ei = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"alarm.fill" accessibilityDescription: @"No Alarms"]]; ei.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 48 weight: NSFontWeightRegular]; ei.contentTintColor = [NSColor colorWithWhite: 0.55 alpha: 1]; ei.frame = NSMakeRect(487, pages.bounds.size.height / 2 + 20, 50, 56); ei.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; ei.identifier = @"empty-icon"; [al addSubview: ei];
	NSTextField *et = [NSTextField labelWithString: @"No Alarms"]; et.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium]; et.textColor = [NSColor colorWithWhite: 0.7 alpha: 1]; et.alignment = NSTextAlignmentCenter; et.frame = NSMakeRect(452, pages.bounds.size.height / 2 - 8, 120, 16); et.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; et.identifier = @"empty-text"; [al addSubview: et]; self.emptyViews = @[ ei, et ];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: al.bounds]; sc.hasVerticalScroller = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.dataSource = self; t.delegate = self; t.headerView = nil; t.rowHeight = 64; t.backgroundColor = NSColor.clearColor; t.identifier = @"alarms"; NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"a"]; [t addTableColumn: c]; sc.documentView = t; sc.drawsBackground = NO; [al addSubview: sc]; self.alarmTable = t;
	// Stopwatch
	NSView *sw = [[NSView alloc] initWithFrame: pages.bounds]; sw.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.swLabel = [NSTextField labelWithString: @"00:00.00"]; self.swLabel.font = [NSFont monospacedDigitSystemFontOfSize: 122 weight: NSFontWeightUltraLight]; self.swLabel.alignment = NSTextAlignmentCenter; self.swLabel.frame = NSMakeRect(212, PH - 147, 600, 150); self.swLabel.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: self.swLabel];
	NSArray *hd = @[ @"Lap No.", @"Split", @"Total" ]; for (int i = 0; i < 3; i++) { NSTextField *h = [NSTextField labelWithString: hd[i]]; h.font = [NSFont systemFontOfSize: 11]; h.textColor = NSColor.secondaryLabelColor; h.alignment = i == 0 ? NSTextAlignmentLeft : (i == 1 ? NSTextAlignmentCenter : NSTextAlignmentRight); h.frame = NSMakeRect(352 + i * 107, PH - 172, 107, 14); h.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: h]; }
	NSBox *ln = [[NSBox alloc] initWithFrame: NSMakeRect(352, PH - 173, 320, 1)]; ln.boxType = NSBoxSeparator; ln.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [sw addSubview: ln];
	self.swLap = Capsule(@"Lap", GREY, NSMakeRect(352, 51, 150, 26), self, @selector(lap:)); SetCapsule(self.swLap, @"Lap", GREY, NO); self.swLap.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMaxYMargin; [sw addSubview: self.swLap];
	self.swStart = Capsule(@"Start", GREEN, NSMakeRect(522, 51, 150, 26), self, @selector(startStop:)); self.swStart.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMaxYMargin; [sw addSubview: self.swStart];
	self.laps = [NSMutableArray array]; self.lapTotals = [NSMutableArray array]; NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(352, 90, 320, PH - 270)]; ls.drawsBackground = NO; ls.hasVerticalScroller = YES; ls.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewHeightSizable; NSTableView *lt = [[NSTableView alloc] initWithFrame: ls.bounds]; lt.dataSource = self; lt.delegate = self; lt.headerView = nil; lt.identifier = @"laps"; lt.backgroundColor = NSColor.clearColor; lt.rowHeight = 28; [lt addTableColumn: [[NSTableColumn alloc] initWithIdentifier: @"l"]]; ls.documentView = lt; [sw addSubview: ls]; self.lapTable = lt;
	// Timers
	NSView *tm = [[NSView alloc] initWithFrame: pages.bounds]; tm.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSArray *un = @[ @"hr", @"min", @"sec" ]; for (int i = 0; i < 3; i++) { NSTextField *h = [NSTextField labelWithString: un[i]]; h.font = [NSFont systemFontOfSize: 11]; h.textColor = NSColor.secondaryLabelColor; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(352 + i * 139, PH - 195, 40, 14); h.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: h]; }
	self.tmLabel = [NSTextField labelWithString: @"00:15:00"]; self.tmLabel.font = [NSFont monospacedDigitSystemFontOfSize: 100 weight: NSFontWeightUltraLight]; self.tmLabel.textColor = [NSColor colorWithWhite: 0.85 alpha: 1]; self.tmLabel.alignment = NSTextAlignmentCenter; self.tmLabel.frame = NSMakeRect(212, PH - 320, 600, 120); self.tmLabel.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: self.tmLabel];
	self.tmSet = [@[ @0, @15, @0 ] mutableCopy];
	for (int i = 0; i < 3; i++) { NSStepper *st = [[NSStepper alloc] initWithFrame: NSMakeRect(372 + i * 139, PH - 346, 19, 27)]; st.minValue = 0; st.maxValue = i == 0 ? 23 : 59; st.integerValue = [self.tmSet[i] integerValue]; st.tag = i; st.target = self; st.action = @selector(stepper:); st.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: st]; }
	NSTextField *tl = [NSTextField labelWithString: @"Timer"]; tl.font = [NSFont systemFontOfSize: 11]; tl.textColor = NSColor.secondaryLabelColor; tl.frame = NSMakeRect(492, PH - 345, 40, 14); tl.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: tl];
	NSPopUpButton *pp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(412, PH - 380, 200, 26) pullsDown: NO]; [pp addItemsWithTitles: @[ @"Radial (Default)" ]]; pp.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [tm addSubview: pp];
	self.tmCancel = Capsule(@"Cancel", GREY, NSMakeRect(352, 91, 150, 26), self, @selector(timerCancel:)); SetCapsule(self.tmCancel, @"Cancel", GREY, NO); self.tmCancel.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMaxYMargin; [tm addSubview: self.tmCancel];
	self.tmStart = Capsule(@"Start", GREEN, NSMakeRect(522, 91, 150, 26), self, @selector(timerStart:)); self.tmStart.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMaxYMargin; [tm addSubview: self.tmStart];
	[self saveAlarms]; self.views = @[ wc, al, sw, tm ]; [pages addSubview: wc];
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
- (void)checkAlarms {
	NSDateComponents *n = [NSCalendar.currentCalendar components: NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate: NSDate.date]; if (n.second != 0) return; NSInteger key = n.hour * 60 + n.minute; if (key == self.lastAlarmMinute) return;
	for (NSDictionary *a in self.alarms) if ([a[@"on"] boolValue] && [a[@"hour"] intValue] == n.hour && [a[@"minute"] intValue] == n.minute) { self.lastAlarmMinute = key; NSBeep(); NSAlert *al = [NSAlert new]; al.messageText = a[@"label"]; al.informativeText = [NSString stringWithFormat: @"%02d:%02d", (int)n.hour, (int)n.minute]; [al runModal]; }
}
- (void)update {
	[self checkAlarms];
	for (FaceView *f in self.faces) [f setNeedsDisplay: YES];
	if (self.swStarted) self.swLabel.stringValue = [self stopwatchText: self.swElapsed + [NSDate.date timeIntervalSinceDate: self.swStarted]];
	if (self.tmEnd) { NSTimeInterval left = [self.tmEnd timeIntervalSinceNow]; if (left <= 0) { self.tmEnd = nil; self.tmLeft = 0; SetCapsule(self.tmStart, @"Start", GREEN, YES); SetCapsule(self.tmCancel, @"Cancel", GREY, NO); self.tmLabel.stringValue = @"00:00:00"; NSBeep(); NSAlert *al = [NSAlert new]; al.messageText = @"Timer"; al.informativeText = @"Time’s up."; [al runModal]; } else self.tmLabel.stringValue = [NSString stringWithFormat: @"%02d:%02d:%02d", (int)ceil(left) / 3600, ((int)ceil(left) / 60) % 60, (int)ceil(left) % 60]; }
}
- (void)tabChanged: (NSSegmentedControl *)s { for (NSView *v in self.pages.subviews) [v removeFromSuperview]; NSView *v = self.views[s.selectedSegment]; v.frame = self.pages.bounds; [self.pages addSubview: v]; }
- (void)add: (id)s {
	if (self.tabs.selectedSegment == 1) { [self.alarms addObject: [@{ @"hour": @7, @"minute": @0, @"label": @"Alarm", @"on": @YES } mutableCopy]]; [self saveAlarms]; [self.alarmTable reloadData]; }
	else if (self.tabs.selectedSegment == 0) { NSAlert *a = [NSAlert new]; a.messageText = @"Add a city"; a.informativeText = @"Time zone identifier, for example Europe/London:"; NSTextField *f = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 240, 24)]; a.accessoryView = f; [a addButtonWithTitle: @"Add"]; [a addButtonWithTitle: @"Cancel"];
		if ([a runModal] == NSAlertFirstButtonReturn && [NSTimeZone timeZoneWithName: f.stringValue]) { NSMutableArray *z = [([NSUserDefaults.standardUserDefaults arrayForKey: @"worldClocks"] ?: @[ NSTimeZone.localTimeZone.name ]) mutableCopy]; [z addObject: f.stringValue]; [NSUserDefaults.standardUserDefaults setObject: z forKey: @"worldClocks"]; [self reloadZones]; } }
}
- (void)saveAlarms { [NSUserDefaults.standardUserDefaults setObject: self.alarms forKey: @"alarms"]; for (NSView *v in self.emptyViews) v.hidden = self.alarms.count > 0; self.alarmTable.enclosingScrollView.hidden = self.alarms.count == 0; }
- (void)startStop: (id)s { if (self.swStarted) { self.swElapsed += [NSDate.date timeIntervalSinceDate: self.swStarted]; self.swStarted = nil; SetCapsule(self.swStart, @"Start", GREEN, YES); SetCapsule(self.swLap, @"Reset", GREY, YES); } else { self.swStarted = NSDate.date; SetCapsule(self.swStart, @"Stop", RED, YES); SetCapsule(self.swLap, @"Lap", GREY, YES); } }
- (void)lap: (id)s { if (self.swStarted) { NSTimeInterval tot = self.swElapsed + [NSDate.date timeIntervalSinceDate: self.swStarted], prev = self.lapTotals.count ? [self.lapTotals.firstObject doubleValue] : 0; [self.lapTotals insertObject: @(tot) atIndex: 0]; [self.laps insertObject: @[ [self stopwatchText: tot - prev], [self stopwatchText: tot] ] atIndex: 0]; [self.lapTable reloadData]; } else { self.swElapsed = 0; [self.laps removeAllObjects]; [self.lapTotals removeAllObjects]; [self.lapTable reloadData]; self.swLabel.stringValue = @"00:00.00"; SetCapsule(self.swLap, @"Lap", GREY, NO); } }
- (void)stepper: (NSStepper *)st { self.tmSet[st.tag] = @(st.integerValue); if (!self.tmEnd) self.tmLabel.stringValue = [NSString stringWithFormat: @"%02d:%02d:%02d", [self.tmSet[0] intValue], [self.tmSet[1] intValue], [self.tmSet[2] intValue]]; }
- (void)timerStart: (id)s { if (self.tmEnd) { self.tmLeft = [self.tmEnd timeIntervalSinceNow]; self.tmEnd = nil; SetCapsule(self.tmStart, @"Resume", GREEN, YES); return; }
	NSTimeInterval t = self.tmLeft > 0 ? self.tmLeft : [self.tmSet[0] intValue] * 3600 + [self.tmSet[1] intValue] * 60 + [self.tmSet[2] intValue]; if (t <= 0) return; self.tmEnd = [NSDate dateWithTimeIntervalSinceNow: t]; SetCapsule(self.tmStart, @"Pause", [NSColor colorWithRed: 1 green: 0.62 blue: 0.04 alpha: 1], YES); SetCapsule(self.tmCancel, @"Cancel", GREY, YES); }
- (void)timerCancel: (id)s { self.tmEnd = nil; self.tmLeft = 0; SetCapsule(self.tmStart, @"Start", GREEN, YES); SetCapsule(self.tmCancel, @"Cancel", GREY, NO); self.tmLabel.stringValue = [NSString stringWithFormat: @"%02d:%02d:%02d", [self.tmSet[0] intValue], [self.tmSet[1] intValue], [self.tmSet[2] intValue]]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return [t.identifier isEqual: @"alarms"] ? self.alarms.count : self.laps.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 600, 64)];
	if ([t.identifier isEqual: @"alarms"]) { NSDictionary *a = self.alarms[r]; NSTextField *x = [NSTextField labelWithString: [NSString stringWithFormat: @"%02d:%02d", [a[@"hour"] intValue], [a[@"minute"] intValue]]]; x.font = [NSFont systemFontOfSize: 40 weight: NSFontWeightLight]; x.frame = NSMakeRect(24, 8, 160, 48); [v addSubview: x]; NSTextField *l = [NSTextField labelWithString: a[@"label"]]; l.textColor = NSColor.secondaryLabelColor; l.frame = NSMakeRect(190, 22, 300, 20); [v addSubview: l]; NSSwitch *sw = [NSSwitch new]; sw.state = [a[@"on"] boolValue] ? NSControlStateValueOn : NSControlStateValueOff; sw.frame = NSMakeRect(520, 18, 40, 24); sw.tag = r; sw.target = self; sw.action = @selector(alarmToggled:); [v addSubview: sw]; }
	else { NSArray *c3 = @[ @(self.laps.count - r).stringValue, self.laps[r][0], self.laps[r][1] ]; for (int i = 0; i < 3; i++) { NSTextField *x = [NSTextField labelWithString: c3[i]]; x.font = [NSFont monospacedDigitSystemFontOfSize: 13 weight: NSFontWeightRegular]; x.alignment = i == 0 ? NSTextAlignmentLeft : (i == 1 ? NSTextAlignmentCenter : NSTextAlignmentRight); x.frame = NSMakeRect(i * 107, 4, 107, 18); [v addSubview: x]; } }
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
