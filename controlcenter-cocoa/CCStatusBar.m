#import "CCStatusBar.h"
#import "CCSkyLight.h"
#import "CCDraw.h"
#import "CCExtras.h"
#import "../dock-cocoa/DockWindow.h"
#import "../dock-cocoa/SkyLightAPI.h"
#import <CoreText/CoreText.h>
#import <objc/message.h>
#ifdef __arm64__	/* arm64 has no _stret entry: structures come back through objc_msgSend (the CI runner builds for arm64) */
#define objc_msgSend_stret objc_msgSend
#endif
#import <dlfcn.h>
#import <QuartzCore/QuartzCore.h>

#import "CCSymbols.h"
#import "CCControls.h"
#import "CCPlatform.h"
#include <unistd.h>
#include <pwd.h>

/* The menu-bar items of the real ControlCenter (macOS 26.7.2, Mac VM 1280 x 800, read with layer-dump + sbdump in the real process and fitted pixel by pixel against
 * its screenshot, Solarium docs/TOPBAR.md): three NSStatusItems, right to left Clock, BentoBox-0 (the Control Center icon) and WiFi, each an NSStatusBarWindow of
 * height 30 whose content view sits at (8, 4) with height 22; the window titles are the items' autosave names; priorities (the sort key of the status bar)
 * 0x7ffffff5, 0x7fffffe1 and 1000.  Drawn content (window coordinates, origin bottom left, ink = white alpha 0.9 in the dark menu bar):
 *   Clock: "EEE MMM d  HH:mm" (two spaces) in the monospaced-digit system font, 13 pt regular, at (8, 8); width = text + 26 (137 for "Sat Nov 28  17:18")
 *   BentoBox-0: the symbol switch.2, 14 pt medium, scale medium (18 x 16), at (12, 7); width 42
 *   WiFi: wifi / wifi.exclamationmark (no network), 14.5 pt semibold, scale medium, the bars at 0.25 (palette), at (9, 7); width 38 (best fit rms 6.5, max 73: the glyph of the real one differs a little, not found yet) */
enum { ItemWiFi, ItemControl, ItemClock };
static const uint32_t kKeys[3] = { 1000, 0x7fffffe1, 0x7ffffff5 };
static NSString *const kTitles[3] = { @"WiFi", @"BentoBox-0", @"Clock" };

static BOOL themeIsDark(void) { return CCDarkTheme(); }       /* cached: every query is a round trip to the window server */
/* The colour of the menu bar's text follows the picture under the bar, NOT the appearance (measured on the Mac VM, macOS 26.7.2, real ControlCenter and real menus, uniform grey desktop
 * pictures of luma 40..250, Light and Dark appearance: the same in both; white text up to an average luma of 193 under the bar, black from 195: docs/development/MENUBAR.md).  The left side
 * (the application's menus) and this right side use ONE rule: SkyLight/server/sls_menubar.c wants_light_ink on pearOS (the window server), which this Mach-O program cannot call.
 * pearOS: the Dock, which draws the wallpaper, writes ~/Library/Caches/com.wsbsd.wallpaper/grid.plist with "barluma", the average the window server takes (apps/dock-cocoa/DockWallpaper.m,
 * which also says why the file goes to several homes: the same candidates, in the same order, are read here).  On a Mac, and while there is no grid, the appearance decides. */
