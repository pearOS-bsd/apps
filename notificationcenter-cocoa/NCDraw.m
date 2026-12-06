#import "NCDraw.h"

static BOOL gDark = YES;
void NCSetDarkAppearance(BOOL dark) { gDark = dark; }
/* the ink of a widget: light on the dark glass of the dark appearance, dark on the light glass of the light one */
static NSColor *White(CGFloat a) { return [NSColor colorWithWhite: gDark ? 1 : 0.05 alpha: gDark ? a : MIN(1, a + 0.1)]; }
static NSColor *Red(void) { return [NSColor colorWithSRGBRed: 1.0 green: 0.27 blue: 0.23 alpha: 1]; }
static NSDictionary *Attr(CGFloat size, NSFontWeight w, NSColor *c) { return @{ NSFontAttributeName: [NSFont systemFontOfSize: size weight: w], NSForegroundColorAttributeName: c }; }
/* text with its centre (or left / right end) at a point */
static void Text(NSString *s, CGFloat x, CGFloat cy, int align, CGFloat size, NSFontWeight w, NSColor *c)
{
	NSDictionary *at = Attr(size, w, c); NSSize d = [s sizeWithAttributes: at]; CGFloat left = align == 0 ? x : align == 1 ? x - d.width / 2 : x - d.width;
	[s drawAtPoint: NSMakePoint(left, cy - d.height / 2) withAttributes: at];
}
static void Lines(NSArray *lines, NSRect r, CGFloat size, NSFontWeight w, NSColor *c)
{
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: size weight: w], NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: ps };
	NSString *t = [lines componentsJoinedByString: @"\n"]; NSRect tb = [t boundingRectWithSize: r.size options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
	[t drawWithRect: NSMakeRect(NSMinX(r), NSMidY(r) - NSHeight(tb) / 2, NSWidth(r), NSHeight(tb)) options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
}

NSString *NCLocalCity(void)
{
	NSString *n = [[NSTimeZone localTimeZone] name]; NSString *last = [[n componentsSeparatedByString: @"/"] lastObject] ?: n; return [last stringByReplacingOccurrencesOfString: @"_" withString: @" "];
}

/* ---- Calendar: Month (the layout measured on the Mac, 164 x 164 card at scale 1) and Date */
static void DrawMonthGrid(NSRect r, CGFloat s, NSDate *now, BOOL color)
{
	NSCalendar *cal = [NSCalendar currentCalendar]; NSInteger first = (NSInteger)cal.firstWeekday;      /* the region's first weekday (AppleFirstWeekday), 1 = Sunday */
	NSDateComponents *c = [cal components: NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay fromDate: now]; NSDateComponents *f = [[NSDateComponents alloc] init]; f.year = c.year; f.month = c.month; f.day = 1;
	NSDate *firstDay = [cal dateFromComponents: f]; NSInteger days = (NSInteger)[cal rangeOfUnit: NSCalendarUnitDay inUnit: NSCalendarUnitMonth forDate: firstDay].length;
	NSInteger lead = (([cal component: NSCalendarUnitWeekday fromDate: firstDay] - first) + 7) % 7;
	NSDateFormatter *df = [[NSDateFormatter alloc] init]; df.dateFormat = @"LLLL"; NSString *month = [df stringFromDate: now].uppercaseString; NSArray *letters = [df veryShortStandaloneWeekdaySymbols];
	Text(month, NSMinX(r) + 17 * s, NSMinY(r) + 23.5 * s, 0, 10.5 * s, NSFontWeightSemibold, color ? Red() : White(0.8));
	for (NSInteger i = 0; i < 7; i++) {
		NSInteger wd = (first - 1 + i) % 7; BOOL weekend = wd == 0 || wd == 6; NSString *l = wd < (NSInteger)letters.count ? letters[wd] : @"";
		Text(l, NSMinX(r) + (21 + 19.75 * i) * s, NSMinY(r) + 41.7 * s, 1, 10 * s, NSFontWeightSemibold, White(weekend ? 0.5 : 0.8));
	}
	for (NSInteger d = 1; d <= days; d++) {
		NSInteger idx = lead + d - 1, col = idx % 7, row = idx / 7; NSInteger wd = (first - 1 + col) % 7; BOOL weekend = wd == 0 || wd == 6, today = d == c.day;
		CGFloat cx = NSMinX(r) + (21 + 19.75 * col) * s, cy = NSMinY(r) + (61.3 + 19.2 * row) * s;
		if (today) { [(color ? Red() : White(0.7)) setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(cx - 9 * s, cy - 9 * s, 18 * s, 18 * s)] fill]; }
		Text([NSString stringWithFormat: @"%ld", (long)d], cx, cy, 1, 11 * s, today ? NSFontWeightBold : NSFontWeightSemibold, today ? (color ? [NSColor colorWithWhite: 1 alpha: 1] : [NSColor colorWithWhite: gDark ? 0.12 : 0.95 alpha: 1]) : White(weekend ? 0.5 : 0.88));
	}
}
static void DrawDateBlock(NSRect r, CGFloat s, NSDate *now, BOOL color)
{
	NSDateFormatter *df = [[NSDateFormatter alloc] init]; df.dateFormat = @"EEEE"; NSString *wd = [df stringFromDate: now].uppercaseString; df.dateFormat = @"d"; NSString *day = [df stringFromDate: now];
	Text(wd, NSMinX(r) + 17 * s, NSMinY(r) + 26 * s, 0, 11 * s, NSFontWeightSemibold, color ? Red() : White(0.8));
	Text(day, NSMinX(r) + 15 * s, NSMinY(r) + 88 * s, 0, 66 * s, NSFontWeightLight, White(0.95));
}

