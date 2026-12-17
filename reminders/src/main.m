/* Reminders (com.apple.reminders) as a program on the Mac's AppKit: sidebar with the smart lists (Today, Scheduled, All, Flagged,
 * Completed) and My Lists, a list of reminders with circles, titles, notes and due dates, New Reminder, search.
 * Reminders are iCalendar VTODO (RFC 5545) files, one .ics per reminder in ~/Library/Reminders/<UUID>.list/ (Info.plist: Title, Color);
 * REM_DIR puts them elsewhere.  Needs no daemon (remindd, ReminderKit sync, iCloud, sharing, Siri, location alerts are not done).  Written for pearOS. */
#import <Cocoa/Cocoa.h>

#pragma mark Model

@interface RemList : NSObject
@property (copy) NSString *uuid, *title, *path; @property (strong) NSColor *color; @property (copy) NSString *colorHex;
@end
@implementation RemList @end

@interface Reminder : NSObject
@property (copy) NSString *uid, *title, *notes; @property (strong) NSDate *due; @property BOOL done, flagged, hasTime; @property NSInteger priority; @property (weak) RemList *list; @property (strong) NSMutableArray<NSString *> *extra;
@end
@implementation Reminder @end

static NSString *Root(void) { const char *e = getenv("REM_DIR"); return e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Reminders"]; }
static NSDateFormatter *DF(NSString *f, BOOL utc) { NSDateFormatter *d = [NSDateFormatter new]; d.dateFormat = f; d.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"]; if (utc) d.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0]; return d; }
static NSDate *ParseDate(NSString *v, BOOL *hasTime) { if (hasTime) *hasTime = v.length > 8; if (v.length == 8) return [DF(@"yyyyMMdd", NO) dateFromString: v]; if ([v hasSuffix: @"Z"]) return [DF(@"yyyyMMdd'T'HHmmss'Z'", YES) dateFromString: v]; return [DF(@"yyyyMMdd'T'HHmmss", NO) dateFromString: v]; }
static NSString *Esc(NSString *s) { s = [s stringByReplacingOccurrencesOfString: @"\\" withString: @"\\\\"]; s = [s stringByReplacingOccurrencesOfString: @"\n" withString: @"\\n"]; s = [s stringByReplacingOccurrencesOfString: @"," withString: @"\\,"]; return [s stringByReplacingOccurrencesOfString: @";" withString: @"\\;"]; }
static NSString *Unesc(NSString *s) { NSMutableString *r = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar c = [s characterAtIndex: i]; if (c == '\\' && i + 1 < s.length) { unichar n = [s characterAtIndex: ++i]; [r appendString: (n == 'n' || n == 'N') ? @"\n" : [NSString stringWithCharacters: &n length: 1]]; } else [r appendFormat: @"%C", c]; } return r; }

static NSArray<Reminder *> *ParseICS(NSString *text) {
	NSMutableArray *lines = [NSMutableArray array];
	for (NSString *l in [text componentsSeparatedByCharactersInSet: NSCharacterSet.newlineCharacterSet]) { if (l.length && ([l hasPrefix: @" "] || [l hasPrefix: @"\t"]) && lines.count) lines[lines.count - 1] = [lines.lastObject stringByAppendingString: [l substringFromIndex: 1]]; else if (l.length) [lines addObject: l]; }
	NSMutableArray *out = [NSMutableArray array]; Reminder *r = nil; int depth = 0;
	for (NSString *l in lines) {
		if ([l isEqualToString: @"BEGIN:VTODO"]) { r = [Reminder new]; r.extra = [NSMutableArray array]; depth = 0; continue; } if (!r) continue;
		if ([l isEqualToString: @"END:VTODO"]) { if (r.uid) { if (!r.title) r.title = @""; [out addObject: r]; } r = nil; continue; }
		if ([l hasPrefix: @"BEGIN:"]) depth++; if ([l hasPrefix: @"END:"]) depth--; if (depth) { [r.extra addObject: l]; continue; }
		NSRange c = [l rangeOfString: @":"]; if (c.location == NSNotFound) continue; NSString *name = [[[l substringToIndex: c.location] componentsSeparatedByString: @";"].firstObject uppercaseString], *v = [l substringFromIndex: c.location + 1];
		if ([name isEqual: @"UID"]) r.uid = v; else if ([name isEqual: @"SUMMARY"]) r.title = Unesc(v); else if ([name isEqual: @"DESCRIPTION"]) r.notes = Unesc(v); else if ([name isEqual: @"DUE"]) { BOOL t; r.due = ParseDate(v, &t); r.hasTime = t; }
		else if ([name isEqual: @"STATUS"]) r.done = [v isEqual: @"COMPLETED"]; else if ([name isEqual: @"PRIORITY"]) r.priority = v.integerValue; else if ([name isEqual: @"X-APPLE-FLAGGED"]) r.flagged = [v isEqual: @"1"];
		else if (![@[ @"DTSTAMP", @"CREATED", @"LAST-MODIFIED", @"COMPLETED", @"PERCENT-COMPLETE" ] containsObject: name]) [r.extra addObject: l];
	}
	return out;
}
static NSString *WriteICS(Reminder *r) {
	NSMutableArray *L = [NSMutableArray arrayWithObjects: @"BEGIN:VCALENDAR", @"VERSION:2.0", @"PRODID:-//Apple Inc.//macOS 26.7.2//EN", @"BEGIN:VTODO", [@"UID:" stringByAppendingString: r.uid], [@"DTSTAMP:" stringByAppendingString: [DF(@"yyyyMMdd'T'HHmmss'Z'", YES) stringFromDate: NSDate.date]], [@"SUMMARY:" stringByAppendingString: Esc(r.title ?: @"")], nil];
	if (r.notes.length) [L addObject: [@"DESCRIPTION:" stringByAppendingString: Esc(r.notes)]];
	if (r.due) [L addObject: r.hasTime ? [@"DUE:" stringByAppendingString: [DF(@"yyyyMMdd'T'HHmmss", NO) stringFromDate: r.due]] : [@"DUE;VALUE=DATE:" stringByAppendingString: [DF(@"yyyyMMdd", NO) stringFromDate: r.due]]];
	if (r.priority) [L addObject: [NSString stringWithFormat: @"PRIORITY:%ld", (long)r.priority]]; if (r.flagged) [L addObject: @"X-APPLE-FLAGGED:1"];
	[L addObject: r.done ? @"STATUS:COMPLETED" : @"STATUS:NEEDS-ACTION"]; if (r.done) [L addObject: [@"COMPLETED:" stringByAppendingString: [DF(@"yyyyMMdd'T'HHmmss'Z'", YES) stringFromDate: NSDate.date]]];
	[L addObjectsFromArray: r.extra]; [L addObject: @"END:VTODO"]; [L addObject: @"END:VCALENDAR"];
	NSMutableString *s = [NSMutableString string]; for (NSString *l in L) [s appendFormat: @"%@\r\n", l]; return s;
}

@interface RemStore : NSObject
@property (strong) NSMutableArray<RemList *> *lists; @property (strong) NSMutableArray<Reminder *> *items;
- (void)load; - (void)save: (Reminder *)r; - (void)remove: (Reminder *)r; - (RemList *)addList: (NSString *)t hex: (NSString *)h;
@end
@implementation RemStore
static NSColor *Hex(NSString *h) { unsigned v = 0; [[NSScanner scannerWithString: [h stringByReplacingOccurrencesOfString: @"#" withString: @""]] scanHexInt: &v]; return [NSColor colorWithSRGBRed: ((v >> 16) & 255) / 255.0 green: ((v >> 8) & 255) / 255.0 blue: (v & 255) / 255.0 alpha: 1]; }
- (RemList *)addList: (NSString *)t hex: (NSString *)h { RemList *l = [RemList new]; l.uuid = NSUUID.UUID.UUIDString; l.title = t; l.colorHex = h; l.color = Hex(h); l.path = [Root() stringByAppendingFormat: @"/%@.list", l.uuid];
	[NSFileManager.defaultManager createDirectoryAtPath: l.path withIntermediateDirectories: YES attributes: nil error: nil]; [@{ @"Title": t, @"Color": h, @"Key": l.uuid } writeToFile: [l.path stringByAppendingString: @"/Info.plist"] atomically: YES]; [self.lists addObject: l]; return l; }
- (void)load {
	NSFileManager *fm = NSFileManager.defaultManager; self.lists = [NSMutableArray array]; self.items = [NSMutableArray array]; [fm createDirectoryAtPath: Root() withIntermediateDirectories: YES attributes: nil error: nil];
	NSArray *dirs = [[fm contentsOfDirectoryAtPath: Root() error: nil] filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"self ENDSWITH '.list'"]]; if (!dirs.count) { [self addList: @"Reminders" hex: @"#007AFF"]; return; }
	for (NSString *d in [dirs sortedArrayUsingSelector: @selector(compare:)]) { NSString *p = [Root() stringByAppendingPathComponent: d]; NSDictionary *i = [NSDictionary dictionaryWithContentsOfFile: [p stringByAppendingString: @"/Info.plist"]] ?: @{};
		RemList *l = [RemList new]; l.uuid = [d stringByDeletingPathExtension]; l.title = i[@"Title"] ?: @"Reminders"; l.colorHex = i[@"Color"] ?: @"#007AFF"; l.color = Hex(l.colorHex); l.path = p; [self.lists addObject: l];
		for (NSString *f in [fm contentsOfDirectoryAtPath: p error: nil]) { if (![f.pathExtension isEqual: @"ics"]) continue; for (Reminder *r in ParseICS([NSString stringWithContentsOfFile: [p stringByAppendingPathComponent: f] encoding: NSUTF8StringEncoding error: nil] ?: @"")) { r.list = l; [self.items addObject: r]; } } }
}
- (void)save: (Reminder *)r { [WriteICS(r) writeToFile: [r.list.path stringByAppendingFormat: @"/%@.ics", r.uid] atomically: YES encoding: NSUTF8StringEncoding error: nil]; if (![self.items containsObject: r]) [self.items addObject: r]; }
- (void)remove: (Reminder *)r { [NSFileManager.defaultManager removeItemAtPath: [r.list.path stringByAppendingFormat: @"/%@.ics", r.uid] error: nil]; [self.items removeObject: r]; }
@end

