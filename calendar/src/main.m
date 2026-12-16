/* Calendar (com.apple.iCal) as a program on the Mac's AppKit: sidebar of calendars with check boxes, Day / Week / Month / Year
 * views, event editor, search.  Events are iCalendar (RFC 5545) files, one .ics per event in
 * ~/Library/Calendars/<UUID>.calendar/Events/ as the original's local ("On My Mac") store keeps them; CAL_DIR puts them elsewhere.
 * Needs no daemon (calaccessd, CalendarAgent are not used: no iCloud, no CalDAV accounts, no alerts).  Written for pearOS. */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#pragma mark Model

@interface CalEvent : NSObject
@property (copy) NSString *uid, *summary, *location, *notes; @property (strong) NSDate *start, *end; @property BOOL allDay;
@property (copy) NSString *rrule; @property (weak) id calendar; @property (strong) NSMutableArray<NSString *> *extra; // unknown lines, kept
@end
@implementation CalEvent @end

@interface CalCalendar : NSObject
@property (copy) NSString *uuid, *title; @property (strong) NSColor *color; @property BOOL shown; @property (copy) NSString *path; @property (strong) NSMutableArray<CalEvent *> *events;
@end
@implementation CalCalendar @end

static NSString *Root(void) { const char *e = getenv("CAL_DIR"); return e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Calendars"]; }
static NSCalendar *Cal(void) { return NSCalendar.currentCalendar; }

static NSDate *ParseICSDate(NSString *v, BOOL *allDay) {
	static NSDateFormatter *f1, *f2, *f3; if (!f1) { f1 = [NSDateFormatter new]; f1.dateFormat = @"yyyyMMdd'T'HHmmss'Z'"; f1.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0]; f1.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"];
		f2 = [NSDateFormatter new]; f2.dateFormat = @"yyyyMMdd'T'HHmmss"; f2.locale = f1.locale; f3 = [NSDateFormatter new]; f3.dateFormat = @"yyyyMMdd"; f3.locale = f1.locale; }
	if (allDay) *allDay = NO; if (v.length == 8) { if (allDay) *allDay = YES; return [f3 dateFromString: v]; } if ([v hasSuffix: @"Z"]) return [f1 dateFromString: v]; return [f2 dateFromString: v];
}
static NSString *FormatICSDate(NSDate *d, BOOL allDay) {
	static NSDateFormatter *f1, *f3; if (!f1) { f1 = [NSDateFormatter new]; f1.dateFormat = @"yyyyMMdd'T'HHmmss'Z'"; f1.timeZone = [NSTimeZone timeZoneForSecondsFromGMT: 0]; f1.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"]; f3 = [NSDateFormatter new]; f3.dateFormat = @"yyyyMMdd"; f3.locale = f1.locale; }
	return allDay ? [f3 stringFromDate: d] : [f1 stringFromDate: d];
}
static NSString *Esc(NSString *s) { s = [s stringByReplacingOccurrencesOfString: @"\\" withString: @"\\\\"]; s = [s stringByReplacingOccurrencesOfString: @"\n" withString: @"\\n"]; s = [s stringByReplacingOccurrencesOfString: @"," withString: @"\\,"]; return [s stringByReplacingOccurrencesOfString: @";" withString: @"\;"]; }
static NSString *Unesc(NSString *s) { NSMutableString *r = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar c = [s characterAtIndex: i]; if (c == '\\' && i + 1 < s.length) { unichar n = [s characterAtIndex: ++i]; [r appendString: (n == 'n' || n == 'N') ? @"\n" : [NSString stringWithCharacters: &n length: 1]]; } else [r appendFormat: @"%C", c]; } return r; }

/* parse the VEVENTs of an iCalendar text */
static NSArray<CalEvent *> *ParseICS(NSString *text) {
	NSMutableArray *lines = [NSMutableArray array];
	for (NSString *l in [text componentsSeparatedByCharactersInSet: NSCharacterSet.newlineCharacterSet]) {
		if (l.length && ([l hasPrefix: @" "] || [l hasPrefix: @"\t"]) && lines.count) lines[lines.count - 1] = [lines.lastObject stringByAppendingString: [l substringFromIndex: 1]]; else if (l.length) [lines addObject: l]; }
	NSMutableArray *out = [NSMutableArray array]; CalEvent *e = nil; int depth = 0;
	for (NSString *l in lines) {
		if ([l isEqualToString: @"BEGIN:VEVENT"]) { e = [CalEvent new]; e.extra = [NSMutableArray array]; depth = 0; continue; }
		if (!e) continue;
		if ([l isEqualToString: @"END:VEVENT"]) { if (e.uid && e.start) { if (!e.end) e.end = e.allDay ? [e.start dateByAddingTimeInterval: 86400] : e.start; [out addObject: e]; } e = nil; continue; }
		if ([l hasPrefix: @"BEGIN:"]) depth++; if ([l hasPrefix: @"END:"]) depth--; if (depth) { [e.extra addObject: l]; continue; }
		NSRange c = [l rangeOfString: @":"]; if (c.location == NSNotFound) continue;
		NSString *k = [l substringToIndex: c.location], *v = [l substringFromIndex: c.location + 1]; NSString *name = [[k componentsSeparatedByString: @";"].firstObject uppercaseString];
		if ([name isEqual: @"UID"]) e.uid = v; else if ([name isEqual: @"SUMMARY"]) e.summary = Unesc(v); else if ([name isEqual: @"LOCATION"]) e.location = Unesc(v); else if ([name isEqual: @"DESCRIPTION"]) e.notes = Unesc(v);
		else if ([name isEqual: @"RRULE"]) e.rrule = v;
		else if ([name isEqual: @"DTSTART"]) { BOOL ad; e.start = ParseICSDate(v, &ad); e.allDay = ad; }
		else if ([name isEqual: @"DTEND"]) e.end = ParseICSDate(v, NULL);
		else if (![@[ @"DTSTAMP", @"CREATED", @"LAST-MODIFIED" ] containsObject: name]) [e.extra addObject: l];
	}
	return out;
}
static NSString *FoldLine(NSString *l) { NSMutableString *r = [NSMutableString string]; NSData *d = [l dataUsingEncoding: NSUTF8StringEncoding]; if (d.length <= 75) return l; NSUInteger i = 0; while (i < l.length) { NSUInteger n = MIN(i == 0 ? 70 : 69, l.length - i); [r appendString: (i ? @"\r\n " : @"")]; [r appendString: [l substringWithRange: NSMakeRange(i, n)]]; i += n; } return r; }
static NSString *WriteICS(CalEvent *e) {
	NSMutableArray *L = [NSMutableArray arrayWithObjects: @"BEGIN:VCALENDAR", @"VERSION:2.0", @"PRODID:-//Apple Inc.//macOS 26.7.2//EN", @"CALSCALE:GREGORIAN", @"BEGIN:VEVENT", [@"UID:" stringByAppendingString: e.uid], [@"DTSTAMP:" stringByAppendingString: FormatICSDate(NSDate.date, NO)], nil];
	NSString *ad = e.allDay ? @";VALUE=DATE" : @""; [L addObject: [NSString stringWithFormat: @"DTSTART%@:%@", ad, FormatICSDate(e.start, e.allDay)]]; [L addObject: [NSString stringWithFormat: @"DTEND%@:%@", ad, FormatICSDate(e.end, e.allDay)]];
	[L addObject: [@"SUMMARY:" stringByAppendingString: Esc(e.summary ?: @"")]]; if (e.location.length) [L addObject: [@"LOCATION:" stringByAppendingString: Esc(e.location)]]; if (e.notes.length) [L addObject: [@"DESCRIPTION:" stringByAppendingString: Esc(e.notes)]]; if (e.rrule) [L addObject: [@"RRULE:" stringByAppendingString: e.rrule]];
	[L addObjectsFromArray: e.extra]; [L addObject: @"END:VEVENT"]; [L addObject: @"END:VCALENDAR"];
	NSMutableString *s = [NSMutableString string]; for (NSString *l in L) [s appendFormat: @"%@\r\n", FoldLine(l)]; return s;
}