/* ---- World Clock */
static void DrawFace(NSPoint c, CGFloat rad, NSDate *date, NSTimeZone *tz, BOOL color)
{
	[White(0.12) setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x - rad, c.y - rad, 2 * rad, 2 * rad)] fill];
	for (int i = 0; i < 12; i++) {
		double a = i * M_PI / 6; BOOL major = i % 3 == 0; double r0 = rad * (major ? 0.80 : 0.86), r1 = rad * 0.93; NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = rad * (major ? 0.045 : 0.03);
		[p moveToPoint: NSMakePoint(c.x + r0 * sin(a), c.y - r0 * cos(a))]; [p lineToPoint: NSMakePoint(c.x + r1 * sin(a), c.y - r1 * cos(a))]; [White(major ? 0.85 : 0.4) setStroke]; [p stroke];
	}
	NSCalendar *cal = [[NSCalendar currentCalendar] copy]; cal.timeZone = tz; NSDateComponents *t = [cal components: NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond fromDate: date];
	double m = t.minute + t.second / 60.0, h = (t.hour % 12) + m / 60.0, ah = h / 12 * 2 * M_PI, am = m / 60 * 2 * M_PI;
	void (^hand)(double, double, CGFloat, NSColor *) = ^(double a, double len, CGFloat wd, NSColor *col) { NSBezierPath *p = [NSBezierPath bezierPath]; p.lineWidth = wd; [p setLineCapStyle: 1]; [p moveToPoint: c]; [p lineToPoint: NSMakePoint(c.x + len * sin(a), c.y - len * cos(a))]; [col setStroke]; [p stroke]; };
	hand(ah, rad * 0.50, rad * 0.075, White(0.95)); hand(am, rad * 0.78, rad * 0.05, White(0.95));
	[(color ? [NSColor colorWithSRGBRed: 1 green: 0.62 blue: 0.04 alpha: 1] : White(0.95)) setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x - rad * 0.06, c.y - rad * 0.06, rad * 0.12, rad * 0.12)] fill];
}
static NSString *DayAndOffset(NSTimeZone *tz, NSDate *now)
{
	NSTimeZone *local = [NSTimeZone localTimeZone]; double hrs = ([tz secondsFromGMTForDate: now] - [local secondsFromGMTForDate: now]) / 3600.0;
	NSCalendar *a = [[NSCalendar currentCalendar] copy], *b = [a copy]; a.timeZone = tz; b.timeZone = local; NSInteger da = [a component: NSCalendarUnitDay fromDate: now], db = [b component: NSCalendarUnitDay fromDate: now];
	NSString *day = da == db ? @"Today" : ((da > db && !(db == 1 && da > 27)) || (da == 1 && db > 27)) ? @"Tomorrow" : @"Yesterday";
	NSString *off = hrs == floor(hrs) ? [NSString stringWithFormat: @"%+.0fHRS", hrs] : [NSString stringWithFormat: @"%+.1fHRS", hrs];
	return [NSString stringWithFormat: @"%@, %@", day, off];
}
static void DrawWorldClock(NSRect r, NCSize size, NSDate *now, BOOL color)
{
	NSTimeZone *local = [NSTimeZone localTimeZone]; NSMutableArray *zones = [NSMutableArray arrayWithObject: @[ NCLocalCity(), local ]];
	NSArray *others = @[ @[ @"New York", @"America/New_York" ], @[ @"London", @"Europe/London" ], @[ @"Tokyo", @"Asia/Tokyo" ], @[ @"Sydney", @"Australia/Sydney" ], @[ @"Paris", @"Europe/Paris" ] ];
	for (NSArray *o in others) { if (zones.count >= (size == NCSizeSmall ? 1u : 4u)) break; if ([o[0] isEqual: NCLocalCity()]) continue; NSTimeZone *z = [NSTimeZone timeZoneWithName: o[1]]; if (z) [zones addObject: @[ o[0], z ]]; }
	if (size == NCSizeSmall) {
		NSArray *z = zones[0]; DrawFace(NSMakePoint(NSMidX(r), NSMinY(r) + 62), 50, now, z[1], color); Text(z[0], NSMinX(r) + 14, NSMaxY(r) - 36, 0, 12, NSFontWeightSemibold, White(0.95)); Text(DayAndOffset(z[1], now), NSMinX(r) + 14, NSMaxY(r) - 20, 0, 9.5, NSFontWeightMedium, White(0.55));
		return;
	}
	CGFloat colw = NSWidth(r) / zones.count;
	for (NSUInteger i = 0; i < zones.count; i++) {
		NSArray *z = zones[i]; CGFloat cx = NSMinX(r) + colw * (i + 0.5); DrawFace(NSMakePoint(cx, NSMinY(r) + 58), MIN(colw / 2 - 8, 42), now, z[1], color);
		Text(z[0], cx, NSMaxY(r) - 36, 1, 11, NSFontWeightSemibold, White(0.95)); Text(DayAndOffset(z[1], now), cx, NSMaxY(r) - 21, 1, 9, NSFontWeightMedium, White(0.55));
	}
}

