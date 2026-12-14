/* The banner of the volume and brightness keys, as ControlCenter of macOS 26.7.2 shows it (Mac VM, 1280 x 800; log of its "system-banners" category, window list, screenshots; docs/development/VOLUME-HUD.md):
 * a window of 352 x 149 at the top of the screen, level 2005, centred under the Control Center item of the menu bar; in it a glass card of 290 x 64 at (31, 40) with the name of what changes ("Speakers", "Display"),
 * and a slider with an icon at each end and 17 marks.  Each request restarts the fade timer with its msecUntilFade (BezelServices sends 4000 when the key goes down and 1000 when it comes up). */
#import "CCBanner.h"
#import "CCAudio.h"
#import "CCDraw.h"
#import "CCModuleWindow.h"
#import "CCPlatform.h"
#import "CCStatusBar.h"
#import "../dock-cocoa/DockWindow.h"
#import <QuartzCore/QuartzCore.h>
#include <dlfcn.h>

#define	BANNER_W	352
#define	BANNER_H	149
#define	BANNER_LEVEL	2005
#define	CARD		CGRectMake(31, 40, 290, 64)
#define	CARD_RADIUS	24
#define	FADE_SECONDS	0.55	/* ControlCenter's log: fadeOutStarted to "Actually faded out" */
#define	FADE_STEPS	16

/* OSDGraphic numbers, with the names ControlCenter itself prints for them (each one sent to it and read back from its log) */
enum { KindNone, KindVolume, KindBrightness, KindKeyboard };
static int
kindOf(long long image)
{
	switch (image) {
	case 3: case 4: case 5: case 16: case 17: case 21: case 22: case 23: return KindVolume;	/* discrete, mute on / off, digital mute on / off, mute / volume unsupported, continuous */
	case 1: case 2: case 7: case 8: return KindBrightness;
	case 11: case 13: case 25: case 27: return KindKeyboard;
	}
	return KindNone;	/* 12, 14, 26, 28 (keyboard, disabled), 29 (custom) and the rest: "Unsupported graphic type" on the Mac */
}
static BOOL mutedImage(long long image) { return image == 4 || image == 16; }

@interface CCBanner : NSObject <OSDUIHelperProtocol>
@end

@implementation CCBanner
{
	CCStatusBar *bar;
	id win;		/* CCModuleWindow, or DockWindow without AppKit */
	CALayer *content;
	NSTimer *timer, *fader;
	int step;
}

- (instancetype)initWithStatusBar:(CCStatusBar *)b { if ((self = [super init])) bar = b; return self; }

- (CGRect)windowFrame
{
	CGRect screen = [DockWindow mainDisplayBounds], item = [bar controlItemFrame];
	CGFloat mid = item.size.width > 0 ? CGRectGetMidX(item) : CGRectGetMidX(screen);
	CGFloat x = MAX(0, MIN(screen.size.width - BANNER_W, mid - BANNER_W / 2));
	return CGRectMake(floor(x), 0, BANNER_W, BANNER_H);
}

static CALayer *
white(CGRect r, CGFloat alpha)
{
	CALayer *l = [CALayer layer];
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGFloat k[4] = { 1, 1, 1, alpha };
	CGColorRef c = CGColorCreate(cs, k);
	l.frame = r;
	l.cornerRadius = r.size.height / 2;
	l.backgroundColor = c;
	CGColorRelease(c);
	CGColorSpaceRelease(cs);
	return l;
}

/* The content, in layer coordinates (origin bottom left): the title and the two icons as a bitmap, the slider as layers (translucent track and marks: a bitmap's partial alpha is drawn solid by the pearOS
 * render server over a glass view) */
- (void)fill:(CALayer *)layer kind:(int)kind title:(NSString *)title value:(double)value glass:(BOOL)glass
{
	CGRect card = CARD;
	CGContextRef c = CCBeginBitmap(CGSizeMake(BANNER_W, BANNER_H), CGPointZero);
	CGFloat x = card.origin.x, y = card.origin.y;
	CCText(c, title, x + 15, y + 23, 13, YES, 255, 0);
	/* the glyphs of the panel's sliders (CCDraw.m: the SF symbols, else its own shapes) */
	CCFillGrey(c, 255, 1);
	CCGlyph(c, kind == KindVolume ? @"speaker" : @"sun.min", CGPointMake(x + 18, y + 42), 13);
	CCGlyph(c, kind == KindVolume ? @"speaker.wave" : @"sun.max", CGPointMake(x + 267, y + 42), 13);
	CGImageRef img = CCEndBitmap(c);
	[CATransaction begin];
	[CATransaction setDisableActions: YES];
	for (CALayer *l in [layer.sublayers copy]) [l removeFromSuperlayer];
	if (!glass) {
		CALayer *body = [CALayer layer];
		CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
		CGFloat k[4] = { 0.24, 0.24, 0.24, 0.92 };
		CGColorRef grey = CGColorCreate(cs, k);
		body.frame = CGRectMake(x, BANNER_H - y - card.size.height, card.size.width, card.size.height);
		body.cornerRadius = CARD_RADIUS;
		body.backgroundColor = grey;
		CGColorRelease(grey);
		CGColorSpaceRelease(cs);
		[layer addSublayer: body];
	}
	CALayer *ink = [CALayer layer];
	ink.frame = CGRectMake(0, 0, BANNER_W, BANNER_H);
	CCSetBandedContents(ink, img, 32);
	[layer addSublayer: ink];
	CGRect track = CGRectMake(x + 30, BANNER_H - (y + 44), 221, 4);
	[layer addSublayer: white(track, 0.18)];
	if (value > 0)
		[layer addSublayer: white(CGRectMake(track.origin.x, track.origin.y, MAX(4, round(track.size.width * MIN(value, 1))), 4), 1)];
	for (int i = 0; i <= 16; i++)
		[layer addSublayer: white(CGRectMake(track.origin.x + 1 + i * (track.size.width - 4) / 16, BANNER_H - (y + 49), 2, 2), 0.3)];
	[CATransaction commit];
	CGImageRelease(img);
}