/* occurrences of e that start inside [a, b): the event itself, and DAILY / WEEKLY / MONTHLY / YEARLY rules (INTERVAL, COUNT, UNTIL) */
static NSArray<NSDate *> *Occurrences(CalEvent *e, NSDate *a, NSDate *b) {
	NSMutableArray *r = [NSMutableArray array]; NSTimeInterval len = [e.end timeIntervalSinceDate: e.start];
	if (!e.rrule) { if ([e.start compare: b] == NSOrderedAscending && [[e.start dateByAddingTimeInterval: MAX(len, 1)] compare: a] == NSOrderedDescending) [r addObject: e.start]; return r; }
	NSMutableDictionary *p = [NSMutableDictionary dictionary]; for (NSString *kv in [e.rrule componentsSeparatedByString: @";"]) { NSArray *x = [kv componentsSeparatedByString: @"="]; if (x.count == 2) p[x[0]] = x[1]; }
	NSString *fr = p[@"FREQ"]; NSInteger iv = MAX(1, [p[@"INTERVAL"] integerValue]), cnt = [p[@"COUNT"] integerValue]; NSDate *until = p[@"UNTIL"] ? ParseICSDate(p[@"UNTIL"], NULL) : nil;
	NSCalendarUnit u = [fr isEqual: @"DAILY"] ? NSCalendarUnitDay : [fr isEqual: @"WEEKLY"] ? NSCalendarUnitWeekOfYear : [fr isEqual: @"MONTHLY"] ? NSCalendarUnitMonth : [fr isEqual: @"YEARLY"] ? NSCalendarUnitYear : 0;
	if (!u) return r;
	for (NSInteger i = 0; i < 4000; i++) {
		if (cnt && i >= cnt) break; NSDateComponents *dc = [NSDateComponents new]; [dc setValue: i * iv forComponent: u]; NSDate *d = [Cal() dateByAddingComponents: dc toDate: e.start options: 0];
		if ([d compare: b] != NSOrderedAscending || (until && [d compare: until] == NSOrderedDescending)) break;
		if ([[d dateByAddingTimeInterval: MAX(len, 1)] compare: a] == NSOrderedDescending) [r addObject: d];
	}
	return r;
}

#pragma mark Store

@interface CalStore : NSObject
@property (strong) NSMutableArray<CalCalendar *> *calendars;
- (void)load; - (void)saveEvent: (CalEvent *)e; - (void)deleteEvent: (CalEvent *)e; - (CalCalendar *)importICS: (NSString *)path;
@end
@implementation CalStore
- (NSColor *)hex: (NSString *)h { unsigned v = 0; [[NSScanner scannerWithString: [h stringByReplacingOccurrencesOfString: @"#" withString: @""]] scanHexInt: &v]; return [NSColor colorWithSRGBRed: ((v >> 16) & 255) / 255.0 green: ((v >> 8) & 255) / 255.0 blue: (v & 255) / 255.0 alpha: 1]; }
- (void)load {
	NSFileManager *fm = NSFileManager.defaultManager; self.calendars = [NSMutableArray array]; [fm createDirectoryAtPath: Root() withIntermediateDirectories: YES attributes: nil error: nil];
	NSArray *dirs = [[fm contentsOfDirectoryAtPath: Root() error: nil] filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"self ENDSWITH '.calendar'"]];
	if (!dirs.count) for (NSArray *d in @[ @[ @"Home", @"#63DA38" ], @[ @"Work", @"#1BADF8" ] ]) { NSString *u = NSUUID.UUID.UUIDString, *p = [Root() stringByAppendingFormat: @"/%@.calendar", u]; [fm createDirectoryAtPath: [p stringByAppendingString: @"/Events"] withIntermediateDirectories: YES attributes: nil error: nil];
		[@{ @"Title": d[0], @"Color": d[1], @"Key": u, @"Type": @"Local" } writeToFile: [p stringByAppendingString: @"/Info.plist"] atomically: YES]; }
	dirs = [[fm contentsOfDirectoryAtPath: Root() error: nil] filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"self ENDSWITH '.calendar'"]];
	for (NSString *d in [dirs sortedArrayUsingSelector: @selector(compare:)]) {
		NSString *p = [Root() stringByAppendingPathComponent: d]; NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile: [p stringByAppendingString: @"/Info.plist"]] ?: @{};
		CalCalendar *c = [CalCalendar new]; c.uuid = [d stringByDeletingPathExtension]; c.title = info[@"Title"] ?: @"Calendar"; c.color = [self hex: info[@"Color"] ?: @"#1BADF8"]; c.shown = ![info[@"Hidden"] boolValue]; c.path = p; c.events = [NSMutableArray array];
		for (NSString *f in [fm contentsOfDirectoryAtPath: [p stringByAppendingString: @"/Events"] error: nil]) {
			if (![f.pathExtension isEqual: @"ics"] && ![f.pathExtension isEqual: @"icsevent"]) continue;
			NSString *t = [NSString stringWithContentsOfFile: [p stringByAppendingFormat: @"/Events/%@", f] encoding: NSUTF8StringEncoding error: nil]; for (CalEvent *e in ParseICS(t ?: @"")) { e.calendar = c; [c.events addObject: e]; } }
		[self.calendars addObject: c];
	}
}
- (void)saveEvent: (CalEvent *)e { CalCalendar *c = e.calendar; NSString *d = [c.path stringByAppendingString: @"/Events"]; [NSFileManager.defaultManager createDirectoryAtPath: d withIntermediateDirectories: YES attributes: nil error: nil]; [WriteICS(e) writeToFile: [d stringByAppendingFormat: @"/%@.ics", e.uid] atomically: YES encoding: NSUTF8StringEncoding error: nil]; if (![c.events containsObject: e]) [c.events addObject: e]; }
- (void)deleteEvent: (CalEvent *)e { CalCalendar *c = e.calendar; [NSFileManager.defaultManager removeItemAtPath: [c.path stringByAppendingFormat: @"/Events/%@.ics", e.uid] error: nil]; [c.events removeObject: e]; }
- (CalCalendar *)importICS: (NSString *)path {
	NSString *t = [NSString stringWithContentsOfFile: path encoding: NSUTF8StringEncoding error: nil]; if (!t) return nil; CalCalendar *c = self.calendars.firstObject;
	for (CalEvent *e in ParseICS(t)) { e.calendar = c; [self saveEvent: e]; } return c;
}
@end