#pragma mark Row

@interface RemRow : NSTableCellView
@property (strong) NSButton *circle, *flag; @property (strong) NSTextField *titleField, *sub;
@end
@implementation RemRow @end

#pragma mark Controller

typedef NS_ENUM(NSInteger, Smart) { SmartToday, SmartScheduled, SmartAll, SmartFlagged, SmartCompleted, SmartNone };

@interface RemController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSSearchFieldDelegate, NSTextFieldDelegate>
@property (strong) RemStore *store; @property (strong) NSWindow *window; @property (strong) NSTableView *rows, *lists; @property (strong) NSSplitViewController *splitVC; @property Smart smart; @property (strong) RemList *current; @property (copy) NSString *query;
@property (strong) NSArray<Reminder *> *shown; @property (strong) NSTextField *head, *count; @property (strong) NSMutableArray<NSButton *> *tiles; @property BOOL showCompleted, busy; @property (strong) NSTextField *empty, *completedLine;
@end

@implementation RemController
static NSString *Smarts[] = { @"Today", @"Scheduled", @"All", @"Flagged", @"Completed" };
static NSString *SmartSymbols[] = { @"calendar", @"calendar.badge.clock", @"tray.fill", @"flag.fill", @"checkmark" };
static NSString *SmartColors[] = { @"#4DA3FF", @"#FF6B6B", @"#7B7B80", @"#FF9F0A", @"#8E9094" };
- (BOOL)matches: (Reminder *)r smart: (Smart)s list: (RemList *)l {
	NSCalendar *c = NSCalendar.currentCalendar;
	switch (s) { case SmartToday: return !r.done && r.due && [c isDateInToday: r.due] ; case SmartScheduled: return !r.done && r.due != nil; case SmartAll: return !r.done; case SmartFlagged: return !r.done && r.flagged; case SmartCompleted: return r.done; default: return r.list == l && (self.showCompleted || !r.done); }
}
- (NSInteger)countFor: (Smart)s { NSInteger n = 0; for (Reminder *r in self.store.items) if ([self matches: r smart: s list: nil]) n++; return n; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.store = [RemStore new]; [self.store load]; self.smart = SmartNone; self.current = self.store.lists.firstObject; self.query = @"";
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(120, 72, 768, 692) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(520, 360); w.releasedWhenClosed = NO; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; [w setFrameAutosaveName: @"Reminders Window"]; self.window = w;
	NSView *side = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 368, 692)];  /* the sidebar item's view: AppKit draws the floating glass panel behind it */
	// smart list tiles: Today, Scheduled, All, Completed (Flagged is not shown by default in the original), 164 x 60, two columns
	self.tiles = [NSMutableArray array]; CGFloat tw = 164, th = 60, top = 692 - 52 - 3;
	for (int i = 0; i < 4; i++) { Smart sm = (Smart[]){ SmartToday, SmartScheduled, SmartAll, SmartCompleted }[i]; NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(22 + (i % 2) * (tw + 5), top - (i / 2 + 1) * th - (i / 2) * 6, tw, th)]; b.bordered = NO; b.wantsLayer = YES; b.layer.cornerRadius = 12; b.title = @""; b.tag = sm; b.target = self; b.action = @selector(pickSmart:); b.autoresizingMask = NSViewMinYMargin; [side addSubview: b]; [self.tiles addObject: b]; }
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 40, 368, 692 - 52 - 3 - 126 - 40 - 28)]; ls.drawsBackground = NO; ls.hasVerticalScroller = YES; ls.autoresizingMask = NSViewHeightSizable | NSViewWidthSizable;
	NSTableView *lt = [[NSTableView alloc] initWithFrame: ls.bounds]; lt.style = NSTableViewStyleSourceList; lt.headerView = nil; lt.backgroundColor = NSColor.clearColor; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"l"]; lc.resizingMask = NSTableColumnAutoresizingMask; lc.width = 340; lt.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle; [lt addTableColumn: lc]; lt.dataSource = self; lt.delegate = self; ls.documentView = lt; self.lists = lt; [side addSubview: ls];
	NSTextField *ml = [NSTextField labelWithString: @"My Lists"]; ml.textColor = NSColor.secondaryLabelColor; ml.font = [NSFont systemFontOfSize: 12]; ml.frame = NSMakeRect(22, NSMaxY(ls.frame) + 4, 200, 18); ml.autoresizingMask = NSViewMinYMargin; [side addSubview: ml];
	NSButton *al = [NSButton buttonWithTitle: @"  Add List" target: self action: @selector(addList:)]; al.image = [NSImage imageWithSystemSymbolName: @"plus.circle" accessibilityDescription: nil]; al.imagePosition = NSImageLeft; al.bordered = NO; al.frame = NSMakeRect(10, 8, 120, 24); [side addSubview: al];
	NSView *main = [[NSView alloc] initWithFrame: NSMakeRect(368, 0, 400, 692)]; main.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.head = [NSTextField labelWithString: @""]; self.head.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightBold]; self.head.frame = NSMakeRect(16, 692 - 100, 300, 36); self.head.autoresizingMask = NSViewMinYMargin; [main addSubview: self.head];
	self.count = [NSTextField labelWithString: @""]; self.count.font = [NSFont systemFontOfSize: 30 weight: NSFontWeightBold]; self.count.alignment = NSTextAlignmentRight; self.count.frame = NSMakeRect(300, 692 - 100, 84, 36); self.count.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin; [main addSubview: self.count];
	NSScrollView *rs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 40, 400, 692 - 100 - 48 - 24)]; rs.hasVerticalScroller = YES; rs.drawsBackground = NO; rs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *rt = [[NSTableView alloc] initWithFrame: rs.bounds]; rt.headerView = nil; rt.backgroundColor = NSColor.clearColor; rt.style = NSTableViewStyleInset; rt.usesAutomaticRowHeights = NO; NSTableColumn *rc = [[NSTableColumn alloc] initWithIdentifier: @"r"]; rc.resizingMask = NSTableColumnAutoresizingMask; rc.width = 372; rt.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle; [rt addTableColumn: rc]; rt.dataSource = self; rt.delegate = self; rs.documentView = rt; self.rows = rt; [main addSubview: rs];
	NSTextField *none = [NSTextField labelWithString: @"No Reminders"]; none.font = [NSFont systemFontOfSize: 22]; none.textColor = NSColor.tertiaryLabelColor; none.alignment = NSTextAlignmentCenter; none.frame = NSMakeRect(0, 692 / 2 - 60, 400, 28); none.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [main addSubview: none]; self.empty = none;
	NSTextField *cl = [NSTextField labelWithString: @""]; cl.font = [NSFont systemFontOfSize: 13]; cl.textColor = NSColor.secondaryLabelColor; cl.frame = NSMakeRect(16, 692 - 128, 250, 18); cl.autoresizingMask = NSViewMinYMargin; [main addSubview: cl]; self.completedLine = cl;
	NSButton *nr = [NSButton buttonWithTitle: @"  New Reminder" target: self action: @selector(newReminder:)]; nr.image = [NSImage imageWithSystemSymbolName: @"plus.circle.fill" accessibilityDescription: nil]; nr.imagePosition = NSImageLeft; nr.bordered = NO; nr.frame = NSMakeRect(20, 8, 160, 24); nr.autoresizingMask = NSViewMaxYMargin; [main addSubview: nr];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = side; NSViewController *mainVC = [NSViewController new]; mainVC.view = main;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 250; si.maximumThickness = 420; si.preferredThicknessFraction = 0.4; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = w.frame; self.splitVC = svc; w.contentViewController = svc; [w setFrame: keep display: NO];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"RemToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[self refresh]; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (void)refresh {
	if (self.busy) return; self.busy = YES;
	for (NSButton *b in self.tiles) { Smart sm = (Smart)b.tag; NSString *n = [NSString stringWithFormat: @"%ld", (long)[self countFor: sm]]; NSColor *col = Hex(SmartColors[sm]);
		for (NSView *v in [b.subviews copy]) [v removeFromSuperview];
		b.layer.backgroundColor = [col colorWithAlphaComponent: 0.75].CGColor;
		NSImageView *ic = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: SmartSymbols[sm] accessibilityDescription: nil]]; ic.contentTintColor = NSColor.whiteColor; ic.frame = NSMakeRect(8, 34, 22, 22); [b addSubview: ic];
		NSTextField *c = [NSTextField labelWithString: sm == SmartCompleted ? @"" : n]; c.font = [NSFont systemFontOfSize: 22 weight: NSFontWeightBold]; c.textColor = NSColor.whiteColor; c.alignment = NSTextAlignmentRight; c.frame = NSMakeRect(80, 30, 76, 28); [b addSubview: c];
		NSTextField *t = [NSTextField labelWithString: Smarts[sm]]; t.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; t.textColor = [NSColor.whiteColor colorWithAlphaComponent: 0.9]; t.frame = NSMakeRect(8, 6, 150, 18); [b addSubview: t];
		b.layer.borderWidth = self.smart == sm ? 2 : 0; b.layer.borderColor = NSColor.controlAccentColor.CGColor; }
	[self.lists reloadData]; if (self.smart == SmartNone) { NSInteger i = [self.store.lists indexOfObject: self.current]; if (i != NSNotFound) [self.lists selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO]; } else [self.lists deselectAll: nil];
	NSMutableArray *r = [NSMutableArray array]; for (Reminder *x in self.store.items) { if (![self matches: x smart: self.smart list: self.current]) continue; if (self.query.length && [[x.title stringByAppendingString: x.notes ?: @""] rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue; [r addObject: x]; }
	[r sortUsingComparator: ^NSComparisonResult(Reminder *a, Reminder *b) { if (a.done != b.done) return a.done ? NSOrderedDescending : NSOrderedAscending; if (a.due && b.due) return [a.due compare: b.due]; if (a.due != b.due) return a.due ? NSOrderedAscending : NSOrderedDescending; return [a.uid compare: b.uid]; }]; self.shown = r;
	NSColor *hc = self.smart == SmartNone ? self.current.color : Hex(SmartColors[self.smart]); if (self.smart == SmartToday || self.smart == SmartAll) hc = NSColor.systemBlueColor; self.head.stringValue = self.smart == SmartNone ? self.current.title : Smarts[self.smart]; self.head.textColor = hc; self.count.stringValue = [NSString stringWithFormat: @"%lu", (unsigned long)(self.smart == SmartCompleted ? 0 : r.count)]; self.count.textColor = hc; [self.rows reloadData]; self.empty.hidden = r.count > 0; NSInteger dn = 0; for (Reminder *x in self.store.items) if (x.done && (self.smart != SmartNone || x.list == self.current)) dn++; self.completedLine.stringValue = [NSString stringWithFormat: @"%ld Completed", (long)dn]; self.busy = NO;
}
- (void)pickSmart: (NSButton *)b { self.smart = (Smart)b.tag; [self refresh]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.rows ? (NSInteger)self.shown.count : (NSInteger)self.store.lists.count; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { if (t == self.lists) return 28; Reminder *x = self.shown[r]; return x.notes.length || x.due ? 44 : 30; }
- (NSString *)dueText: (Reminder *)r { if (!r.due) return @""; NSCalendar *c = NSCalendar.currentCalendar; NSString *d = [c isDateInToday: r.due] ? @"Today" : [c isDateInTomorrow: r.due] ? @"Tomorrow" : [c isDateInYesterday: r.due] ? @"Yesterday" : [NSDateFormatter localizedStringFromDate: r.due dateStyle: NSDateFormatterMediumStyle timeStyle: NSDateFormatterNoStyle]; return r.hasTime ? [d stringByAppendingFormat: @", %@", [NSDateFormatter localizedStringFromDate: r.due dateStyle: NSDateFormatterNoStyle timeStyle: NSDateFormatterShortStyle]] : d; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)row {
	if (t == self.lists) { RemList *l = self.store.lists[row]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 340, 28)]; NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"list.bullet" accessibilityDescription: nil]]; im.contentTintColor = NSColor.whiteColor; im.wantsLayer = YES; im.layer.backgroundColor = l.color.CGColor; im.layer.cornerRadius = 11; im.frame = NSMakeRect(2, 3, 22, 22); [v addSubview: im];
		NSTextField *tf = [NSTextField labelWithString: l.title]; tf.frame = NSMakeRect(32, 5, 240, 18); [v addSubview: tf]; NSInteger n = 0; for (Reminder *x in self.store.items) if (x.list == l && !x.done) n++; NSTextField *cn = [NSTextField labelWithString: n ? [NSString stringWithFormat: @"%ld", (long)n] : @""]; cn.textColor = NSColor.secondaryLabelColor; cn.alignment = NSTextAlignmentRight; cn.frame = NSMakeRect(290, 5, 40, 18); cn.autoresizingMask = NSViewMinXMargin; [v addSubview: cn]; return v; }
	Reminder *r = self.shown[row]; RemRow *v = [[RemRow alloc] initWithFrame: NSMakeRect(0, 0, 372, [self tableView: t heightOfRow: row])]; CGFloat h = v.frame.size.height;
	NSButton *cb = [NSButton buttonWithTitle: @"" target: self action: @selector(toggleDone:)]; cb.bordered = NO; cb.image = [NSImage imageWithSystemSymbolName: r.done ? @"largecircle.fill.circle" : @"circle" accessibilityDescription: @"Completed"]; cb.contentTintColor = r.done ? r.list.color : NSColor.tertiaryLabelColor; cb.imageScaling = NSImageScaleProportionallyUpOrDown; cb.frame = NSMakeRect(4, h - 25, 20, 20); cb.tag = row; cb.autoresizingMask = NSViewMinYMargin; [v addSubview: cb]; v.circle = cb;
	NSTextField *tf = [NSTextField textFieldWithString: r.title]; tf.bordered = NO; tf.drawsBackground = NO; tf.focusRingType = NSFocusRingTypeNone; tf.font = [NSFont systemFontOfSize: 13]; tf.textColor = r.done ? NSColor.secondaryLabelColor : NSColor.labelColor; tf.placeholderString = @"New Reminder"; tf.delegate = self; tf.tag = row; tf.frame = NSMakeRect(30, h - 25, 290, 20); tf.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [v addSubview: tf]; v.titleField = tf;
	NSString *sub = [@[ r.notes.length ? [r.notes componentsSeparatedByString: @"\n"].firstObject : @"", [self dueText: r] ] componentsJoinedByString: @""]; if (r.notes.length && r.due) sub = [NSString stringWithFormat: @"%@\n%@", [self dueText: r], [r.notes componentsSeparatedByString: @"\n"].firstObject];
	if (sub.length) { NSTextField *s = [NSTextField labelWithString: [sub stringByReplacingOccurrencesOfString: @"\n" withString: @" · "]]; s.font = [NSFont systemFontOfSize: 11]; s.textColor = r.due && !r.done && [r.due compare: NSDate.date] == NSOrderedAscending ? NSColor.systemRedColor : NSColor.secondaryLabelColor; s.frame = NSMakeRect(30, 3, 290, 15); s.autoresizingMask = NSViewWidthSizable; [v addSubview: s]; v.sub = s; }
	if (r.flagged) { NSImageView *f = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"flag.fill" accessibilityDescription: @"Flagged"]]; f.contentTintColor = NSColor.systemOrangeColor; f.frame = NSMakeRect(346, h - 25, 16, 16); f.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [v addSubview: f]; }
	return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (self.busy) return; if (n.object == self.lists && self.lists.selectedRow >= 0) { self.smart = SmartNone; self.current = self.store.lists[self.lists.selectedRow]; [self refresh]; } }