/* ---- the placeholders: the Mac's own wording for what it shows when it has nothing to show */
static void DrawPhotosGlyph(NSRect tile)
{
	[White(0.14) setFill]; [[NSBezierPath bezierPathWithRoundedRect: tile xRadius: 15 yRadius: 15] fill];
	NSPoint c = NSMakePoint(NSMidX(tile), NSMidY(tile)); CGFloat pr = NSWidth(tile) * 0.17, pd = NSWidth(tile) * 0.19;
	for (int i = 0; i < 8; i++) { double a = i * M_PI / 4; [White(0.26) setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(c.x + pd * sin(a) - pr, c.y - pd * cos(a) - pr, 2 * pr, 2 * pr)] fill]; }
}
static void DrawPlaceholder(NSRect card, NSString *drawer, NSString *extension, BOOL color)
{
	if ([drawer isEqual: @"weather"]) { Lines(@[ @"Location", @"Access", @"Needed" ], card, 15, NSFontWeightSemibold, color ? [NSColor colorWithWhite: 1 alpha: 0.72] : White(0.45)); return; }	/* measured on the Mac: the text is light on the blue card in both appearances */
	if ([drawer isEqual: @"photos"]) {
		CGFloat cx = NSMidX(card), top = NSMinY(card); NSRect tile = NSMakeRect(cx - 32, top + 34 * NSHeight(card) / 164.0, 64, 64);
		NSImage *ic = color ? [[NSWorkspace sharedWorkspace] iconForFile: @"/System/Applications/Photos.app"] : nil;	/* colour style: the application's own icon, as the Mac's widget shows it */
		if (ic) { [ic drawInRect: tile fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; } else DrawPhotosGlyph(tile);
		Text(@"Photos will appear here when they are", cx, top + 109 * NSHeight(card) / 164.0, 1, 11, NSFontWeightSemibold, White(0.5)); Text(@"finished processing", cx, top + 122 * NSHeight(card) / 164.0, 1, 11, NSFontWeightSemibold, White(0.5)); return;
	}
	NSString *name = [[extension componentsSeparatedByString: @"."] objectAtIndex: MIN(2, [extension componentsSeparatedByString: @"."].count - 1)]; Lines(@[ name.length ? name : @"Widget" ], card, 15, NSFontWeightSemibold, White(0.45));
}

/* The card of a widget in the colour style (the Mac's "Full colour": the widget's own container background, an opaque fill; measured on the Mac VM 26.7.2, 1280x800, Calendar and Photos white in Light, 46 grey and black in Dark, Weather the same blue gradient in both).  The monochrome style is the glass under the card. */
void NCFillCard(NCKind *info, NSRect card, CGFloat radius)
{
	NSString *d = info.drawer; NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: card xRadius: radius yRadius: radius];
	if ([d isEqual: @"weather"]) {
		static const double st[6][4] = { { 0, 51, 138, 178 }, { 0.2, 53, 137, 176 }, { 0.39, 56, 135, 175 }, { 0.57, 62, 136, 175 }, { 0.76, 74, 143, 179 }, { 1, 90, 152, 184 } };	/* the Mac's gradient, top to bottom */
		[NSGraphicsContext saveGraphicsState]; [p addClip];
		for (CGFloat y = NSMinY(card); y < NSMaxY(card); y++) {
			double t = (y + 0.5 - NSMinY(card)) / NSHeight(card); int k = 0; while (k < 4 && t > st[k + 1][0]) k++;
			double u = (t - st[k][0]) / (st[k + 1][0] - st[k][0]); if (u < 0) u = 0; if (u > 1) u = 1;
			[[NSColor colorWithSRGBRed: (st[k][1] + u * (st[k + 1][1] - st[k][1])) / 255 green: (st[k][2] + u * (st[k + 1][2] - st[k][2])) / 255 blue: (st[k][3] + u * (st[k + 1][3] - st[k][3])) / 255 alpha: 1] setFill]; NSRectFill(NSMakeRect(NSMinX(card), y, NSWidth(card), 1));
		}
		[NSGraphicsContext restoreGraphicsState];
	} else {
		BOOL photos = [d isEqual: @"photos"]; [(gDark ? [NSColor colorWithSRGBRed: photos ? 0 : 46/255.0 green: photos ? 0 : 46/255.0 blue: photos ? 0 : 46/255.0 alpha: 1] : [NSColor whiteColor]) setFill]; [p fill];
	}
	[[NSColor colorWithWhite: 1 alpha: gDark ? 0.14 : 0.35] setStroke]; NSBezierPath *r = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(card, 0.5, 0.5) xRadius: radius - 0.5 yRadius: radius - 0.5]; r.lineWidth = 1; [r stroke];
}

void NCDrawWidget(NCKind *info, NSString *extension, NCSize size, NSRect card, BOOL color, NSDate *now)
{
	NSString *d = info.drawer;
	if ([d isEqual: @"month"]) {
		if (size == NCSizeMedium) { DrawDateBlock(NSMakeRect(NSMinX(card), NSMinY(card), 164, 164), 1, now, color); DrawMonthGrid(NSMakeRect(NSMaxX(card) - 164, NSMinY(card), 164, 164), 1, now, color); }
		else DrawMonthGrid(card, MIN(NSWidth(card), NSHeight(card)) / 164.0, now, color);
	}
	else if ([d isEqual: @"date"]) {
		if (size == NCSizeMedium) { DrawDateBlock(NSMakeRect(NSMinX(card), NSMinY(card), 164, 164), 1, now, color); DrawMonthGrid(NSMakeRect(NSMaxX(card) - 164, NSMinY(card), 164, 164), 1, now, color); }
		else DrawDateBlock(card, NSWidth(card) / 164.0, now, color);
	}
	else if ([d isEqual: @"clock"]) DrawWorldClock(card, size, now, color);
	else DrawPlaceholder(card, d, extension, color);
}
BOOL NCIsDark(void) { return gDark; }