static NSDictionary *wallpaperGrid(void)
{
	NSString *user = NSUserName(); NSMutableArray *homes = [NSMutableArray arrayWithObject: NSHomeDirectory() ?: @""];
	struct passwd *pw = getpwuid(getuid()); if (pw && pw->pw_dir) [homes addObject: @(pw->pw_dir)]; if (user.length) [homes addObject: [@"/Users" stringByAppendingPathComponent: user]];
	for (NSString *h in homes) { if (h.length < 2) continue; NSDictionary *g = [NSDictionary dictionaryWithContentsOfFile: [h stringByAppendingPathComponent: @"Library/Caches/com.wsbsd.wallpaper/grid.plist"]]; if (g) return g; }
	return nil;
}
static BOOL barWantsLightText(void)
{
	static BOOL last; static time_t at; time_t now = time(NULL);
	if (now == at) return last;
	at = now; last = themeIsDark();
	if (!ccp_is_freebsd()) return last;
	NSDictionary *g = wallpaperGrid(); if (!g) return last;
	NSNumber *bl = g[@"barluma"]; if ([bl isKindOfClass: [NSNumber class]] && bl.doubleValue >= 0) return last = bl.doubleValue < 194;
	int w = [g[@"w"] intValue], h = [g[@"h"] intValue]; NSData *rgb = g[@"rgb"];       /* a grid of the GNUstep Finder / an older Dock: the rows under the bar, same rule */
	if (w <= 0 || h <= 0 || ![rgb isKindOfClass: [NSData class]] || rgb.length < (NSUInteger)w * h * 3) return last;
	static CGRect (*bounds)(uint32_t); static uint32_t (*mainDisplay)(void);
	if (!bounds) { bounds = dlsym(RTLD_DEFAULT, "CGDisplayBounds"); mainDisplay = dlsym(RTLD_DEFAULT, "CGMainDisplayID"); }
	double screen = bounds && mainDisplay ? bounds(mainDisplay()).size.height : 800; if (screen <= 0) screen = 800;
	int rows = MIN(h, MAX(1, (int)ceil(30.0 / screen * h))); const uint8_t *p = rgb.bytes; double sum = 0;
	for (int i = 0; i < rows * w; i++) sum += 0.2126 * p[3 * i] + 0.7152 * p[3 * i + 1] + 0.0722 * p[3 * i + 2];
	return last = sum / (rows * w) < 194;
}
/* The clock follows the settings of the Mac (Control Center > Clock in System Settings; Date & Time > 24-hour time).  Read on the Mac VM from the real ControlCenter with a date
 * format logger injected (research/cc-trace/fmtlog.m, clockmatrix.sh): it reads the domain com.apple.menuextra.clock (ShowSeconds, ShowAMPM, ShowDayOfWeek, ShowDate 0 when space
 * allows / 1 always / 2 never, IsAnalog, FlashDateSeparators) and follows a change at once; it formats the date and the time apart and joins them with two spaces:
 *   default "EEE MMM d" + "HH:mm" (140 wide)   ShowSeconds "HH:mm:ss" (160)   no day of the week "MMM d" (114)   date never "ccc" + time (90)
 *   12-hour time (AppleICUForce12HourTime) "h:mm a" (162), without ShowAMPM "h:mm"   IsAnalog: a clock face, 44 wide.
 * A change of the global time settings is taken when AppleTimePreferencesChangedNotification comes (what System Settings posts); here they are read at every tick. */
