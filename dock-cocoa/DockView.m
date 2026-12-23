#import <objc/message.h>
#import "DockView.h"
#import "layout/dock_layout.h"
#import "DockIcons.h"
#import <CoreText/CoreText.h>
#import <ImageIO/ImageIO.h>
#include <sys/stat.h>
#include <unistd.h>
CALayer *DockBuildLayers(DockModel *model, CGSize display)
{
	/* the backing scale of the display: the icons are asked for at that scale (2x images squeezed into 1x pixels look jagged) */
	CGDirectDisplayID did = CGMainDisplayID(); CGFloat scale = CGDisplayBounds(did).size.width > 0 ? (CGFloat)CGDisplayPixelsWide(did) / CGDisplayBounds(did).size.width : 1; if (scale < 1) scale = 1;
	CALayer *root = [CALayer layer]; root.frame = CGRectMake(0, 0, display.width, display.height); root.geometryFlipped = YES;       /* top-left origin like SkyLight */
	BOOL side = model.orientation != 0;           /* the Dock on the left or on the right edge: tiles run top to bottom */
	CALayer *bar = [CALayer layer]; bar.frame = model.barRect; bar.cornerRadius = side ? 16 : 22;       /* the side radius is a guess */
	/* the bar is Liquid Glass (macOS 26): the layers NSGlassEffectView and SwiftUI's glassEffect give the render server (measured on the Mac for Control Center and Spotlight): a CABackdropLayer
	 * with the glassBackground filter, a CASDFLayer under it and the shape, a CASDFElementLayer with the corner radius.  The window server draws the glass of every element layer under the window's content.
	 * The filter's values and the shape are the real Dock's (read from its layers with lldb on the Mac VM 26.7.2, dark appearance, 2026-12-01: DockCore.ModernFloorLayer > CALayer > CABackdropLayer
	 * (glassBackground, filters of QuartzCore's defaults changed as below) > CASDFLayer > CALayer > CASDFElementLayer, cornerRadius 22, cornerCurve continuous).  DOCK_SOLID_BAR=1: the old dark bar. */
	Class BD = NSClassFromString(@"CABackdropLayer"), SL = NSClassFromString(@"CASDFLayer"), EL = NSClassFromString(@"CASDFElementLayer"), FI = NSClassFromString(@"CAFilter");
	id gf = FI ? ((id (*)(id, SEL, id))objc_msgSend)(FI, sel_registerName("filterWithType:"), @"glassBackground") : nil;
	if (BD && SL && EL && gf && !getenv("DOCK_SOLID_BAR")) {
		{	/* the values of the real Dock's glassBackground filter that differ from the defaults of the class are all written: a key that this QuartzCore lacks is ignored */
			NSDictionary *v = @{ @"inputInnerRefractionAmount": @-60, @"inputInnerRefractionHeight": @20, @"inputOuterRefractionAmount": @0, @"inputOuterRefractionHeight": @0,
				@"inputRefractionDistance0": @-1, @"inputRefractionDistance1": @0, @"inputRefractionOpacity": @0.2, @"inputBlurRadius": @3,
				@"inputBlurOpacity0": @1, @"inputBlurOpacity1": @0.5, @"inputBlurOpacity2": @0.5, @"inputBlurOpacity3": @1, @"inputBlurOpacity4": @1,
				@"inputBlurDistance0": @-83, @"inputBlurDistance1": @-1, @"inputBlurDistance2": @0, @"inputBlurDistance3": @0, @"inputBlurDistance4": @0,
				@"inputFaceOpacity": @1, @"inputFaceColorMatrixWhite": @0.9, @"inputFaceColorMatrixBlack": @0.075, @"inputFaceColorMatrixSaturation": @1.06,
				@"inputBleedAmount": @0, @"inputBleedHeight": @0, @"inputBleedBlurRadius": @0, @"inputBleedDistance0": @1, @"inputBleedDistance1": @0, @"inputBleedOpacity": @0, @"inputBleedDarkenBlend": @1,
				@"inputBleedColorMatrixWhite": @1, @"inputBleedColorMatrixBlack": @0.75, @"inputBleedColorMatrixSaturation": @1.2,
				@"inputShadowOffset": [NSValue valueWithSize: NSMakeSize(0, 8)], @"inputShadowAmount": @75, @"inputShadowHeight": @66.4, @"inputShadowOpacity": @0.05,
				@"inputShadowColorMatrixWhite": @1, @"inputShadowColorMatrixBlack": @0, @"inputShadowColorMatrixSaturation": @1.2, @"inputShadowDistanceOffset": @0, @"inputShadowBlurRadius": @0, @"inputShadowRadius": @24,
				@"inputSDRHoldingToneEnabled": @1, @"inputSDRHoldingToneWhite": @0.97, @"inputSDRGradientDistance0": @-2, @"inputSDRGradientDistance1": @-1, @"inputSDRShadowOpacity": @0.24,
				@"inputMaxHeadroom": @9999, @"inputShadowVibrancyContribution": @0, @"inputClamp": @1, @"inputClampPreserveHue": @0 };
			for (NSString *k in v) @try { [gf setValue: v[k] forKey: k]; } @catch (id e) {}
			CGColorRef fill = CGColorCreateGenericRGB(0, 0, 0, 0.1);
			for (NSString *k in @[ @"inputFaceColorMatrixFillColor", @"inputShadowColorMatrixFillColor" ]) @try { [gf setValue: (__bridge id)fill forKey: k]; } @catch (id e) {}
			CGColorRelease(fill);
		}
		CGRect b = CGRectMake(0, 0, model.barRect.size.width, model.barRect.size.height);
		CALayer *bd = [BD layer]; bd.frame = b; [bd setValue: @[ gf ] forKey: @"filters"];
		CALayer *sdf = [SL layer]; sdf.frame = b;
		CALayer *el = [EL layer]; el.frame = b; el.cornerRadius = bar.cornerRadius; [el setValue: @"continuous" forKey: @"cornerCurve"];
		[sdf addSublayer: el]; [bd addSublayer: sdf]; [bar addSublayer: bd];
	} else {
		CGColorRef dark = CGColorCreateGenericRGB(0, 0, 0, 0.906);      /* matches the real bar over a white desktop (pixel 24); the real one is a blurred material, so on other backgrounds it differs */ bar.backgroundColor = dark; CGColorRelease(dark);
	}
	[root addSublayer: bar]; model.barLayer = bar;
	for (DockTile *t in model.tiles) {
		if (t.kind == DOCK_SEPARATOR) {
			CALayer *l = [CALayer layer]; /* the real separator (lldb): 1 pt wide, tile size + 2 high, 14 below the bar's top edge at tile size 46 (4 above its bottom edge), grey 0.255 added to the glass (compositing filter plusL) */
			CGFloat sh = model.tileSize + 2; l.frame = side ? CGRectMake(CGRectGetMinX(model.barRect) + 8, CGRectGetMidY(t.frame) - 0.5, model.barRect.size.width - 16, 1) : CGRectMake(CGRectGetMidX(t.frame) - 0.5, CGRectGetMinY(model.barRect) + model.barRect.size.height - sh - 4, 1, sh);
			CGColorRef c = CGColorCreateGenericRGB(1, 1, 1, 0.25); l.backgroundColor = c; CGColorRelease(c); [root addSublayer: l]; t.sepLayer = l; continue;
		}
		CALayer *l = [CALayer layer]; CGFloat a = model.tileSize;      /* the icon image is tilesize wide; its artwork is ~0.81 of it (measured: 38 px visible at tile size 46) */
		/* whole pixels: the real Dock's icons are crisp, a fractional origin blurs them (the items are 49.9 apart, the art is placed on the pixel grid) */
		CGFloat px = round(side ? CGRectGetMidX(model.barRect) - a / 2 : CGRectGetMidX(t.frame) - a / 2), py = round(side ? CGRectGetMidY(t.frame) - a / 2 : CGRectGetMinY(t.frame) + 10 + (model.tileSize - a) / 2); a = round(a);
		l.frame = CGRectMake(px, py, a, a); l.cornerRadius = a * 0.22;
		CGColorRef c = t.kind == DOCK_TRASH ? CGColorCreateGenericRGB(0.7, 0.7, 0.7, 1) : t.kind == DOCK_OTHER ? CGColorCreateGenericRGB(0.3, 0.6, 0.9, 1) : CGColorCreateGenericRGB(0.9, 0.9, 0.95, 1);
		l.backgroundColor = c; CGColorRelease(c);
		/* the icon is asked for again when IconServices gives nothing (its agent restarts: on pearOS a wedged agent exits and the requests it had are lost; at boot it can happen
		 * several times while the services come up), every 4 s for two minutes */
		__block void (^load)(void); __block int tries = 0; __block BOOL got = NO;
		DockIconCompletion done = ^(CGImageRef im) {
			if (getenv("DOCK_LOG")) NSLog(@"dock: icon %@ -> %@", t.path ?: @"(type)", im ? [NSString stringWithFormat: @"%zux%zu", CGImageGetWidth(im), CGImageGetHeight(im)] : @"NONE");
			if (im) DockIconsAnswered(); else DockIconsFailed(t.path ?: @"(type)");
			if (!im) { if (++tries <= 30 && load) { void (^again)(void) = load; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), again); } else load = nil; return; }
			got = YES; load = nil;	/* the block and its completion hold each other until the icon came */
			if (access("/tmp/dock-debug", F_OK) == 0) {	/* a debugging aid: the image IconServices gave, as a file (what size and quality arrive) */
				mkdir("/tmp/dock-icons", 0777); NSString *f = [NSString stringWithFormat: @"/tmp/dock-icons/%@-%zux%zu.png", t.path.lastPathComponent ?: @"type", CGImageGetWidth(im), CGImageGetHeight(im)];
				CGImageDestinationRef dst = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: f], CFSTR("public.png"), 1, NULL);
				if (dst) { CGImageDestinationAddImage(dst, im, NULL); CGImageDestinationFinalize(dst); CFRelease(dst); }
				NSLog(@"dock: icon %@ is %zux%zu, asked %.2f points at scale %.1f, layer %.0f", t.path.lastPathComponent, CGImageGetWidth(im), CGImageGetHeight(im), (double)model.tileSize, (double)scale, (double)a);
			}
			CGImageRetain(im);
			dispatch_async(dispatch_get_main_queue(), ^{
				[CATransaction begin]; [CATransaction setDisableActions: YES];
				l.contentsScale = scale; l.minificationFilter = kCAFilterTrilinear; l.magnificationFilter = kCAFilterLinear; l.contents = (__bridge id)im; l.backgroundColor = NULL; l.cornerRadius = 0; l.contentsGravity = kCAGravityResizeAspect;      /* the placeholder stays where IconServices gives nothing */
				[CATransaction commit]; [CATransaction flush]; CGImageRelease(im);
				if (getenv("DOCK_LOG")) NSLog(@"dock: icon %@ applied", t.path ?: @"(type)");
			});
		};
		/* the Trash and the Downloads folder: icns of CoreTypes.bundle (ISTypeIcon with a trash type gives a "?" document: tried com.apple.trash and com.apple.trash-empty on 26.7.2); other folders: ISTypeIcon public.folder */
		NSString *ct = @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/";
		(void)ct;	/* the types that CoreTypes declares with these icons (com.apple.trash-empty: TrashIcon.icns, com.apple.downloads-folder: DownloadsFolder.icns); an ISIcnsIcon of the file reached the agent without its data */
		NSString *tpath = t.path; int tkind = t.kind;
		load = ^{
			/* a request that never answers (an agent that wedged with it) is made again after 8 s */
			dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (!got && load && ++tries <= 30) load(); });
			if (tkind == DOCK_TRASH) DockLoadTypeIcon(@"com.apple.trash-empty", a, scale, done);
			else if (t.minimized) { if (tpath.length) DockLoadBundleIcon(tpath, a, scale, done); else DockLoadTypeIcon(@"public.data", a, scale, done); }          /* a minimized window: its application's icon (the real Dock shows the window's image with the icon in a corner) */
			else if (tkind == DOCK_OTHER && [tpath.lastPathComponent isEqualToString: @"Downloads"]) DockLoadTypeIcon(@"com.apple.downloads-folder", a, scale, done);
			else if (tkind == DOCK_OTHER) DockLoadTypeIcon(@"public.folder", a, scale, done);
			else DockLoadBundleIcon(tpath, a, scale, done);
		};
		load();
		t.iconLayer = l; t.baseIcon = l.frame; [root addSublayer: l];
		if (t.badge.length) {          /* the badge: measured on the real Dock (System Settings, 17 px red circle: x = icon right - 19, y = icon top, colour 244 63 53) */
			CGFloat d = 17; CALayer *b = [CALayer layer]; b.frame = CGRectMake(px + a - d - 2, py, d, d); b.cornerRadius = d / 2;
			CGColorRef red = CGColorCreateGenericRGB(244 / 255.0, 63 / 255.0, 53 / 255.0, 1); b.backgroundColor = red; CGColorRelease(red);
			CATextLayer *tx = [CATextLayer layer]; tx.string = t.badge; tx.fontSize = 12; tx.alignmentMode = kCAAlignmentCenter; tx.contentsScale = 1;
			CTFontRef bf = CTFontCreateUIFontForLanguage(kCTFontUIFontEmphasizedSystem, 12, NULL); tx.font = bf; CFRelease(bf);
			CGColorRef wh = CGColorCreateGenericRGB(1, 1, 1, 1); tx.foregroundColor = wh; CGColorRelease(wh); tx.frame = CGRectMake(0, 1.5, d, d - 2); [b addSublayer: tx]; [root addSublayer: b]; t.badgeLayer = b;
		}
		if (t.running) {           /* the dot under a running application */
			CALayer *dot = [CALayer layer]; dot.frame = side ? CGRectMake((model.orientation == 1 ? CGRectGetMinX(model.barRect) + 5 : CGRectGetMaxX(model.barRect) - 5) - 2, CGRectGetMidY(t.frame) - 2, 4, 4) : CGRectMake(CGRectGetMidX(t.frame) - 2, CGRectGetMinY(t.frame) + t.frame.size.height - 6.5, 4, 4); dot.cornerRadius = 2;       /* a side Dock: the dot is on the outer edge */
			CGColorRef w = CGColorCreateGenericRGB(1, 1, 1, 0.85); dot.backgroundColor = w; CGColorRelease(w); [root addSublayer: dot]; t.dotLayer = dot;
		}
	}
	return root;
}