- (void)toggleDone: (NSButton *)b { Reminder *r = self.shown[b.tag]; r.done = !r.done; [self.store save: r]; [self refresh]; }
- (void)controlTextDidEndEditing: (NSNotification *)n { NSTextField *tf = n.object; if (tf.tag < 0 || tf.tag >= (NSInteger)self.shown.count) return; Reminder *r = self.shown[tf.tag]; if (![r.title isEqual: tf.stringValue]) { r.title = tf.stringValue; if (!r.title.length && !r.notes.length) [self.store remove: r]; else [self.store save: r]; [self refresh]; } else if (!r.title.length) { [self.store remove: r]; [self refresh]; } }
- (void)newReminder: (id)s { RemList *l = self.smart == SmartNone ? self.current : self.store.lists.firstObject; Reminder *r = [Reminder new]; r.uid = NSUUID.UUID.UUIDString; r.title = @""; r.list = l; r.extra = [NSMutableArray array]; if (self.smart == SmartToday) r.due = NSDate.date; [self.store.items addObject: r]; [self.store save: r]; NSInteger kk = self.smart == SmartCompleted ? 0 : 0; (void)kk; [self refresh];
	NSInteger i = [self.shown indexOfObject: r]; if (i != NSNotFound) { [self.rows scrollRowToVisible: i]; RemRow *v = [self.rows viewAtColumn: 0 row: i makeIfNecessary: YES]; [self.window makeFirstResponder: v.titleField]; } }
