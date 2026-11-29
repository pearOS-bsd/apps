#import "CCStatusBar.h"
#import "CCSkyLight.h"
#import "CCDraw.h"
#import "CCExtras.h"
#import "../dock-cocoa/DockWindow.h"
#import "../dock-cocoa/SkyLightAPI.h"
#import <CoreText/CoreText.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <QuartzCore/QuartzCore.h>

#import "CCSymbols.h"
#import "CCControls.h"
#import "CCPlatform.h"
#include <unistd.h>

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
static NSString *clockText(void)
{
	NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"EEE MMM d  HH:mm";
	NSString *t = [f stringFromDate: [NSDate date]];
	if (!t.length) { char b[64]; time_t now = time(NULL); struct tm tm; localtime_r(&now, &tm); strftime(b, sizeof b, "%a %b %e  %H:%M", &tm); t = [NSString stringWithUTF8String: b] ?: @""; t = [t stringByReplacingOccurrencesOfString: @"   " withString: @"  "]; }          /* pearOS: NSDateFormatter gives nil when ICU's data is missing */
	return t;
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
	CGColorRef col = CGColorCreateGenericGray(ink, alpha);
	NSDictionary *a = @{ (id)kCTFontAttributeName: (__bridge id)clockFont(), (id)kCTForegroundColorAttributeName: (__bridge id)col };
	CTLineRef l = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)[[NSAttributedString alloc] initWithString: clockText() attributes: a]);
	CGColorRelease(col); return l;
}
static CGFloat itemWidth(int item)
{
	if (item != ItemClock) return item == ItemControl ? 42 : 38;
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
static id grey(CGFloat w, CGFloat a) { Class C = NSClassFromString(@"NSColor"); return C ? ((id (*)(id, SEL, double, double))objc_msgSend)(C, sel_registerName("colorWithWhite:alpha:"), w, a) : nil; }
static CGImageRef render(int item, CGSize s)
{
	double wifiPt = 14.5, wifiW = 0.3, wifiSec = 0.25;
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGContextRef c = CGBitmapContextCreate(NULL, s.width, s.height, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);
	BOOL dark = themeIsDark(); CGFloat ink = dark ? 1 : 0, alpha = dark ? 0.9 : 0.85;
	if (item == ItemClock) {	/* NSString drawAtPoint (8, 8) of AppKit: measured, the baseline is 1 + the descent above that point */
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
static CGRect itemFrame(int item)
{
	CGFloat right = 1280 + CCDX();
	for (int i = ItemClock; i > item; i--) right -= itemWidth(i);
	return CGRectMake(right - itemWidth(item), 0, itemWidth(item), 30);
}

@implementation CCStatusBar
{ DockWindow *wins[3]; CALayer *layers[3]; CGRect frames[3]; DockWindow *plusWin; CCExtras *extras; }
- (CGRect)controlItemFrame { return itemFrame(ItemControl); }
- (CCExtras *)extras { return extras; }
- (void)refresh
{
	for (int i = 0; i < 3; i++) {
		if (!layers[i]) continue;
		CGRect f = itemFrame(i);
		if (!CGRectEqualToRect(f, frames[i])) {	/* the clock's width follows its text: a window of the new size (NSStatusBarWindow reshapes; this one is made again) */
			const SkyLightAPI *sl = SkyLightLoad(); if (sl && sl->ReleaseWindow && wins[i]) sl->ReleaseWindow(sl->MainConnectionID(), wins[i].windowID);
			wins[i] = nil; layers[i] = nil; [self makeItem: i]; if (!layers[i]) continue;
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
- (void)start
{
	[[NSNotificationCenter defaultCenter] addObserver: self selector: @selector(editModeChanged:) name: @"CCEditModeChanged" object: nil];
	const SkyLightAPI *sl = SkyLightLoad(); const CCSkyLight *cc = CCSkyLightLoad();
	if (!sl) return;
	for (int i = 0; i < 3; i++) [self makeItem: i];
	if (ccp_is_freebsd()) { FILE *pf = fopen("/tmp/.pearos-cc-statusbar", "w"); if (pf) { fprintf(pf, "%d\n", (int)getpid()); fclose(pf); } }	/* pearOS: SystemUIServer (apps/topbar) hides its own status items while this process draws them */
	extras = [[CCExtras alloc] initWithAnchorX: itemFrame(ItemControl).origin.x]; [extras sync];
	[self refresh];
	[NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { (void)t; static BOOL last = YES; static int n; BOOL d = themeIsDark(); [extras sync]; if (d != last || ++n >= 10) { last = d; n = 0; [self refresh]; last = d; } }];       /* the clock every 10 s, the theme at once */
}
@end