#pragma mark Calendar view (Day, Week, Month, Year)

typedef NS_ENUM(NSInteger, CalMode) { CalDay, CalWeek, CalMonth, CalYear };
@class CalController;
@interface CalView : NSView
@property CalMode mode; @property (strong) NSDate *date; @property (strong) CalStore *store; @property (weak) CalController *ctl; @property (copy) NSString *query; @property (strong) NSDate *selected;
- (NSDate *)rangeStart; - (NSDate *)rangeEnd;
@end

@interface CalController : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSearchFieldDelegate>
@property (strong) NSWindow *window; @property (strong) CalStore *store; @property (strong) CalView *view; @property (strong) NSOutlineView *outline; @property (strong) NSTextField *title_; @property (strong) NSSegmentedControl *modes; @property (strong) NSSplitView *split;
- (void)edit: (CalEvent *)e at: (NSDate *)d allDay: (BOOL)ad; - (void)refresh;
@end

@implementation CalView {
	NSMutableArray *_hits; // @{rect, event}
}
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSDate *)rangeStart { NSCalendar *c = Cal(); NSDate *d = self.date;
	switch (self.mode) { case CalDay: return [c startOfDayForDate: d];
		case CalWeek: { NSDate *s; [c rangeOfUnit: NSCalendarUnitWeekOfYear startDate: &s interval: NULL forDate: d]; return s; }
		case CalMonth: { NSDate *s; [c rangeOfUnit: NSCalendarUnitMonth startDate: &s interval: NULL forDate: d]; NSDate *w; [c rangeOfUnit: NSCalendarUnitWeekOfYear startDate: &w interval: NULL forDate: s]; return w; }
		default: { NSDate *s; [c rangeOfUnit: NSCalendarUnitYear startDate: &s interval: NULL forDate: d]; return s; } } }
- (NSInteger)monthRows { NSDate *a = self.rangeStart; NSDate *m; NSTimeInterval iv; [Cal() rangeOfUnit: NSCalendarUnitMonth startDate: &m interval: &iv forDate: self.date]; return (NSInteger)ceil(([m dateByAddingTimeInterval: iv].timeIntervalSince1970 - a.timeIntervalSince1970) / (7 * 86400) - 0.01); }
- (NSDate *)rangeEnd { NSCalendar *c = Cal(); NSDateComponents *dc = [NSDateComponents new];
	switch (self.mode) { case CalDay: dc.day = 1; break; case CalWeek: dc.day = 7; break; case CalMonth: dc.day = 7 * [self monthRows]; break; default: dc.year = 1; } return [c dateByAddingComponents: dc toDate: self.rangeStart options: 0]; }
