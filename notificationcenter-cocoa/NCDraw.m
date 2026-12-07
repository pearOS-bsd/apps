#import "NCDraw.h"

static BOOL gDark = YES;
void NCSetDarkAppearance(BOOL dark) { gDark = dark; }
/* the ink of a widget: light on the dark glass of the dark appearance, dark on the light glass of the light one */
static BOOL gLight = YES;       /* light ink: on the dark card / glass of Dark, and on the glass of the monochrome style in both appearances (the Mac's mono glass has white ink in Light too over this wallpaper) */
static NSColor *White(CGFloat a) { return [NSColor colorWithWhite: gLight ? 1 : 0.05 alpha: gLight ? a : MIN(1, a + 0.1)]; }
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
		Text([NSString stringWithFormat: @"%ld", (long)d], cx, cy, 1, 11 * s, today ? NSFontWeightBold : NSFontWeightSemibold, today ? (color ? [NSColor colorWithWhite: 1 alpha: 1] : [NSColor colorWithWhite: gLight ? 0.12 : 0.95 alpha: 1]) : White(weekend ? 0.5 : 0.88));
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

/* The dark variant of an application icon.  macOS 26 icons have one (Icon Composer layers: a dark tile with the glyph on it; the Photos widget of the Dark appearance shows it, measured on the Mac VM).  The layered renderer is Apple's and not here, so the variant is made from the light picture: the white tile becomes the dark one (a vertical gradient 40 -> 22 with a faint light rim), the petals keep their colours, the white centre turns black. */
static NSImage *NCDarkVariant(NSImage *src, CGFloat pts)
{
	int n = 256; CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, n, n, 8, n * 4, cs, kCGImageAlphaPremultipliedLast); CGColorSpaceRelease(cs); if (!c) return nil;
	Class GC = NSClassFromString(@"NSGraphicsContext"); id gc = NC_MSG(id, CGContextRef, BOOL)(GC, sel_registerName("graphicsContextWithCGContext:flipped:"), c, NO); [NSGraphicsContext saveGraphicsState]; NC_MSG(void, id)(GC, sel_registerName("setCurrentContext:"), gc);
	[src drawInRect: NSMakeRect(0, 0, n, n) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: NO hints: nil]; [NSGraphicsContext restoreGraphicsState];
	uint8_t *px = CGBitmapContextGetData(c); if (!px) { CGContextRelease(c); return nil; }
	for (int y = 0; y < n; y++) for (int x = 0; x < n; x++) {
		uint8_t *p = px + ((size_t)y * n + x) * 4; double a = p[3] / 255.0; if (a <= 0) continue;
		double r = p[0] / 255.0 / a, g = p[1] / 255.0 / a, b = p[2] / 255.0 / a, m = fmin(r, fmin(g, b)), t = (double)y / n;       /* y counts from the bottom: t 0 = bottom edge */
		double w = (m - 0.80) / 0.17; w = w < 0 ? 0 : w > 1 ? 1 : w; w = w * w * (3 - 2 * w);                 /* 1 = the neutral white of the tile or of the centre */
		double dx = (x + 0.5) / n - 0.5, dy = (y + 0.5) / n - 0.5, hole = hypot(dx, dy) < 0.075 ? 1 : 0;      /* the centre of the flower */
		double bg = (22 + 18 * t) / 255.0; if (hole) bg = 0;
		double edge = fmin(1, fmax(0, (a < 0.99 ? 0 : 1)));
		double o[3] = { r * (1 - w) + bg * w, g * (1 - w) + bg * w, b * (1 - w) + bg * w };
		for (int k = 0; k < 3; k++) { double v = o[k]; if (a >= 0.99 && w > 0.9 && !hole) v += 0.0 * edge; p[k] = (uint8_t)lround(fmin(1, fmax(0, v)) * a * 255); }
	}
	CGImageRef im = CGBitmapContextCreateImage(c); CGContextRelease(c); if (!im) return nil;
	NSImage *out = [[NSImage alloc] initWithCGImage: im size: NSMakeSize(pts, pts)]; CGImageRelease(im); return out;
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
		if (ic && gDark) { static NSImage *dk; if (!dk) dk = NCDarkVariant(ic, 64); if (dk) ic = dk; }
		if (ic) {       /* the icon's squircle fills 78 % of its picture (the icon grid); the Mac's widget shows the squircle 63 points wide, so the picture is drawn 81 wide */
			NSRect big = NSInsetRect(tile, -8.5, -8.5); [ic drawInRect: big fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
			if (gDark) { [[NSColor colorWithWhite: 1 alpha: 0.13] setStroke]; NSBezierPath *rim = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(tile, 0.5, 0.5) xRadius: 14 yRadius: 14]; rim.lineWidth = 1; [rim stroke]; }      /* the dark variant's light rim */
		} else DrawPhotosGlyph(tile);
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