typedef struct { BOOL analog, seconds, ampm, dow, flash; int date; BOOL f12, f24; } ClockPrefs;
static BOOL prefBool(CFStringRef key, CFStringRef app, BOOL dflt) { Boolean ok = false; Boolean v = CFPreferencesGetAppBooleanValue(key, app, &ok); return ok ? (BOOL)v : dflt; }
static ClockPrefs clockPrefs(void)
{
	CFStringRef D = CFSTR("com.apple.menuextra.clock");
	CFPreferencesAppSynchronize(D); CFPreferencesAppSynchronize(kCFPreferencesAnyApplication);
	ClockPrefs p; Boolean ok = false; CFIndex d = CFPreferencesGetAppIntegerValue(CFSTR("ShowDate"), D, &ok);
	p.date = ok ? (int)d : 0; p.analog = prefBool(CFSTR("IsAnalog"), D, NO); p.seconds = prefBool(CFSTR("ShowSeconds"), D, NO); p.ampm = prefBool(CFSTR("ShowAMPM"), D, YES);
	p.dow = prefBool(CFSTR("ShowDayOfWeek"), D, YES); p.flash = prefBool(CFSTR("FlashDateSeparators"), D, NO);
	p.f12 = prefBool(CFSTR("AppleICUForce12HourTime"), kCFPreferencesAnyApplication, NO); p.f24 = prefBool(CFSTR("AppleICUForce24HourTime"), kCFPreferencesAnyApplication, NO);
	return p;
}
static NSString *fromTemplate(NSString *tpl, NSString *fallback) { NSString *f = [NSDateFormatter dateFormatFromTemplate: tpl options: 0 locale: [NSLocale currentLocale]]; return f.length ? f : fallback; }
/* the format of the time: the locale's (template j), or 24-hour (H) / 12-hour (h + a) when the user forced one; without ShowAMPM the a and the space before it go */
static NSString *timeFormat(ClockPrefs p)
{
	NSString *s = p.seconds ? @"ss" : @"";
	NSString *f = p.f24 ? fromTemplate([@"Hmm" stringByAppendingString: s], p.seconds ? @"HH:mm:ss" : @"HH:mm") : p.f12 ? fromTemplate([NSString stringWithFormat: @"hmm%@a", s], p.seconds ? @"h:mm:ss a" : @"h:mm a")
		: fromTemplate([@"jmm" stringByAppendingString: s], p.seconds ? @"HH:mm:ss" : @"HH:mm");
	if (!p.ampm) {
		NSMutableString *m = [f mutableCopy]; NSRange r;
		while ((r = [m rangeOfString: @"a"]).location != NSNotFound) {
			NSUInteger a = r.location, b = NSMaxRange(r);
			while (a > 0 && ([m characterAtIndex: a - 1] == ' ' || [m characterAtIndex: a - 1] == 0x202f || [m characterAtIndex: a - 1] == 0xa0)) a--;
			while (b < m.length && ([m characterAtIndex: b] == ' ' || [m characterAtIndex: b] == 0x202f || [m characterAtIndex: b] == 0xa0) && a == r.location) b++;
			[m deleteCharactersInRange: NSMakeRange(a, b - a)];
		}
		f = m;
	}
	return f;
}
static NSString *dateFormat(ClockPrefs p)      /* the formats the real one sets (literal, not from a template: the template EEEMMMd gives "EEE, MMM d") */
{
	if (p.date == 2) return p.dow ? @"ccc" : nil;
	return p.dow ? @"EEE MMM d" : @"MMM d";
}
static NSString *formatNow(NSString *fmt)
{
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = fmt; NSString *t = [f stringFromDate: [NSDate date]];
	if (t.length) return t;
	/* pearOS: NSDateFormatter gives nil when ICU's data is missing: the fields of the pattern one by one (a run of one letter is one field; quoted text and other characters stay) */
	time_t now = time(NULL); struct tm tm; localtime_r(&now, &tm);
	NSMutableString *out = [NSMutableString string]; NSUInteger i = 0, n = fmt.length;
	while (i < n) {
		unichar ch = [fmt characterAtIndex: i]; NSUInteger j = i; while (j < n && [fmt characterAtIndex: j] == ch) j++; NSUInteger k = j - i; char b[32] = "";
		if (ch == '\'') { NSUInteger e = j; while (e < n && [fmt characterAtIndex: e] != '\'') e++; if (e > j) [out appendString: [fmt substringWithRange: NSMakeRange(j, e - j)]]; i = e < n ? e + 1 : n; continue; }
		switch (ch) {
		case 'E': case 'c': strftime(b, sizeof b, "%a", &tm); break;
		case 'M': case 'L': if (k >= 3) strftime(b, sizeof b, "%b", &tm); else snprintf(b, sizeof b, k == 2 ? "%02d" : "%d", tm.tm_mon + 1); break;
		case 'd': snprintf(b, sizeof b, k == 2 ? "%02d" : "%d", tm.tm_mday); break;
		case 'H': snprintf(b, sizeof b, k == 2 ? "%02d" : "%d", tm.tm_hour); break;
		case 'h': snprintf(b, sizeof b, k == 2 ? "%02d" : "%d", tm.tm_hour % 12 ? tm.tm_hour % 12 : 12); break;
		case 'm': snprintf(b, sizeof b, "%02d", tm.tm_min); break;
		case 's': snprintf(b, sizeof b, "%02d", tm.tm_sec); break;
		case 'a': strftime(b, sizeof b, "%p", &tm); break;
		case 'y': snprintf(b, sizeof b, k == 2 ? "%02d" : "%d", k == 2 ? (tm.tm_year + 1900) % 100 : tm.tm_year + 1900); break;
		default: for (NSUInteger q = i; q < j; q++) [out appendFormat: @"%C", [fmt characterAtIndex: q]]; i = j; continue;
		}
		[out appendString: @(b)]; i = j;
	}
	return out;
}
static NSString *clockText(void)
{
	ClockPrefs p = clockPrefs();
	NSString *df = dateFormat(p), *tt = formatNow(timeFormat(p)), *dd = df ? [formatNow(df) stringByReplacingOccurrencesOfString: @"  " withString: @" "] : nil;
	return dd.length ? [NSString stringWithFormat: p.date == 2 ? @"%@ %@" : @"%@  %@", dd, tt] : tt;      /* the day alone is one space from the time, a date two (widths of the real one: 90 and 140) */
}
/* the monospaced-digit system font (what NSFont monospacedDigitSystemFontOfSize: gives: the system font with monospaced numbers), 13 pt regular */
static CTFontRef clockFont(void)
{
	static CTFontRef f; if (f) return f;
	CTFontRef base = CTFontCreateUIFontForLanguage(kCTFontUIFontSystem, 13, NULL);
	NSDictionary *feat = @{ (id)kCTFontFeatureTypeIdentifierKey: @(kNumberSpacingType), (id)kCTFontFeatureSelectorIdentifierKey: @(kMonospacedNumbersSelector) };
	CTFontDescriptorRef d = CTFontDescriptorCreateWithAttributes((__bridge CFDictionaryRef)@{ (id)kCTFontFeatureSettingsAttribute: @[ feat ] });
	f = CTFontCreateCopyWithAttributes(base, 13, NULL, d); CFRelease(d); CFRelease(base);
	return f;
}
static CTLineRef clockLine(CGFloat ink, CGFloat alpha)
{
	CGColorRef col = CGColorCreateGenericGray(ink, alpha), clear = CGColorCreateGenericGray(ink, 0);
	NSDictionary *a = @{ (id)kCTFontAttributeName: (__bridge id)clockFont(), (id)kCTForegroundColorAttributeName: (__bridge id)col };
	NSMutableAttributedString *s = [[NSMutableAttributedString alloc] initWithString: clockText() attributes: a];
	if (clockPrefs().flash && (time(NULL) & 1)) {             /* FlashDateSeparators: the colons of the time blink with the seconds (drawn clear: the width stays) */
		NSString *t = s.string; for (NSUInteger i = 0; i < t.length; i++) if ([t characterAtIndex: i] == ':') [s addAttribute: (id)kCTForegroundColorAttributeName value: (__bridge id)clear range: NSMakeRange(i, 1)];
	}
	CTLineRef l = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)s);
	CGColorRelease(col); CGColorRelease(clear); return l;
}
/* IsAnalog: a clock face 44 wide, fitted with CoreGraphics to the real one (research/cc-trace/anafit.m against the face at 01:04, rms 5 of 255 left: the shape of the hands): from
 * the top left a ring around (17, 15) of radius 8.375 and 1.3 wide, the hands from (17.25, 14.75), the minute hand 5.5 long, the hour hand 3.5, both 1 wide; the ink 0.85 where
 * the text has 0.9 */
