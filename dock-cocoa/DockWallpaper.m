#import "DockWallpaper.h"
#import <ImageIO/ImageIO.h>
#include <pwd.h>
#include <unistd.h>
/* A coarse grid of the picture's colours, 64 cells wide, for the programs that colour themselves by what is behind them (the Control Center colours the text of the menu bar by the rows under the bar: rule
 * of AppKit/back-wsd WsdBarWantsLightText).  ~/Library/Caches/com.wsbsd.wallpaper/grid.plist: w, h, rgb (3 bytes a cell), a binary plist; written where the program's home is and where the account's is
 * (the Mach launchd gives its jobs HOME=/).  The GNUstep Finder wrote it before the Dock drew the wallpaper. */
static void WriteWallpaperGrid(CGContextRef cg, size_t w, size_t h)
{
	const uint8_t *px = CGBitmapContextGetData(cg); size_t bpr = CGBitmapContextGetBytesPerRow(cg); if (!px || w < 2 || h < 2) return;
	int gw = 64, gh = MAX(1, (int)lround(64.0 * h / w)); NSMutableData *rgb = [NSMutableData dataWithLength: (NSUInteger)gw * gh * 3]; uint8_t *o = rgb.mutableBytes;
	for (int gy = 0; gy < gh; gy++) for (int gx = 0; gx < gw; gx++) {
		double sum[3] = { 0, 0, 0 }; int n = 0;
		for (int sy = 0; sy < 4; sy++) for (int sx = 0; sx < 4; sx++) { size_t x = (size_t)((gx + (sx + 0.5) / 4) / gw * w), y = (size_t)((gy + (sy + 0.5) / 4) / gh * h); if (x >= w) x = w - 1; if (y >= h) y = h - 1; const uint8_t *p = px + y * bpr + x * 4; sum[0] += p[2]; sum[1] += p[1]; sum[2] += p[0]; n++; }
		for (int k = 0; k < 3; k++) o[(gy * gw + gx) * 3 + k] = (uint8_t)(sum[k] / n + 0.5);
	}
	NSData *data = [NSPropertyListSerialization dataWithPropertyList: @{ @"w": @(gw), @"h": @(gh), @"rgb": rgb } format: NSPropertyListBinaryFormat_v1_0 options: 0 error: NULL]; if (!data) return;
	struct passwd *pw = getpwuid(getuid()); NSMutableSet *homes = [NSMutableSet setWithObject: NSHomeDirectory()]; if (pw && pw->pw_dir) [homes addObject: @(pw->pw_dir)];
	for (NSString *home in homes) { NSString *dir = [home stringByAppendingPathComponent: @"Library/Caches/com.wsbsd.wallpaper"]; [[NSFileManager defaultManager] createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: NULL]; [data writeToFile: [dir stringByAppendingPathComponent: @"grid.plist"] atomically: YES]; }
}
CALayer *DockWallpaperLayer(CGSize display)
{
	CALayer *root = [CALayer layer]; root.frame = CGRectMake(0, 0, display.width, display.height);
	NSString *idx = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Application Support/com.apple.wallpaper/Store/Index.plist"];
	NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: idx];
	NSDictionary *content = d[@"AllSpacesAndDisplays"][@"Linked"][@"Content"] ?: d[@"SystemDefault"][@"Linked"][@"Content"];
	NSDictionary *choice = [content[@"Choices"] firstObject];
	NSString *file = [[choice[@"Files"] firstObject] isKindOfClass: [NSDictionary class]] ? [choice[@"Files"] firstObject][@"relative"] : nil;      /* shape of a file entry: UNVERIFIED (none on this Mac) */
	CGImageRef img = NULL;
	if (file.length) { NSURL *u = [NSURL URLWithString: file] ?: [NSURL fileURLWithPath: file]; CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)u, NULL); if (src) { img = CGImageSourceCreateImageAtIndex(src, 0, NULL); CFRelease(src); } }
	if (!img) {	/* the default provider: pearOS keeps the two default pictures where the Mac keeps its own, and the one of the appearance is shown (the Mac's Wallpaper agent resolves its "default" provider to its own pictures) */
		BOOL dark = [[[NSUserDefaults standardUserDefaults] stringForKey: @"AppleInterfaceStyle"] isEqualToString: @"Dark"];
		for (NSString *n in @[ dark ? @"dark-mode.jpg" : @"light-mode.jpg", @"dark-mode.jpg" ]) {
			CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: [@"/System/Library/Desktop Pictures" stringByAppendingPathComponent: n]], NULL);
			if (src) { img = CGImageSourceCreateImageAtIndex(src, 0, NULL); CFRelease(src); } if (img) break;
		}
	}
	if (img) {
		/* the picture scaled once to the display (fill), with a good filter: a large picture handed to the compositor as it is would be sampled down at every frame */
		size_t w = (size_t)display.width, h = (size_t)display.height; CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB); CGContextRef cg = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little); CGColorSpaceRelease(cs);
		if (cg) {
			double iw = (double)CGImageGetWidth(img), ih = (double)CGImageGetHeight(img), k = fmax(display.width / iw, display.height / ih); CGContextSetInterpolationQuality(cg, kCGInterpolationHigh);
			CGContextDrawImage(cg, CGRectMake((display.width - iw * k) / 2, (display.height - ih * k) / 2, iw * k, ih * k), img); CGImageRef scaled = CGBitmapContextCreateImage(cg); WriteWallpaperGrid(cg, w, h); CGContextRelease(cg);
			if (scaled) { CGImageRelease(img); img = scaled; }
		}
		root.contents = (__bridge id)img; root.contentsGravity = kCAGravityResizeAspectFill; CGImageRelease(img);
	}
	else { CGColorRef w = CGColorCreateGenericRGB(1, 1, 1, 1); root.backgroundColor = w; CGColorRelease(w); }
	return root;
}