- (NSArray *)eventsFrom: (NSDate *)a to: (NSDate *)b { // @[ @[event, start] ] sorted
	NSMutableArray *r = [NSMutableArray array];
	for (CalCalendar *c in self.store.calendars) { if (!c.shown) continue; for (CalEvent *e in c.events) {
		if (self.query.length && [[e.summary stringByAppendingFormat: @" %@ %@", e.location ?: @"", e.notes ?: @""] rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue;
		for (NSDate *s in Occurrences(e, a, b)) [r addObject: @[ e, s ]]; } }
	return [r sortedArrayUsingComparator: ^NSComparisonResult(NSArray *x, NSArray *y) { return [x[1] compare: y[1]]; }];
}
static NSString *Fmt(NSString *f, NSDate *d) { static NSDateFormatter *df; if (!df) df = [NSDateFormatter new]; df.dateFormat = f; return [df stringFromDate: d]; }
- (NSDate *)dayAt: (NSInteger)i from: (NSDate *)s { NSDateComponents *dc = [NSDateComponents new]; dc.day = i; return [Cal() dateByAddingComponents: dc toDate: s options: 0]; }
- (void)drawText: (NSString *)t at: (NSRect)r font: (NSFont *)f color: (NSColor *)c align: (NSTextAlignment)al {
	NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.alignment = al; p.lineBreakMode = NSLineBreakByTruncatingTail; [t drawInRect: r withAttributes: @{ NSFontAttributeName: f, NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: p }]; }
- (void)drawRect: (NSRect)dirty {
	[NSColor.textBackgroundColor setFill]; NSRectFill(self.bounds); _hits = [NSMutableArray array]; NSRect b = self.bounds; NSColor *grid = NSColor.separatorColor; NSDate *today = [Cal() startOfDayForDate: NSDate.date];
	if (self.mode == CalMonth) {
		NSInteger rows = [self monthRows]; CGFloat hh = 37, cw = b.size.width / 7, rh = (b.size.height - hh) / rows; NSDate *s = self.rangeStart; NSDate *e = self.rangeEnd; NSArray *ev = [self eventsFrom: s to: e];
		NSDateComponents *mc = [Cal() components: NSCalendarUnitMonth fromDate: self.date];
		for (int c = 0; c < 7; c++) { NSDate *d = [self dayAt: c from: s]; [self drawText: Fmt(@"EEE", d) at: NSMakeRect(c * cw, 10, cw - 12, 20) font: [NSFont systemFontOfSize: 15] color: NSColor.secondaryLabelColor align: NSTextAlignmentRight]; }
		[grid setStroke]; for (NSInteger r = 0; r <= rows; r++) { NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: NSMakePoint(0, hh + r * rh + .5)]; [p lineToPoint: NSMakePoint(b.size.width, hh + r * rh + .5)]; p.lineWidth = 1; [p stroke]; }
		for (int c = 1; c < 7; c++) { NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: NSMakePoint(c * cw + .5, hh)]; [p lineToPoint: NSMakePoint(c * cw + .5, b.size.height)]; [p stroke]; }
		for (NSInteger r = 0; r < rows; r++) for (int c = 0; c < 7; c++) {
			NSDate *d = [self dayAt: r * 7 + c from: s]; NSRect cell = NSMakeRect(c * cw, hh + r * rh, cw, rh); BOOL other = [Cal() components: NSCalendarUnitMonth fromDate: d].month != mc.month; BOOL isT = [d isEqual: today], isSel = self.selected && [Cal() isDate: d inSameDayAsDate: self.selected];
			if ([Cal() isDateInWeekend: d]) { [[NSColor.labelColor colorWithAlphaComponent: 0.035] setFill]; NSRectFill(cell); }
			if (isSel) { [[NSColor.controlAccentColor colorWithAlphaComponent: 0.12] setFill]; NSRectFill(NSInsetRect(cell, 1, 1)); }
			NSString *num = [Cal() component: NSCalendarUnitDay fromDate: d] == 1 ? Fmt(@"MMM d", d) : Fmt(@"d", d); NSRect nr = NSMakeRect(cell.origin.x + 2, cell.origin.y + 5, cw - 12, 20);
			if (isT) { [NSColor.systemRedColor setFill]; NSRect pill = NSMakeRect(NSMaxX(cell) - 8 - [num sizeWithAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 15] }].width - 8, cell.origin.y + 5, [num sizeWithAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 15] }].width + 12, 24); [[NSBezierPath bezierPathWithRoundedRect: pill xRadius: 12 yRadius: 12] fill]; [self drawText: num at: NSMakeRect(pill.origin.x, pill.origin.y + 2, pill.size.width, 20) font: [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold] color: NSColor.whiteColor align: NSTextAlignmentCenter]; }
			else [self drawText: num at: nr font: [NSFont systemFontOfSize: 15] color: other ? NSColor.tertiaryLabelColor : NSColor.labelColor align: NSTextAlignmentRight];
			CGFloat y = cell.origin.y + 31; NSInteger shown = 0, total = 0; for (NSArray *x in ev) { CalEvent *evn = x[0]; NSDate *st = x[1]; NSDate *dayEnd = [self dayAt: 1 from: d]; NSTimeInterval len = [evn.end timeIntervalSinceDate: evn.start]; BOOL covers = [st compare: dayEnd] == NSOrderedAscending && [[st dateByAddingTimeInterval: MAX(len, 1)] compare: d] == NSOrderedDescending; if (!covers) continue; total++;
				if (y + 16 > NSMaxY(cell) - 2) continue; shown++; NSRect er = NSMakeRect(cell.origin.x + 3, y, cw - 6, 15); NSColor *col = [(CalCalendar *)evn.calendar color]; [_hits addObject: @[ [NSValue valueWithRect: er], evn ]];
				if (evn.allDay || len >= 86400) { [[col colorWithAlphaComponent: 0.25] setFill]; [[NSBezierPath bezierPathWithRoundedRect: er xRadius: 7.5 yRadius: 7.5] fill]; [col setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(er.origin.x + 2, er.origin.y + 2.5, 10, 10)] fill]; [self drawText: evn.summary at: NSMakeRect(er.origin.x + 15, er.origin.y, er.size.width - 17, 15) font: [NSFont systemFontOfSize: 11] color: [col blendedColorWithFraction: 0.45 ofColor: NSColor.blackColor] align: NSTextAlignmentLeft]; }
				else { [[col colorWithAlphaComponent: 0.15] setFill]; [[NSBezierPath bezierPathWithRoundedRect: er xRadius: 4 yRadius: 4] fill]; [col setFill]; NSRectFill(NSMakeRect(er.origin.x, er.origin.y + 1, 3, 13)); [self drawText: [NSString stringWithFormat: @"%@  %@", Fmt(@"h:mm a", st), evn.summary] at: NSMakeRect(er.origin.x + 6, er.origin.y, er.size.width - 8, 15) font: [NSFont systemFontOfSize: 11] color: NSColor.labelColor align: NSTextAlignmentLeft]; }
				y += 17; }
			if (total > shown) [self drawText: [NSString stringWithFormat: @"%ld more", (long)(total - shown)] at: NSMakeRect(cell.origin.x + 4, NSMaxY(cell) - 16, cw - 8, 14) font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor align: NSTextAlignmentLeft];
		}
	} else if (self.mode == CalYear) {
		NSDate *s = self.rangeStart; CGFloat mw = b.size.width / 4, mh = b.size.height / 3;
		for (int m = 0; m < 12; m++) { NSDateComponents *dc = [NSDateComponents new]; dc.month = m; NSDate *ms = [Cal() dateByAddingComponents: dc toDate: s options: 0]; NSRect r = NSMakeRect((m % 4) * mw + 14, (m / 4) * mh + 8, mw - 28, mh - 12);
			[self drawText: Fmt(@"MMMM", ms) at: NSMakeRect(r.origin.x, r.origin.y, r.size.width, 20) font: [NSFont systemFontOfSize: 14 weight: NSFontWeightBold] color: NSColor.systemRedColor align: NSTextAlignmentLeft];
			NSDate *w; [Cal() rangeOfUnit: NSCalendarUnitWeekOfYear startDate: &w interval: NULL forDate: ms]; CGFloat dw = r.size.width / 7, dh = (r.size.height - 24) / 7;
			for (int c = 0; c < 7; c++) [self drawText: [Fmt(@"EEEEE", [self dayAt: c from: w]) uppercaseString] at: NSMakeRect(r.origin.x + c * dw, r.origin.y + 22, dw, 12) font: [NSFont systemFontOfSize: 9 weight: NSFontWeightMedium] color: NSColor.secondaryLabelColor align: NSTextAlignmentCenter];
			for (int i = 0; i < 42; i++) { NSDate *d = [self dayAt: i from: w]; if ([Cal() component: NSCalendarUnitMonth fromDate: d] != [Cal() component: NSCalendarUnitMonth fromDate: ms]) continue; NSRect dr = NSMakeRect(r.origin.x + (i % 7) * dw, r.origin.y + 36 + (i / 7) * dh, dw, dh);
				if ([d isEqual: today]) { [NSColor.systemRedColor setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(NSMidX(dr) - 8, dr.origin.y, 16, 16)] fill]; }
				[self drawText: Fmt(@"d", d) at: NSMakeRect(dr.origin.x, dr.origin.y + 1, dw, 14) font: [NSFont systemFontOfSize: 10] color: [d isEqual: today] ? NSColor.whiteColor : NSColor.labelColor align: NSTextAlignmentCenter]; } }
	} else { // Day and Week: all-day band, then the hours
		NSDate *s = self.rangeStart; int days = self.mode == CalDay ? 1 : 7; CGFloat gutter = 56, hh = 44, adh = 22, hour = 48, cw = (b.size.width - gutter) / days; NSArray *ev = [self eventsFrom: s to: self.rangeEnd];
		for (int c = 0; c < days; c++) { NSDate *d = [self dayAt: c from: s]; BOOL isT = [d isEqual: today]; NSRect hr = NSMakeRect(gutter + c * cw, 0, cw, hh);
			[self drawText: [Fmt(@"EEE", d) uppercaseString] at: NSMakeRect(hr.origin.x, 6, cw, 14) font: [NSFont systemFontOfSize: 10 weight: NSFontWeightMedium] color: NSColor.secondaryLabelColor align: NSTextAlignmentCenter];
			if (isT) { [NSColor.systemRedColor setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(NSMidX(hr) - 11, 20, 22, 22)] fill]; }
			[self drawText: Fmt(@"d", d) at: NSMakeRect(hr.origin.x, 23, cw, 18) font: [NSFont systemFontOfSize: 15] color: isT ? NSColor.whiteColor : NSColor.labelColor align: NSTextAlignmentCenter]; }
		CGFloat top = hh + adh; [grid setStroke];
		for (int h = 0; h <= 24; h++) { CGFloat y = top + h * hour + .5; if (y > b.size.height + 1 && h > 0) break; NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: NSMakePoint(gutter, y)]; [p lineToPoint: NSMakePoint(b.size.width, y)]; [p stroke];
			if (h > 0 && h < 24) [self drawText: h == 12 ? @"noon" : Fmt(@"h a", [Cal() dateBySettingHour: h minute: 0 second: 0 ofDate: today options: 0]) at: NSMakeRect(0, y - 7, gutter - 6, 14) font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor align: NSTextAlignmentRight]; }
		for (int c = 0; c <= days; c++) { NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: NSMakePoint(gutter + c * cw + .5, hh)]; [p lineToPoint: NSMakePoint(gutter + c * cw + .5, b.size.height)]; [p stroke]; }
		NSBezierPath *hl = [NSBezierPath bezierPath]; [hl moveToPoint: NSMakePoint(0, hh + .5)]; [hl lineToPoint: NSMakePoint(b.size.width, hh + .5)]; [hl stroke];
		for (int c = 0; c < days; c++) { NSDate *d = [self dayAt: c from: s]; NSDate *dayEnd = [self dayAt: 1 from: d]; CGFloat adY = hh + 2;
			for (NSArray *x in ev) { CalEvent *e = x[0]; NSDate *st = x[1]; NSTimeInterval len = [e.end timeIntervalSinceDate: e.start]; BOOL covers = [st compare: dayEnd] == NSOrderedAscending && [[st dateByAddingTimeInterval: MAX(len, 1)] compare: d] == NSOrderedDescending; if (!covers) continue; NSColor *col = [(CalCalendar *)e.calendar color];
				if (e.allDay || len >= 86400) { NSRect er = NSMakeRect(gutter + c * cw + 2, adY, cw - 4, 17); adY += 0; [col setFill]; [[NSBezierPath bezierPathWithRoundedRect: er xRadius: 4 yRadius: 4] fill]; [self drawText: e.summary at: NSMakeRect(er.origin.x + 4, er.origin.y + 1, er.size.width - 6, 15) font: [NSFont systemFontOfSize: 11 weight: NSFontWeightMedium] color: NSColor.whiteColor align: NSTextAlignmentLeft]; [_hits addObject: @[ [NSValue valueWithRect: er], e ]]; continue; }
				NSDateComponents *sc = [Cal() components: NSCalendarUnitHour | NSCalendarUnitMinute fromDate: st]; CGFloat y0 = top + (sc.hour + sc.minute / 60.0) * hour; CGFloat hgt = MAX(18, len / 3600.0 * hour); NSRect er = NSMakeRect(gutter + c * cw + 2, y0 + 1, cw - 5, hgt - 2);
				[[col colorWithAlphaComponent: 0.2] setFill]; [[NSBezierPath bezierPathWithRoundedRect: er xRadius: 5 yRadius: 5] fill]; [col setFill]; NSRectFill(NSMakeRect(er.origin.x, er.origin.y, 4, er.size.height));
				[self drawText: e.summary at: NSMakeRect(er.origin.x + 8, er.origin.y + 2, er.size.width - 10, 14) font: [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold] color: NSColor.labelColor align: NSTextAlignmentLeft];
				if (hgt > 32) [self drawText: Fmt(@"h:mm a", st) at: NSMakeRect(er.origin.x + 8, er.origin.y + 16, er.size.width - 10, 14) font: [NSFont systemFontOfSize: 10] color: NSColor.secondaryLabelColor align: NSTextAlignmentLeft];
				[_hits addObject: @[ [NSValue valueWithRect: er], e ]]; } }
		if ([today compare: s] != NSOrderedAscending && [today compare: self.rangeEnd] == NSOrderedAscending) { NSDateComponents *nc = [Cal() components: NSCalendarUnitHour | NSCalendarUnitMinute fromDate: NSDate.date]; CGFloat y = top + (nc.hour + nc.minute / 60.0) * hour; NSInteger col = (NSInteger)([today timeIntervalSinceDate: s] / 86400 + 0.5); [NSColor.systemRedColor setFill]; NSRectFill(NSMakeRect(gutter + col * cw, y, cw, 1.5)); [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(gutter + col * cw - 4, y - 3.5, 8, 8)] fill]; }
	}
}
- (NSDate *)dateAtPoint: (NSPoint)p {
	NSRect b = self.bounds; NSDate *s = self.rangeStart;
	if (self.mode == CalMonth) { NSInteger rows = [self monthRows]; CGFloat hh = 37, cw = b.size.width / 7, rh = (b.size.height - hh) / rows; if (p.y < hh) return nil; NSInteger r = MIN(rows - 1, (NSInteger)((p.y - hh) / rh)), c = MIN(6, (NSInteger)(p.x / cw)); return [self dayAt: r * 7 + c from: s]; }
	if (self.mode == CalYear) { return nil; }
	int days = self.mode == CalDay ? 1 : 7; CGFloat gutter = 56, top = 66, cw = (b.size.width - gutter) / days; if (p.x < gutter || p.y < 44) return nil; NSInteger c = MIN(days - 1, (NSInteger)((p.x - gutter) / cw)); NSDate *d = [self dayAt: c from: s]; if (p.y < top) return d;
	CGFloat h = MIN(23.5, MAX(0, (p.y - top) / 48.0)); return [Cal() dateBySettingHour: (NSInteger)h minute: ((NSInteger)((h - floor(h)) * 2)) * 30 second: 0 ofDate: d options: 0];
}
- (void)mouseDown: (NSEvent *)ev {
	NSPoint p = [self convertPoint: ev.locationInWindow fromView: nil];
	for (NSArray *h in [_hits reverseObjectEnumerator]) if (NSPointInRect(p, [h[0] rectValue])) { if (ev.clickCount >= 2) [self.ctl edit: h[1] at: nil allDay: NO]; return; }
	NSDate *d = [self dateAtPoint: p]; if (self.mode == CalYear) { CGFloat mw = self.bounds.size.width / 4, mh = self.bounds.size.height / 3; NSInteger m = (NSInteger)(p.y / mh) * 4 + (NSInteger)(p.x / mw); NSDateComponents *dc = [NSDateComponents new]; dc.month = m; self.date = [Cal() dateByAddingComponents: dc toDate: self.rangeStart options: 0]; if (ev.clickCount >= 2) { self.mode = CalMonth; self.ctl.modes.selectedSegment = CalMonth; } [self.ctl refresh]; return; }
	if (!d) return; self.selected = d; [self setNeedsDisplay: YES];
	if (ev.clickCount >= 2) [self.ctl edit: nil at: d allDay: self.mode == CalMonth || [Cal() component: NSCalendarUnitHour fromDate: d] == 0 && [Cal() component: NSCalendarUnitMinute fromDate: d] == 0 && self.mode != CalMonth && (p.y < 66)];
}
- (void)scrollWheel: (NSEvent *)e { [super scrollWheel: e]; }
@end