- (void)addList: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"New List"; NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 220, 24)]; t.placeholderString = @"List Name"; a.accessoryView = t; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; if ([a runModal] == NSAlertFirstButtonReturn && t.stringValue.length) { NSArray *cols = @[ @"#FF3B30", @"#FF9500", @"#FFCC00", @"#34C759", @"#007AFF", @"#AF52DE" ]; self.current = [self.store addList: t.stringValue hex: cols[self.store.lists.count % cols.count]]; self.smart = SmartNone; [self refresh]; } }
- (void)toggleCompleted: (NSMenuItem *)m { self.showCompleted = !self.showCompleted; m.state = self.showCompleted; [self refresh]; }
- (void)toggleFlag: (id)s { NSInteger r = self.rows.selectedRow; if (r < 0) return; Reminder *x = self.shown[r]; x.flagged = !x.flagged; [self.store save: x]; [self refresh]; }
- (void)deleteSelected: (id)s { NSInteger r = self.rows.selectedRow; if (r < 0) return; [self.store remove: self.shown[r]]; [self refresh]; }
- (void)toggleSidebar: (id)s { [self.splitVC toggleSidebar: s]; }
- (void)search: (NSSearchField *)f { self.query = f.stringValue; [self refresh]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"addlist", @"sidebar", NSToolbarFlexibleSpaceItemIdentifier, @"add", @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"sidebar"]) { it.image = [NSImage imageWithSystemSymbolName: @"sidebar.leading" accessibilityDescription: @"Sidebar"]; it.target = self; it.action = @selector(toggleSidebar:); it.label = @"Sidebar"; }
	else if ([i isEqual: @"addlist"]) { it.image = [NSImage imageWithSystemSymbolName: @"list.bullet.rectangle" accessibilityDescription: @"Add List"]; it.target = self; it.action = @selector(addList:); it.label = @"Add List"; }
	else if ([i isEqual: @"add"]) { it.image = [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"Add Reminder"]; it.target = self; it.action = @selector(newReminder:); it.label = @"Add Reminder"; }
	else if ([i isEqual: @"flag"]) { it.image = [NSImage imageWithSystemSymbolName: @"flag" accessibilityDescription: @"Flag"]; it.target = self; it.action = @selector(toggleFlag:); it.label = @"Flag"; }
	else if ([i isEqual: @"search"]) { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 226, 28)]; sf.placeholderString = @"Search"; sf.target = self; sf.action = @selector(search:); [sf.widthAnchor constraintEqualToConstant: 226].active = YES; it.view = sf; it.label = @"Search"; }
	return it;
}
@end