static void drawAnalog(CGContextRef c, CGFloat ink, CGFloat alpha, CGFloat h)
{
	time_t now = time(NULL); struct tm tm; localtime_r(&now, &tm);
	CGFloat cx = 17, cy = h - 15, px = 17.25, py = h - 14.75, ma = tm.tm_min / 60.0 * 2 * M_PI, ha = ((tm.tm_hour % 12) + tm.tm_min / 60.0) / 12.0 * 2 * M_PI;
	CGContextSaveGState(c); CGContextSetGrayStrokeColor(c, ink, alpha * 0.85 / 0.9);
	CGContextSetLineWidth(c, 1.3); CGContextStrokeEllipseInRect(c, CGRectMake(cx - 8.375, cy - 8.375, 16.75, 16.75));
	CGContextSetLineWidth(c, 1.0);
	CGContextMoveToPoint(c, px, py); CGContextAddLineToPoint(c, px + 5.5 * sin(ma), py + 5.5 * cos(ma));
	CGContextMoveToPoint(c, px, py); CGContextAddLineToPoint(c, px + 3.5 * sin(ha), py + 3.5 * cos(ha)); CGContextStrokePath(c);
	CGContextRestoreGState(c);
}
/* AppKit makes the window of a status item 16 points wider than its length (8 on each side; pearOS lab, NSSceneHostingStatusItem windows 156/58/54 for lengths 140/42/38):
 * the lengths are the Mac's window widths less that */