#pragma mark Controller

@implementation CalController {
	NSPanel *_panel; CalEvent *_editing; NSDate *_newDate; BOOL _newAllDay; NSTextField *_fTitle, *_fLoc; NSButton *_fAll; NSDatePicker *_fStart, *_fEnd; NSPopUpButton *_fCal, *_fRep; NSTextView *_fNotes;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.store = [CalStore new]; [self.store load];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 171, 935, 598) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(640, 400); w.releasedWhenClosed = NO; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; [w setFrameAutosaveName: @"Calendar Window"]; self.window = w;
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 228, 598)]; side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow;
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 228, 540)]; ss.drawsBackground = NO; ss.hasVerticalScroller = YES; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSOutlineView *o = [[NSOutlineView alloc] initWithFrame: ss.bounds]; o.style = NSTableViewStyleSourceList; o.headerView = nil; o.backgroundColor = NSColor.clearColor;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [o addTableColumn: col]; o.outlineTableColumn = col; o.dataSource = self; o.delegate = self; ss.documentView = o; self.outline = o; [side addSubview: ss];
	CalView *v = [[CalView alloc] initWithFrame: NSMakeRect(200, 0, 800, 700)]; v.store = self.store; v.ctl = self; v.date = NSDate.date; v.selected = NSDate.date; v.mode = CalMonth; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.view = v;
	NSView *content = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 935, 598)]; content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [content addSubview: v]; v.frame = NSMakeRect(0, 0, 935, 598 - 100); v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.title_ = [NSTextField labelWithString: @""]; self.title_.attributedStringValue = [NSAttributedString new]; self.title_.frame = NSMakeRect(15, 598 - 96, 600, 38); self.title_.autoresizingMask = NSViewMinYMargin; [content addSubview: self.title_];
	NSSegmentedControl *nv = [NSSegmentedControl segmentedControlWithLabels: @[ @"", @"Today", @"" ] trackingMode: NSSegmentSwitchTrackingMomentary target: self action: @selector(navClicked:)]; [nv setImage: [NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: @"Previous"] forSegment: 0]; [nv setImage: [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: @"Next"] forSegment: 2]; [nv setWidth: 28 forSegment: 0]; [nv setWidth: 60 forSegment: 1]; [nv setWidth: 28 forSegment: 2]; nv.frame = NSMakeRect(935 - 130 - 10, 598 - 88, 130, 26); nv.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [content addSubview: nv];
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, 1000, 700)]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; [sp addSubview: side]; [sp addSubview: content]; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sp setPosition: 0 ofDividerAtIndex: 0]; self.split = sp; w.contentView = sp;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"CalToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	[o reloadData]; for (NSInteger i = 0; i < o.numberOfRows; i++) [o expandItem: [o itemAtRow: i]]; [self refresh]; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { if (!self.store) { self.store = [CalStore new]; [self.store load]; } [self.store importICS: f]; [self refresh]; return YES; }
- (void)refresh {
	NSDate *d = self.view.date; self.view.needsDisplay = YES;
	NSString *t = self.view.mode == CalYear ? Fmt(@"yyyy", d) : self.view.mode == CalDay ? Fmt(@"EEEE d MMMM yyyy", d) : Fmt(@"MMMM yyyy", d); { NSArray *pp = [t componentsSeparatedByString: @" "]; NSMutableAttributedString *as = [[NSMutableAttributedString alloc] initWithString: t attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 28 weight: NSFontWeightRegular] }]; if (pp.count > 1) [as addAttribute: NSFontAttributeName value: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] range: NSMakeRange(0, [(NSString *)pp[0] length])]; else [as addAttribute: NSFontAttributeName value: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] range: NSMakeRange(0, t.length)]; self.title_.attributedStringValue = as; } [self.outline reloadData]; for (NSInteger i = 0; i < self.outline.numberOfRows; i++) [self.outline expandItem: [self.outline itemAtRow: i]];
}
#pragma mark sidebar (a header "On My Mac" and the calendars)
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)i { return i ? (i == self ? (NSInteger)self.store.calendars.count : 0) : 1; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)k ofItem: (id)i { return i ? self.store.calendars[k] : self; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)i { return i == self; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (id)i { return i == self; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)i { return i != self; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)i {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)]; NSTextField *t = [NSTextField labelWithString: @""]; t.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: t]; v.textField = t;
	if (i == self) { t.stringValue = @"On My Mac"; t.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; t.textColor = NSColor.secondaryLabelColor; [NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; return v; }
	CalCalendar *cal = i; NSButton *cb = [NSButton checkboxWithTitle: @"" target: self action: @selector(toggleCalendar:)]; cb.state = cal.shown ? NSControlStateValueOn : NSControlStateValueOff; cb.bezelColor = cal.color; cb.contentTintColor = cal.color; cb.tag = (NSInteger)[self.store.calendars indexOfObject: cal]; cb.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: cb];
	t.stringValue = cal.title; [NSLayoutConstraint activateConstraints: @[ [cb.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 0], [cb.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [t.leadingAnchor constraintEqualToAnchor: cb.trailingAnchor constant: 0], [t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; return v;
}
- (void)toggleCalendar: (NSButton *)b { CalCalendar *c = self.store.calendars[b.tag]; c.shown = b.state == NSControlStateValueOn; NSString *ip = [c.path stringByAppendingString: @"/Info.plist"]; NSMutableDictionary *d = [[NSDictionary dictionaryWithContentsOfFile: ip] mutableCopy] ?: [NSMutableDictionary dictionary]; d[@"Hidden"] = @(!c.shown); [d writeToFile: ip atomically: YES]; self.view.needsDisplay = YES; }
#pragma mark actions
- (void)setMode: (NSSegmentedControl *)s { self.view.mode = (CalMode)s.selectedSegment; [self refresh]; }
- (void)viewMode: (NSMenuItem *)m { self.modes.selectedSegment = m.tag; [self setMode: self.modes]; }
- (void)step: (NSInteger)k { NSDateComponents *dc = [NSDateComponents new]; switch (self.view.mode) { case CalDay: dc.day = k; break; case CalWeek: dc.day = 7 * k; break; case CalMonth: dc.month = k; break; default: dc.year = k; } self.view.date = [Cal() dateByAddingComponents: dc toDate: self.view.date options: 0]; [self refresh]; }
- (void)prev: (id)s { [self step: -1]; }
- (void)next: (id)s { [self step: 1]; }
- (void)today: (id)s { self.view.date = NSDate.date; self.view.selected = NSDate.date; [self refresh]; }
- (void)toggleSidebar: (id)s { [self.split setPosition: [self.split isSubviewCollapsed: self.split.subviews[0]] ? 228 : 0 ofDividerAtIndex: 0]; }
- (void)newEvent: (id)s { NSDate *d = self.view.selected ?: NSDate.date; d = [Cal() dateBySettingHour: [Cal() component: NSCalendarUnitHour fromDate: NSDate.date] + 1 minute: 0 second: 0 ofDate: d options: 0]; [self edit: nil at: d allDay: NO]; }
- (void)deleteSelected: (id)s { if (_editing) { [self.store deleteEvent: _editing]; [self refresh]; [_panel orderOut: nil]; } }
- (void)search: (NSSearchField *)f { self.view.query = f.stringValue; self.view.needsDisplay = YES; }
- (void)goToDate: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"Go to Date"; NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)]; t.placeholderString = @"yyyy-MM-dd"; a.accessoryView = t; [a addButtonWithTitle: @"Go"]; [a addButtonWithTitle: @"Cancel"]; if ([a runModal] == NSAlertFirstButtonReturn) { NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyy-MM-dd"; NSDate *d = [f dateFromString: t.stringValue]; if (d) { self.view.date = d; self.view.selected = d; [self refresh]; } } }
- (void)importFile: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedContentTypes = @[ [UTType typeWithFilenameExtension: @"ics"] ]; if ([p runModal] == NSModalResponseOK) { [self.store importICS: p.URL.path]; [self refresh]; } }
- (void)exportFile: (id)s { NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = @"Calendar.ics"; if ([p runModal] != NSModalResponseOK) return; NSMutableString *r = [NSMutableString stringWithString: @"BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Apple Inc.//macOS 26.7.2//EN\r\n"]; for (CalCalendar *c in self.store.calendars) for (CalEvent *e in c.events) { NSString *x = WriteICS(e); NSRange a = [x rangeOfString: @"BEGIN:VEVENT"], z = [x rangeOfString: @"END:VEVENT\r\n"]; [r appendString: [x substringWithRange: NSMakeRange(a.location, NSMaxRange(z) - a.location)]]; } [r appendString: @"END:VCALENDAR\r\n"]; [r writeToURL: p.URL atomically: YES encoding: NSUTF8StringEncoding error: nil]; }
#pragma mark event editor
- (void)edit: (CalEvent *)e at: (NSDate *)d allDay: (BOOL)ad {
	_editing = e; if (!_panel) {
		_panel = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 360, 400) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow backing: NSBackingStoreBuffered defer: NO]; _panel.releasedWhenClosed = NO; NSView *c = _panel.contentView; CGFloat y = 360;
		_fTitle = [NSTextField textFieldWithString: @""]; _fTitle.placeholderString = @"New Event"; _fTitle.frame = NSMakeRect(16, y, 328, 24); [c addSubview: _fTitle]; y -= 32;
		_fLoc = [NSTextField textFieldWithString: @""]; _fLoc.placeholderString = @"Add Location"; _fLoc.frame = NSMakeRect(16, y, 328, 24); [c addSubview: _fLoc]; y -= 34;
		_fAll = [NSButton checkboxWithTitle: @"All-day" target: nil action: nil]; _fAll.frame = NSMakeRect(16, y, 120, 20); [c addSubview: _fAll]; y -= 32;
		_fStart = [[NSDatePicker alloc] initWithFrame: NSMakeRect(16, y, 328, 24)]; _fStart.datePickerStyle = NSDatePickerStyleTextFieldAndStepper; _fStart.datePickerElements = NSDatePickerElementFlagYearMonthDay | NSDatePickerElementFlagHourMinute; [c addSubview: _fStart]; y -= 30;
		_fEnd = [[NSDatePicker alloc] initWithFrame: NSMakeRect(16, y, 328, 24)]; _fEnd.datePickerStyle = NSDatePickerStyleTextFieldAndStepper; _fEnd.datePickerElements = _fStart.datePickerElements; [c addSubview: _fEnd]; y -= 34;
		_fRep = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(16, y, 160, 24) pullsDown: NO]; [_fRep addItemsWithTitles: @[ @"Never", @"Every Day", @"Every Week", @"Every Month", @"Every Year" ]]; [c addSubview: _fRep];
		_fCal = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(184, y, 160, 24) pullsDown: NO]; [c addSubview: _fCal]; y -= 38;
		NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(16, 52, 328, y - 52 + 28)]; sc.hasVerticalScroller = YES; sc.borderType = NSBezelBorder; _fNotes = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 310, 100)]; _fNotes.font = [NSFont systemFontOfSize: 12]; sc.documentView = _fNotes; [c addSubview: sc];
		NSButton *ok = [NSButton buttonWithTitle: @"OK" target: self action: @selector(editOK:)]; ok.keyEquivalent = @"\r"; ok.frame = NSMakeRect(270, 12, 74, 28); [c addSubview: ok]; NSButton *del = [NSButton buttonWithTitle: @"Delete" target: self action: @selector(deleteSelected:)]; del.frame = NSMakeRect(16, 12, 80, 28); [c addSubview: del]; NSButton *cn = [NSButton buttonWithTitle: @"Cancel" target: _panel action: @selector(orderOut:)]; cn.frame = NSMakeRect(188, 12, 80, 28); [c addSubview: cn];
	}
	[_fCal removeAllItems]; for (CalCalendar *c in self.store.calendars) [_fCal addItemWithTitle: c.title];
	if (e) { _fTitle.stringValue = e.summary ?: @""; _fLoc.stringValue = e.location ?: @""; _fAll.state = e.allDay; _fStart.dateValue = e.start; _fEnd.dateValue = e.end; _fNotes.string = e.notes ?: @""; [_fCal selectItemAtIndex: [self.store.calendars indexOfObject: e.calendar]];
		NSString *fr = [[e.rrule componentsSeparatedByString: @";"].firstObject stringByReplacingOccurrencesOfString: @"FREQ=" withString: @""]; [_fRep selectItemAtIndex: [@[ @"", @"DAILY", @"WEEKLY", @"MONTHLY", @"YEARLY" ] indexOfObject: fr ?: @""] == NSNotFound ? 0 : [@[ @"", @"DAILY", @"WEEKLY", @"MONTHLY", @"YEARLY" ] indexOfObject: fr ?: @""]]; }
	else { _fTitle.stringValue = @""; _fLoc.stringValue = @""; _fAll.state = ad; _fStart.dateValue = d; _fEnd.dateValue = [d dateByAddingTimeInterval: 3600]; _fNotes.string = @""; [_fRep selectItemAtIndex: 0]; }
	_panel.title = e ? @"Edit Event" : @"New Event"; [_panel center]; [_panel makeKeyAndOrderFront: nil];
}
- (void)editOK: (id)s {
	CalEvent *e = _editing ?: [CalEvent new]; if (!_editing) { e.uid = NSUUID.UUID.UUIDString; e.extra = [NSMutableArray array]; }
	e.summary = _fTitle.stringValue.length ? _fTitle.stringValue : @"New Event"; e.location = _fLoc.stringValue; e.notes = _fNotes.string; e.allDay = _fAll.state == NSControlStateValueOn; e.start = _fStart.dateValue; e.end = [_fEnd.dateValue compare: e.start] == NSOrderedAscending ? [e.start dateByAddingTimeInterval: 3600] : _fEnd.dateValue;
	if (e.allDay) { e.start = [Cal() startOfDayForDate: e.start]; e.end = [Cal() startOfDayForDate: [e.end dateByAddingTimeInterval: [Cal() isDate: e.start inSameDayAsDate: e.end] ? 86400 : 0]]; }
	NSInteger r = _fRep.indexOfSelectedItem; e.rrule = r ? [@"FREQ=" stringByAppendingString: @[ @"", @"DAILY", @"WEEKLY", @"MONTHLY", @"YEARLY" ][r]] : nil;
	CalCalendar *to = self.store.calendars[MAX(0, _fCal.indexOfSelectedItem)]; if (_editing && e.calendar != to) [self.store deleteEvent: e]; e.calendar = to; [self.store saveEvent: e]; [_panel orderOut: nil]; [self refresh];
}
#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", @"inbox", @"new", NSToolbarFlexibleSpaceItemIdentifier, @"modes", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"sidebar"]) { it.image = [NSImage imageWithSystemSymbolName: @"calendar" accessibilityDescription: @"Show Calendar List"]; it.target = self; it.action = @selector(toggleSidebar:); it.label = @"Calendars"; }
	else if ([i isEqual: @"new"]) { it.image = [NSImage imageWithSystemSymbolName: @"plus" accessibilityDescription: @"New Event"]; it.target = self; it.action = @selector(newEvent:); it.label = @"New Event"; }
	else if ([i isEqual: @"modes"]) { NSSegmentedControl *m = [NSSegmentedControl segmentedControlWithLabels: @[ @"Day", @"Week", @"Month", @"Year" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(setMode:)]; m.selectedSegment = CalMonth; self.modes = m; it.view = m; it.label = @"View"; }
	else if ([i isEqual: @"inbox"]) { it.image = [NSImage imageWithSystemSymbolName: @"tray" accessibilityDescription: @"Show Notifications"]; it.label = @"Notifications"; }
	else if ([i isEqual: @"search"]) { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 180, 28)]; sf.placeholderString = @"Search"; sf.target = self; sf.action = @selector(search:); [sf.widthAnchor constraintEqualToConstant: 140].active = YES; it.view = sf; it.label = @"Search"; }
	return it;
}
- (void)navClicked: (NSSegmentedControl *)m { switch (m.selectedSegment) { case 0: [self prev: nil]; break; case 1: [self today: nil]; break; default: [self next: nil]; } }
@end