static int SelfTest(void) {
	int bad = 0; setenv("REM_DIR", [NSTemporaryDirectory() stringByAppendingPathComponent: NSUUID.UUID.UUIDString].UTF8String, 1);
	NSString *ics = @"BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VTODO\r\nUID:t1\r\nSUMMARY:Buy milk\\, eggs\r\nDUE;VALUE=DATE:20261220\r\nPRIORITY:1\r\nSTATUS:NEEDS-ACTION\r\nEND:VTODO\r\nEND:VCALENDAR\r\n";
	NSArray *a = ParseICS(ics); Reminder *r = a.firstObject; if (a.count != 1 || ![r.title isEqual: @"Buy milk, eggs"] || r.hasTime || r.done || r.priority != 1) { puts("FAIL parse"); bad++; }
	r.done = YES; r.flagged = YES; NSArray *b = ParseICS(WriteICS(r)); Reminder *q = b.firstObject; if (b.count != 1 || !q.done || !q.flagged || ![q.due isEqual: r.due] || ![q.title isEqual: r.title]) { puts("FAIL round trip"); bad++; }
	RemStore *s = [RemStore new]; [s load]; if (s.lists.count != 1) { puts("FAIL init"); bad++; } r.list = s.lists[0]; [s save: r]; RemStore *s2 = [RemStore new]; [s2 load]; if (s2.items.count != 1) { puts("FAIL reload"); bad++; }
	puts(bad ? "selftest FAILED" : "selftest ok"); return bad ? 1 : 0;
}

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) return SelfTest();
		NSApplication *app = [NSApplication sharedApplication]; RemController *c = [RemController new]; app.delegate = c; [app setActivationPolicy: NSApplicationActivationPolicyRegular];
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Reminders");
		Add(a, @"About Reminders", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Reminders", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Reminders", @selector(terminate:), @"q", 0); Add(a, @"Quit and Keep Windows", @selector(terminate:), @"q", NSEventModifierFlagCommand | NSEventModifierFlagOption);
		NSMenu *f = Top(bar, @"File"); Add(f, @"New Reminder", @selector(newReminder:), @"n", 0).target = c; Add(f, @"New List", @selector(addList:), @"n", NSEventModifierFlagCommand | NSEventModifierFlagShift).target = c; Add(f, @"New Group", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Pin List", nil, @"", 0); Add(f, @"Share List", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Show Reminder Info", nil, @"i", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Close", @selector(performClose:), @"w", 0); Add(f, @"Close All", @selector(performClose:), @"w", NSEventModifierFlagCommand | NSEventModifierFlagOption); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Print…", @selector(print:), @"p", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Delete", @selector(deleteSelected:), @"\b", NSEventModifierFlagCommand).target = c; Add(e, @"Select All", @selector(selectAll:), @"a", 0); [e addItem: NSMenuItem.separatorItem]; NSMenu *md = [[NSMenu alloc] initWithTitle: @"Mark Due Date As"]; for (NSArray *k in @[ @[ @"None", @"" ], @[ @"Today", @"t" ], @[ @"Tomorrow", @"t" ], @[ @"This Weekend", @"k" ], @[ @"Next Week", @"k" ] ]) [md addItemWithTitle: k[0] action: nil keyEquivalent: k[1]]; [e addItemWithTitle: @"Mark Due Date As" action: nil keyEquivalent: @""].submenu = md;
		NSMenu *v = Top(bar, @"View"); Add(v, @"Show Completed", @selector(toggleCompleted:), @"", 0).target = c; Add(v, @"Hide Sidebar", @selector(toggleSidebar:), @"s", NSEventModifierFlagCommand | NSEventModifierFlagControl).target = c; Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *r = Top(bar, @"Reminder"); Add(r, @"Flag", @selector(toggleFlag:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagShift).target = c;
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Reminders Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