- (NSString *)titleOfKind:(int)kind
{
	if (kind == KindBrightness) return @"Display";
	if (kind == KindKeyboard) return @"Keyboard Brightness";
	char name[128];
	if (ccaudio_output_name(name, sizeof(name))) return @(name) ?: @"Sound";
	return @"Sound";
}

- (void)setAlpha:(double)a
{
	static int (*cid)(void); static int (*alpha)(int, uint32_t, float);
	if (!cid) { cid = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); alpha = dlsym(RTLD_DEFAULT, "SLSSetWindowAlpha"); }
	if (cid && alpha && win) alpha(cid(), [win windowID], (float)a);
}

- (void)remove
{
	[timer invalidate]; timer = nil;
	[fader invalidate]; fader = nil;
	[win close]; win = nil; content = nil;
	[CATransaction flush];
}

- (void)fadeAfter:(double)seconds
{
	[timer invalidate];
	[fader invalidate]; fader = nil;
	timer = [NSTimer scheduledTimerWithTimeInterval: seconds repeats: NO block: ^(NSTimer *t) { (void)t;
		NSLog(@"SystemBanner: fade out");
		self->step = FADE_STEPS;
		self->fader = [NSTimer scheduledTimerWithTimeInterval: FADE_SECONDS / FADE_STEPS repeats: YES block: ^(NSTimer *u) { (void)u;
			if (--self->step <= 0) [self remove]; else [self setAlpha: (double)self->step / FADE_STEPS];
		}];
	}];
}

- (void)show:(long long)image value:(double)value msec:(uint32_t)msec
{
	int kind = kindOf(image);
	if (kind == KindNone) { NSLog(@"SystemBanner: unsupported graphic type %lld", image); return; }
	if (mutedImage(image)) value = 0;
	NSLog(@"SystemBanner: showOSD: image %lld, msecUntilFade %u, value %f", image, msec, value);
	BOOL fresh = !win;
	if (fresh) {
		CGRect f = [self windowFrame];
		if ([CCModuleWindow available]) {
			win = [[CCModuleWindow alloc] initWithFrame: f level: BANNER_LEVEL];
			/* the glass view lives in the AppKit window's coordinates (origin bottom left) */
			/* pearOS: no glass yet: its WindowServer draws the translucent pixels above an NSGlassEffectView solid (the track hid the level); the card is drawn instead */
			if (!ccp_is_freebsd()) [win addGlassWithFrame: CGRectMake(CARD.origin.x, BANNER_H - CARD.origin.y - CARD.size.height, CARD.size.width, CARD.size.height) cornerRadius: CARD_RADIUS];
		}
		if (!win) win = [[DockWindow alloc] initWithFrame: f level: BANNER_LEVEL];
		content = [CALayer layer];
		content.frame = CGRectMake(0, 0, BANNER_W, BANNER_H);
	}
	[self fill: content kind: kind title: [self titleOfKind: kind] value: value glass: !ccp_is_freebsd() && [win isKindOfClass: [CCModuleWindow class]]];
	if (fresh) {
		CALayer *root = [CALayer layer];
		root.frame = content.frame;
		[root addSublayer: content];
		[win setRootLayer: root];
		[win orderIn];
	}
	[self setAlpha: 1];
	[CATransaction flush];
	[self fadeAfter: msec / 1000.0];
}

#pragma mark OSDUIHelperProtocol (called on the connection's queue)

- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec
{
	(void)display; (void)priority;
	dispatch_async(dispatch_get_main_queue(), ^{ [self show: image value: 0 msec: msec]; });
}
- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec withText:(NSString *)text
{
	(void)text;
	[self showImage: image onDisplayID: display priority: priority msecUntilFade: msec];
}
- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec filledChiclets:(uint32_t)filled totalChiclets:(uint32_t)total locked:(BOOL)locked
{
	(void)display; (void)priority; (void)locked;
	double value = total ? (double)filled / total : 0;
	dispatch_async(dispatch_get_main_queue(), ^{ [self show: image value: value msec: msec]; });
}
- (void)showImageAtPath:(NSString *)path onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec withText:(NSString *)text
{
	(void)path; (void)display; (void)priority; (void)msec; (void)text;
}
- (void)fadeClassicImageOnDisplay:(uint32_t)display
{
	(void)display;
	dispatch_async(dispatch_get_main_queue(), ^{ if (self->win) [self fadeAfter: 0]; });
}
- (void)showFullScreenImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecToAnimate:(uint32_t)msec
{
	(void)image; (void)display; (void)priority; (void)msec;
}
@end

@interface CCBannerListener : NSObject <NSXPCListenerDelegate>
@property (strong) CCBanner *banner;
@end
@implementation CCBannerListener
- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)connection
{
	(void)listener;
	connection.exportedInterface = [NSXPCInterface interfaceWithProtocol: @protocol(OSDUIHelperProtocol)];
	connection.exportedObject = self.banner;
	[connection resume];
	return YES;
}
@end

void
CCBannerStart(CCStatusBar *bar)
{
	static NSXPCListener *listener;
	static CCBannerListener *delegate;
	delegate = [CCBannerListener new];
	delegate.banner = [[CCBanner alloc] initWithStatusBar: bar];
	listener = [[NSXPCListener alloc] initWithMachServiceName: @"com.apple.SystemBanner"];
	listener.delegate = delegate;
	[listener resume];
}