#pragma mark self test (CI)

static int SelfTest(void) {
	int bad = 0; setenv("CAL_DIR", [NSTemporaryDirectory() stringByAppendingPathComponent: NSUUID.UUID.UUIDString].UTF8String, 1);
	NSString *ics = @"BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VEVENT\r\nUID:a1\r\nDTSTART:20261216T090000Z\r\nDTEND:20261216T100000Z\r\nSUMMARY:Stand\\, up\r\nRRULE:FREQ=DAILY;COUNT=3\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:a2\r\nDTSTART;VALUE=DATE:20261224\r\nSUMMARY:Holiday\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n";
	NSArray *ev = ParseICS(ics); if (ev.count != 2) { puts("FAIL parse count"); bad++; }
	CalEvent *a = ev.firstObject; if (![a.summary isEqual: @"Stand, up"]) { puts("FAIL escape"); bad++; }
	NSDate *lo = ParseICSDate(@"20261216T000000Z", NULL), *hi = ParseICSDate(@"20261230T000000Z", NULL); if (Occurrences(a, lo, hi).count != 3) { puts("FAIL COUNT rule"); bad++; }
	if (!((CalEvent *)ev[1]).allDay || [((CalEvent *)ev[1]).end timeIntervalSinceDate: ((CalEvent *)ev[1]).start] != 86400) { puts("FAIL all-day"); bad++; }
	NSArray *back = ParseICS(WriteICS(a)); if (back.count != 1 || ![((CalEvent *)back[0]).rrule isEqual: a.rrule] || ![((CalEvent *)back[0]).start isEqual: a.start]) { puts("FAIL round trip"); bad++; }
	CalStore *s = [CalStore new]; [s load]; if (s.calendars.count != 2) { puts("FAIL store init"); bad++; } a.calendar = s.calendars[0]; [s saveEvent: a]; CalStore *s2 = [CalStore new]; [s2 load]; if (((CalCalendar *)s2.calendars[0]).events.count != 1) { puts("FAIL store reload"); bad++; }
	puts(bad ? "selftest FAILED" : "selftest ok"); return bad ? 1 : 0;
}