/* The tint and the rim of a widget in the monochrome style, over the glass (measured on the Mac VM 26.7.2 over the wallpaper without the widgets: Light adds about 12 levels to every channel, Dark turns (46, 92, 141) into (16, 44, 78); a one pixel rim lighter than the fill: Light (98, 149, 198), Dark (82, 114, 150)).  The glass of the window server under it is the "clear" variant with the blur.
 * The tint is a layer with a background colour in the window (NCHost.m, paintTint); drawn into the widget's view (NC_OVERLAY=draw) the glass under it turned bright in Dark. */
static void TintRGBA(double *r, double *g, double *b, double *a)
{
	*r = gDark ? 0 : 127; *g = gDark ? 0 : 185; *b = gDark ? 25 : 255; *a = gDark ? 0.85 : 0.2;
	FILE *f = fopen("/tmp/nc-ov", "r"); if (f) { double q[4]; if (fscanf(f, "%lf %lf %lf %lf", &q[0], &q[1], &q[2], &q[3]) == 4) { *r = q[0]; *g = q[1]; *b = q[2]; *a = q[3]; } fclose(f); }       /* test aid: /tmp/nc-ov "r g b a" (0..255, alpha 0..1) replaces the fill */
}
CGColorRef NCGlassTintColor(void)
{
	double r, g, b, a; TintRGBA(&r, &g, &b, &a);
	CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB); CGFloat v[4] = { r / 255, g / 255, b / 255, a }; CGColorRef c = CGColorCreate(cs, v); CGColorSpaceRelease(cs); return c;
}
void NCStrokeGlassRim(NSRect card, CGFloat radius)
{
	if (access("/tmp/nc-norim", F_OK) == 0) return;       /* test aid */
	if (gDark && access("/tmp/nc-rimdark", F_OK) != 0) return;       /* Dark: a stroke in the widget's view made the window server's glass turn bright (seen with the tint above the glass: interior (47, 95, 139) -> (78, 112, 148)); Light is not affected.  /tmp/nc-rimdark brings it back for a test */
	[(gDark ? [NSColor colorWithSRGBRed: 130 / 255.0 green: 160 / 255.0 blue: 200 / 255.0 alpha: 0.58] : [NSColor colorWithSRGBRed: 170 / 255.0 green: 215 / 255.0 blue: 1 alpha: 0.4]) setStroke];
	NSBezierPath *r = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(card, 0.5, 0.5) xRadius: radius - 0.5 yRadius: radius - 0.5]; r.lineWidth = 1; [r stroke];
}
void NCFillGlassTint(NSRect card, CGFloat radius)       /* the drawn variant: fill and rim in the widget's own view */
{
	if (access("/tmp/nc-notint", F_OK) == 0) return;
	double r, g, b, a; TintRGBA(&r, &g, &b, &a); [[NSColor colorWithSRGBRed: r / 255 green: g / 255 blue: b / 255 alpha: a] setFill]; [[NSBezierPath bezierPathWithRoundedRect: card xRadius: radius yRadius: radius] fill];
	NCStrokeGlassRim(card, radius);
}

void NCDrawWidget(NCKind *info, NSString *extension, NCSize size, NSRect card, BOOL color, NSDate *now)
{
	NSString *d = info.drawer; gLight = gDark || !color;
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