#define kItemPad 16
static CGFloat itemWidth(int item)
{
	if (item != ItemClock) return item == ItemControl ? 42 : 38;
	if (clockPrefs().analog) return 44;
	CTLineRef l = clockLine(1, 1); CGFloat w = CTLineGetTypographicBounds(l, NULL, NULL, NULL); CFRelease(l); return ceil(w) + 26;
}
static BOOL haveNetwork(void) { static BOOL v; static time_t at; time_t now = time(NULL); if (now != at) { at = now; v = CCWiFiConnected(); } return v; }       /* the Mac VM has no Wi-Fi: wifi.exclamationmark, as the real one shows */
/* an SF Symbol drawn by AppKit's NSImage (loaded at run time: this program does not link AppKit), with a point size, weight, medium scale and palette colours */
static BOOL drawSymbol(CGContextRef c, NSString *name, CGFloat pt, CGFloat weight, NSArray *palette, CGPoint o, CGFloat fraction)
{
	static BOOL loaded; if (!loaded) { loaded = YES; dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY); }
	Class NSImage_ = NSClassFromString(@"NSImage"), Cfg = NSClassFromString(@"NSImageSymbolConfiguration"), GC = NSClassFromString(@"NSGraphicsContext"); if (!NSImage_ || !Cfg || !GC) return NO;
	id img = ((id (*)(id, SEL, id, id))objc_msgSend)(NSImage_, sel_registerName("imageWithSystemSymbolName:accessibilityDescription:"), name, nil); if (!img) return NO;
	id cfg = ((id (*)(id, SEL, double, double, long))objc_msgSend)(Cfg, sel_registerName("configurationWithPointSize:weight:scale:"), pt, weight, 2L);
	if (palette) cfg = ((id (*)(id, SEL, id))objc_msgSend)(cfg, sel_registerName("configurationByApplyingConfiguration:"), ((id (*)(id, SEL, id))objc_msgSend)(Cfg, sel_registerName("configurationWithPaletteColors:"), palette));
	img = ((id (*)(id, SEL, id))objc_msgSend)(img, sel_registerName("imageWithSymbolConfiguration:"), cfg); if (!img) return NO;
	id g = ((id (*)(id, SEL, CGContextRef, BOOL))objc_msgSend)(GC, sel_registerName("graphicsContextWithCGContext:flipped:"), c, NO);
	((void (*)(id, SEL))objc_msgSend)(GC, sel_registerName("saveGraphicsState")); ((void (*)(id, SEL, id))objc_msgSend)(GC, sel_registerName("setCurrentContext:"), g);
	((void (*)(id, SEL, CGPoint, CGRect, long, double))objc_msgSend)(img, sel_registerName("drawAtPoint:fromRect:operation:fraction:"), o, CGRectZero, 2L /* source over */, fraction);
	((void (*)(id, SEL))objc_msgSend)(GC, sel_registerName("restoreGraphicsState"));
	return YES;
}
static BOOL symbolsAvailable(void)
{
	CGImageRef g = CCSymbolImage(@"switch.2", 14, 255, 1); if (g) return YES;	/* CoreUI's catalog (not released: the cache of CCSymbolImage) */
	dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY);
	Class I = NSClassFromString(@"NSImage");
	return I && ((id (*)(id, SEL, id, id))objc_msgSend)(I, sel_registerName("imageWithSystemSymbolName:accessibilityDescription:"), @"switch.2", nil) != nil;
}
static id grey(CGFloat w, CGFloat a) { Class C = NSClassFromString(@"NSColor"); return C ? ((id (*)(id, SEL, double, double))objc_msgSend)(C, sel_registerName("colorWithWhite:alpha:"), w, a) : nil; }
static CGImageRef render(int item, CGSize s)
{
	double wifiPt = 14.5, wifiW = 0.3, wifiSec = 0.25;
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGContextRef c = CGBitmapContextCreate(NULL, s.width, s.height, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
	BOOL dark = barWantsLightText(); CGFloat ink = dark ? 1 : 0, alpha = dark ? 0.9 : 0.85;
	if (item == ItemClock && clockPrefs().analog) drawAnalog(c, ink, alpha, s.height);
	else if (item == ItemClock) {	/* NSString drawAtPoint (8, 8) of AppKit: measured, the baseline is 1 + the descent above that point */
		CTLineRef l = clockLine(ink, alpha); CGContextSetTextPosition(c, 8, 9 + CTFontGetDescent(clockFont())); CTLineDraw(l, c); CFRelease(l);
	} else {
		CGPoint o = item == ItemControl ? CGPointMake(12, 7) : CGPointMake(9, 7);
		if (item == ItemWiFi && getenv("CC_WIFI_FIT")) { double x, y, p, w2 = 0.3, a2 = 0.25; if (sscanf(getenv("CC_WIFI_FIT"), "%lf,%lf,%lf,%lf,%lf", &x, &y, &p, &w2, &a2) >= 3) { o = CGPointMake(x, y); wifiPt = p; wifiW = w2; wifiSec = a2; } }	/* measuring: origin and point size */
		NSString *name = item == ItemControl ? @"switch.2" : haveNetwork() ? @"wifi" : @"wifi.exclamationmark";
		NSArray *pal = item == ItemControl ? @[ grey(ink, 1) ] : @[ grey(ink, 1), grey(ink, wifiSec) ];
		if (!grey(ink, 1) || !drawSymbol(c, name, item == ItemControl ? 14 : wifiPt, item == ItemControl ? 0.23 /* NSFontWeightMedium */ : wifiW /* semibold */, pal, o, alpha)) {
			CGImageRef g = CCSymbolImage(name, 14, ink * 255, alpha); if (g) CGContextDrawImage(c, CGRectMake(o.x, o.y, CGImageGetWidth(g) / 2.0, CGImageGetHeight(g) / 2.0), g);       /* no AppKit: CoreUI's catalog */
		}
	}
	CGImageRef img = CGBitmapContextCreateImage(c); CGContextRelease(c); CGColorSpaceRelease(cs);
	return img;
}
static id gItems[3];	/* the NSStatusItems (the real one's kind: AppKit lays them out with the other applications' items that ControlCenter hosts); nil with CC_RAW_ITEMS */
static CGRect itemFrame(int item)
{
	if (gItems[item]) {		/* where AppKit put it: the frame of its NSStatusBarWindow, origin top left like the rest of this file */
		id w = [[gItems[item] valueForKey: @"button"] valueForKey: @"window"];
		if (w) {
			NSRect f = ((NSRect (*)(id, SEL))objc_msgSend_stret)(w, sel_registerName("frame"))	/* a 32-byte struct: returned through memory on x86_64 */;
			if (f.size.width > 0) return CGRectMake(f.origin.x, 0, f.size.width, 30);
		}
	}
	CGFloat right = 1280 + CCDX();
	for (int i = ItemClock; i > item; i--) right -= itemWidth(i);
	return CGRectMake(right - itemWidth(item), 0, itemWidth(item), 30);
}

@implementation CCStatusBar
{ DockWindow *wins[3]; CALayer *layers[3]; CGRect frames[3]; DockWindow *plusWin; CCExtras *extras; }
- (CGRect)controlItemFrame { return itemFrame(ItemControl); }
- (CGRect)wifiItemFrame { return layers[ItemWiFi] ? itemFrame(ItemWiFi) : CGRectZero; }
- (CGRect)clockItemFrame { return layers[ItemClock] ? itemFrame(ItemClock) : CGRectZero; }
- (CCExtras *)extras { return extras; }
- (void)refresh
{
	if (gItems[0]) {
		for (int i = 0; i < 3; i++) {
			if (!gItems[i] || !layers[i]) continue;
			CGFloat w = itemWidth(i) - kItemPad;
			if (((CGFloat (*)(id, SEL))objc_msgSend)(gItems[i], sel_registerName("length")) != w) ((void (*)(id, SEL, CGFloat))objc_msgSend)(gItems[i], sel_registerName("setLength:"), w);
			CGRect f = CGRectMake(0, 0, w, 30);
			/* AppKit composes a status item's layers by the appearance of its window (light: darkening, white would not show; dark: lightening): the appearance of the
			 * menu bar, which on the Mac follows the picture under it like the text's colour */
			Class A = NSClassFromString(@"NSAppearance"); id win = [[gItems[i] valueForKey: @"button"] valueForKey: @"window"];
			id look = A ? ((id (*)(id, SEL, id))objc_msgSend)(A, sel_registerName("appearanceNamed:"), barWantsLightText() ? @"NSAppearanceNameVibrantDark" : @"NSAppearanceNameVibrantLight") : nil;
			if (win && look) ((void (*)(id, SEL, id))objc_msgSend)(win, sel_registerName("setAppearance:"), look);
			[CATransaction begin]; [CATransaction setDisableActions: YES]; layers[i].frame = f;
			CGImageRef img = render(i, f.size); layers[i].contents = (__bridge id)img; CGImageRelease(img); [CATransaction commit];
		}
		[CATransaction flush];
		return;
	}
	for (int i = 0; i < 3; i++) {
		if (!layers[i]) continue;
		CGRect f = itemFrame(i);
		if (!CGRectEqualToRect(f, frames[i])) {	/* the clock's width follows its text, and the items to its left move: the window takes the new frame (SLSSetWindowShape, as NSStatusBarWindow
							 * reshapes; making the windows again left a CoreAnimation context behind at every change, and pearOS ran out of them after a few settings) */
			static CGError (*setShape)(int, uint32_t, float, float, CFTypeRef);
			if (!setShape) setShape = dlsym(RTLD_DEFAULT, "SLSSetWindowShape");
			const SkyLightAPI *sl = SkyLightLoad(); CFTypeRef region = NULL;
			if (setShape && sl && sl->NewRegionWithRect && wins[i] && sl->NewRegionWithRect(&f, &region) == 0 && region && setShape(sl->MainConnectionID(), wins[i].windowID, 0, 0, region) == 0) {
				CFRelease(region); frames[i] = f; [CATransaction begin]; [CATransaction setDisableActions: YES]; layers[i].frame = CGRectMake(0, 0, f.size.width, f.size.height); [CATransaction commit];
			} else {
				if (region) CFRelease(region);
				if (sl && sl->ReleaseWindow && wins[i]) sl->ReleaseWindow(sl->MainConnectionID(), wins[i].windowID);
				wins[i] = nil; layers[i] = nil; [self makeItem: i]; if (!layers[i]) continue;
			}
		}
		CGImageRef img = render(i, f.size); layers[i].contents = (__bridge id)img; CGImageRelease(img);
	}
	[CATransaction flush];
}
- (void)editModeChanged:(NSNotification *)n
{
	const SkyLightAPI *sl = SkyLightLoad(); const CCSkyLight *cc = CCSkyLightLoad(); if (!sl) return;
	if (![n.userInfo[@"editing"] boolValue]) { if (plusWin && sl->ReleaseWindow) sl->ReleaseWindow(sl->MainConnectionID(), plusWin.windowID); plusWin = nil; return; }
	/* the "+" button of the real edit mode: window 1046,0 48 x 30 (level 25), light rounded rectangle with a dark plus */
	CGRect f = CGRectMake(1046 + CCDX(), 0, 48, 30); plusWin = [[DockWindow alloc] initWithFrame: f level: 25 options: 0x10000]; if (!plusWin) return;
	CGContextRef c = CCBeginBitmap(f.size, CGPointZero); CCFillRRect(c, CGRectMake(4, 3, 40, 24), 7, 244); CCFillGrey(c, 40, 1); CGContextSetLineWidth(c, 1.6); CCGlyph(c, @"plus", CGPointMake(24, 15), 18);
	CALayer *l = [CALayer layer]; l.frame = CGRectMake(0, 0, f.size.width, f.size.height); CGImageRef img = CCEndBitmap(c); l.contents = (__bridge id)img; CGImageRelease(img); [plusWin setRootLayer: l];
	int cid = sl->MainConnectionID(); uint32_t wid = plusWin.windowID; CFTypeRef tx = sl->TransactionCreate(cid);
	if (tx) { sl->TransactionSetWindowLevel(tx, wid, 25); if (cc->RegisterSortedWindow) cc->RegisterSortedWindow(tx, wid, 0x7fffffc0, CFSTR("com.pearos.controlcenter.add"), 0x490, 2, 48, 0); sl->TransactionOrderWindow(tx, wid, 1, 0); sl->TransactionCommit(tx, 1); CFRelease(tx); }
}
- (void)makeItem:(int)i
{
	const SkyLightAPI *sl = SkyLightLoad(); const CCSkyLight *cc = CCSkyLightLoad();
	if (!sl) return;
	/* The items are SF Symbols (macdeps/framework-resources.sh brings them from the owner's Mac).  On a machine without them the Control Center item would be
	 * invisible: on pearOS SystemUIServer's strip, which has its own icons, then stays and only the clicks are taken here (as with CC_NO_STATUSBAR). */
	if (ccp_is_freebsd() && !symbolsAvailable()) { fprintf(stderr, "CC: no SF Symbols on this system: the menu bar stays SystemUIServer's\n"); return; }
		/* the Spotlight magnifier is Spotlight's own menu-bar item, not ControlCenter's */
		CGRect kf = itemFrame(i); frames[i] = kf;
		wins[i] = [[DockWindow alloc] initWithFrame: kf level: 25 options: 0x10000];
		if (!wins[i]) { NSLog(@"cc: window %d not created", i); return; }
		CALayer *l = [CALayer layer]; l.frame = CGRectMake(0, 0, kf.size.width, kf.size.height);
		l.contentsGravity = kCAGravityResize; layers[i] = l;
		[wins[i] setRootLayer: l];
		{	/* the CAContext calls of the real process (trace): layer, contents format, colour space, GPU registry id */
			id ctx = [wins[i] caContext];
			(void)((id (*)(id, SEL))objc_msgSend)(ctx, sel_registerName("layer"));
			((void (*)(id, SEL, id))objc_msgSend)(ctx, sel_registerName("setContentsFormat:"), @"RGBA8");
			CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
			((void (*)(id, SEL, CGColorSpaceRef))objc_msgSend)(ctx, sel_registerName("setColorSpace:"), srgb); CGColorSpaceRelease(srgb);
			uint64_t gpu = ((uint64_t (*)(id, SEL))objc_msgSend)(ctx, sel_registerName("GPURegistryID"));
			((void (*)(id, SEL, uint64_t))objc_msgSend)(ctx, sel_registerName("setGPURegistryID:"), gpu);
		}
		int cid = sl->MainConnectionID(); uint32_t wid = wins[i].windowID;
		if (cc->SetWindowClientPerceivedType) cc->SetWindowClientPerceivedType(cid, wid, 5);
		if (cc->SetWindowEventMask) cc->SetWindowEventMask(cid, wid, 0xee5cffde);
		if (cc->SetWindowTitle) cc->SetWindowTitle(cid, wid, (__bridge CFStringRef)kTitles[i]);
		CFTypeRef tx = sl->TransactionCreate(cid);
		if (tx) {
			uint64_t tags[1] = { 0 };
			if (cc->SetWindowTags) { cc->SetWindowTags(tx, wid, tags, 0x40, 0); cc->SetWindowTags(tx, wid, tags, 0x40, 1); }
			sl->TransactionSetWindowLevel(tx, wid, 25);
			if (cc->RegisterSortedWindow) cc->RegisterSortedWindow(tx, wid, kKeys[i], (__bridge CFStringRef)kTitles[i], i == ItemClock ? 0x590 : 0x490, i == ItemClock ? 0 : 2, (float)kf.size.width, 0);
			sl->TransactionOrderWindow(tx, wid, 1, 0);
			sl->TransactionCommit(tx, 1); CFRelease(tx);
		}
	}
/* The three items as NSStatusItems, as the real ControlCenter makes them: -[NSStatusBar _statusItemWithLength:withPriority:] with its priorities, the autosave names
 * (the window titles) and behaviors (240, 112, 34, read with sbdump); the drawing goes into a layer over the item's window */
- (BOOL)makeStatusItems
{
	Class B = NSClassFromString(@"NSStatusBar");
	id bar = B ? ((id (*)(id, SEL))objc_msgSend)(B, sel_registerName("systemStatusBar")) : nil;
	if (!bar || ![bar respondsToSelector: sel_registerName("_statusItemWithLength:withPriority:")]) return NO;
	static const NSUInteger behaviors[3] = { 34, 112, 240 };
	for (int i = ItemClock; i >= 0; i--) {		/* the clock first, like the real one */
		id it = ((id (*)(id, SEL, CGFloat, NSInteger))objc_msgSend)(bar, sel_registerName("_statusItemWithLength:withPriority:"), itemWidth(i) - kItemPad, (NSInteger)kKeys[i]);
		if (!it) return NO;
		gItems[i] = it;
		((void (*)(id, SEL, id))objc_msgSend)(it, sel_registerName("setAutosaveName:"), kTitles[i]);
		((void (*)(id, SEL, NSUInteger))objc_msgSend)(it, sel_registerName("setBehavior:"), behaviors[i]);
		id view = [[[it valueForKey: @"button"] valueForKey: @"window"] valueForKey: @"contentView"];
		if (!view) view = [it valueForKey: @"button"];
		((void (*)(id, SEL, BOOL))objc_msgSend)(view, sel_registerName("setWantsLayer:"), YES);
		CALayer *host = ((id (*)(id, SEL))objc_msgSend)(view, sel_registerName("layer"));
		CALayer *l = [CALayer layer]; l.anchorPoint = CGPointZero; l.frame = CGRectMake(0, 0, itemWidth(i), 30); l.contentsGravity = kCAGravityResize; l.zPosition = 10;
		[host addSublayer: l]; layers[i] = l;
		if (access("/tmp/cc_si_log", 0) == 0) { id w = [[it valueForKey: @"button"] valueForKey: @"window"]; fprintf(stderr, "CC: own item %d: %s window %s\n", i, object_getClassName(it), w ? object_getClassName(w) : "none"); }
	}
	return YES;
}
- (void)start
{
	[[NSNotificationCenter defaultCenter] addObserver: self selector: @selector(editModeChanged:) name: @"CCEditModeChanged" object: nil];
	const SkyLightAPI *sl = SkyLightLoad(); const CCSkyLight *cc = CCSkyLightLoad();
	if (!sl) return;
	/* The items are SF Symbols (macdeps/framework-resources.sh brings them from the owner's Mac).  On a machine without them the Control Center item would be
	 * invisible: on pearOS SystemUIServer's strip, which has its own icons, then stays and only the clicks are taken here (as with CC_NO_STATUSBAR). */
	if (ccp_is_freebsd() && !symbolsAvailable()) { fprintf(stderr, "CC: no SF Symbols on this system: the menu bar stays SystemUIServer's\n"); return; }
	if (!getenv("CC_RAW_ITEMS") && [self makeStatusItems]) ;
	else for (int i = 0; i < 3; i++) [self makeItem: i];
	if (ccp_is_freebsd()) { FILE *pf = fopen("/tmp/.pearos-cc-statusbar", "w"); if (pf) { fprintf(pf, "%d\n", (int)getpid()); fclose(pf); } }	/* pearOS: SystemUIServer (apps/topbar) hides its own status items while this process draws them */
	extras = [[CCExtras alloc] initWithAnchorX: itemFrame(ItemControl).origin.x]; [extras sync];
	[self refresh];
	[NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { (void)t; static BOOL last = YES; static NSString *shown; BOOL d = barWantsLightText(); [extras sync];
		ClockPrefs p = clockPrefs(); NSString *now = p.analog ? [NSString stringWithFormat: @"analog %ld", (long)(time(NULL) / 60)] : [NSString stringWithFormat: @"%@ %d", clockText(), p.flash ? (int)(time(NULL) & 1) : 0];
		if (d != last || ![now isEqual: shown]) { last = d; shown = now; [self refresh]; } }];       /* the clock when its text changes (a setting, a second, a minute), the theme at once */
	[[NSDistributedNotificationCenter defaultCenter] addObserverForName: @"AppleTimePreferencesChangedNotification" object: nil queue: [NSOperationQueue mainQueue] usingBlock: ^(NSNotification *n) { (void)n; [self refresh]; }];   /* the global time settings changed (System Settings) */
}
@end