#pragma mark main

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) return SelfTest();
		NSApplication *app = [NSApplication sharedApplication]; CalController *c = [CalController new]; app.delegate = c; [app setActivationPolicy: NSApplicationActivationPolicyRegular];
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Calendar");
		Add(a, @"About Calendar", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); Add(a, @"Accounts…", nil, @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Add Account…", nil, @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Calendar", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Calendar", @selector(terminate:), @"q", 0); Add(a, @"Quit and Keep Windows", @selector(terminate:), @"q", NSEventModifierFlagCommand | NSEventModifierFlagOption);
		NSMenu *f = Top(bar, @"File"); Add(f, @"New Event or Reminder", @selector(newEvent:), @"n", 0).target = c; NSMenu *nc = [[NSMenu alloc] initWithTitle: @"New Calendar"]; [nc addItemWithTitle: @"On My Mac" action: nil keyEquivalent: @""]; [f addItemWithTitle: @"New Calendar" action: nil keyEquivalent: @""].submenu = nc; Add(f, @"New Calendar Group", nil, @"n", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(f, @"New Calendar Subscription…", nil, @"s", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(f, @"New Holiday Calendar…", nil, @"", 0); [f addItem: NSMenuItem.separatorItem];
		Add(f, @"Import…", @selector(importFile:), @"", 0).target = c; NSMenu *ex = [[NSMenu alloc] initWithTitle: @"Export"]; NSMenuItem *x1 = [ex addItemWithTitle: @"Export…" action: @selector(exportFile:) keyEquivalent: @""]; x1.target = c; [ex addItemWithTitle: @"Calendar Archive…" action: nil keyEquivalent: @""]; [f addItemWithTitle: @"Export" action: nil keyEquivalent: @""].submenu = ex; Add(f, @"Close", @selector(performClose:), @"w", 0); Add(f, @"Close All", @selector(performClose:), @"w", NSEventModifierFlagCommand | NSEventModifierFlagOption); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Print…", @selector(print:), @"p", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Delete", @selector(delete:), @"", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *v = Top(bar, @"View"); [v addItemWithTitle: @"Show Tab Bar" action: nil keyEquivalent: @""]; [v addItem: NSMenuItem.separatorItem]; NSArray *vm = @[ @"Day", @"Week", @"Month", @"Year" ]; for (int i = 0; i < 4; i++) { NSMenuItem *it = Add(v, [@"By " stringByAppendingString: vm[i]], @selector(viewMode:), [NSString stringWithFormat: @"%d", i + 1], 0); it.target = c; it.tag = i; }
		[v addItem: NSMenuItem.separatorItem]; Add(v, @"Next", @selector(next:), @"\uF703", 0).target = c; Add(v, @"Previous", @selector(prev:), @"\uF702", 0).target = c; [v addItem: NSMenuItem.separatorItem]; Add(v, @"Go to Today", @selector(today:), @"t", 0).target = c; Add(v, @"Go to Date…", @selector(goToDate:), @"t", NSEventModifierFlagCommand | NSEventModifierFlagShift).target = c; [v addItem: NSMenuItem.separatorItem];
		Add(v, @"Show Calendar List", @selector(toggleSidebar:), @"", 0).target = c; Add(v, @"Show Notifications", nil, @"", 0); [v addItem: NSMenuItem.separatorItem]; Add(v, @"Show All-Day Events", nil, @"", 0); Add(v, @"Show Declined Events", nil, @"", 0); Add(v, @"Show Completed Reminders", nil, @"", 0); Add(v, @"Show Travel Time", nil, @"", 0); [v addItem: NSMenuItem.separatorItem]; Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Calendar Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
