#import "DockWallpaper.h"
#import <ImageIO/ImageIO.h>
#include <pwd.h>
#include <unistd.h>
/* A coarse grid of the picture's colours, 64 cells wide, for the programs that colour themselves by what is behind them (the Control Center colours the text of the menu bar by the picture
 * under the bar: the rule of the real menu bar, SkyLight/server/sls_menubar.c wants_light_ink: average luma of the 30 rows under the bar < 194 = light text; measured on the Mac VM, the
 * same in the Light and the Dark appearance, docs/development/MENUBAR.md).  ~/Library/Caches/com.wsbsd.wallpaper/grid.plist: w, h, rgb (3 bytes a cell), barluma (that average, taken the
 * way the window server takes it), a binary plist.  Where the account's home is NOT known by the program: the Mach launchd gives its jobs HOME=/ and libinfo says /var/empty (lsd-stub od_home),
 * so the file is written to every candidate (HOME, the passwd entry, /Users/<user name>) and apps/controlcenter-cocoa/CCStatusBar.m reads them in the same order (2026-12-05: before, the
 * only candidates were / and /var/empty, both unwritable for the account: no grid.plist ever existed and the status items fell back to the appearance). */
static NSArray<NSString *> *WallpaperGridHomes(void)
{
	NSMutableArray *homes = [NSMutableArray array]; struct passwd *pw = getpwuid(getuid());
	NSString *user = NSUserName(); if (pw && pw->pw_name && !user.length) user = @(pw->pw_name);
	for (NSString *h in @[ NSHomeDirectory() ?: @"", (pw && pw->pw_dir) ? @(pw->pw_dir) : @"", user.length ? [@"/Users" stringByAppendingPathComponent: user] : @"" ]) if (h.length > 1 && ![h isEqualToString: @"/var/empty"] && ![homes containsObject: h]) [homes addObject: h];
	return homes;
}
static void WriteWallpaperGrid(CGContextRef cg, size_t w, size_t h)
{
	const uint8_t *px = CGBitmapContextGetData(cg); size_t bpr = CGBitmapContextGetBytesPerRow(cg); if (!px || w < 2 || h < 2) return;
	int gw = 64, gh = MAX(1, (int)lround(64.0 * h / w)); NSMutableData *rgb = [NSMutableData dataWithLength: (NSUInteger)gw * gh * 3]; uint8_t *o = rgb.mutableBytes;
	for (int gy = 0; gy < gh; gy++) for (int gx = 0; gx < gw; gx++) {
		double sum[3] = { 0, 0, 0 }; int n = 0;
		for (int sy = 0; sy < 4; sy++) for (int sx = 0; sx < 4; sx++) { size_t x = (size_t)((gx + (sx + 0.5) / 4) / gw * w), y = (size_t)((gy + (sy + 0.5) / 4) / gh * h); if (x >= w) x = w - 1; if (y >= h) y = h - 1; const uint8_t *p = px + y * bpr + x * 4; sum[0] += p[2]; sum[1] += p[1]; sum[2] += p[0]; n++; }
		for (int k = 0; k < 3; k++) o[(gy * gw + gx) * 3 + k] = (uint8_t)(sum[k] / n + 0.5);
	}
	/* the average the window server takes for the ink of the menu bar (sls_menubar.c wants_light_ink: rows 0..29 every 2nd, columns every 4th, luma 0.2126 R + 0.7152 G + 0.0722 B) */
	double lsum = 0; long lcnt = 0; for (size_t y = 0; y < 30 && y < h; y += 2) for (size_t x = 0; x < w; x += 4) { const uint8_t *p = px + y * bpr + x * 4; lsum += 0.0722 * p[0] + 0.7152 * p[1] + 0.2126 * p[2]; lcnt++; }
	/* CFPropertyListCreateData, not NSPropertyListSerialization with NSPropertyListBinaryFormat_v1_0: the open Foundation headers this program is built against number that enum differently (1,
	 * Apple's value is 200), so the call answered nil with no error and no grid.plist was ever written (measured 2026-12-05 on the GPU VM: {a:1} in binary and XML both nil, the same
	 * dictionary through CFPropertyListCreateData 7747 bytes; CCBento.m and NCModel.m work around the same thing) */
	NSData *data = CFBridgingRelease(CFPropertyListCreateData(NULL, (__bridge CFTypeRef)@{ @"w": @(gw), @"h": @(gh), @"rgb": rgb, @"barluma": @(lcnt ? lsum / lcnt : -1) }, kCFPropertyListBinaryFormat_v1_0, 0, NULL)); if (!data) return;
	for (NSString *home in WallpaperGridHomes()) { NSString *dir = [home stringByAppendingPathComponent: @"Library/Caches/com.wsbsd.wallpaper"]; [[NSFileManager defaultManager] createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: NULL]; [data writeToFile: [dir stringByAppendingPathComponent: @"grid.plist"] atomically: YES]; }
}
/* the picture to show: the one chosen in the Finder (Change Desktop Background…: the preference DesktopPicture of com.apple.finder, a path), the store of the Mac's wallpaper agent, else the defaults of pearOS */
static CGImageRef PictureToShow(void)
{
	CGImageRef img = NULL; NSString *chosen = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("DesktopPicture"), CFSTR("com.apple.finder")));
	NSMutableArray *candidates = [NSMutableArray array]; if ([chosen isKindOfClass: [NSString class]] && chosen.length) [candidates addObject: chosen];
	NSString *idx = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Application Support/com.apple.wallpaper/Store/Index.plist"]; NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: idx];
	NSDictionary *content = d[@"AllSpacesAndDisplays"][@"Linked"][@"Content"] ?: d[@"SystemDefault"][@"Linked"][@"Content"]; NSDictionary *choice = [content[@"Choices"] firstObject];
	NSString *file = [[choice[@"Files"] firstObject] isKindOfClass: [NSDictionary class]] ? [choice[@"Files"] firstObject][@"relative"] : nil;      /* shape of a file entry: UNVERIFIED (none on this Mac) */
	if (file.length) { NSURL *fu = [NSURL URLWithString: file]; [candidates addObject: fu ? [fu path] : file]; }
	BOOL dark = [[[NSUserDefaults standardUserDefaults] stringForKey: @"AppleInterfaceStyle"] isEqualToString: @"Dark"];
	[candidates addObject: [@"/System/Library/Desktop Pictures" stringByAppendingPathComponent: dark ? @"dark-mode.jpg" : @"light-mode.jpg"]]; [candidates addObject: @"/System/Library/Desktop Pictures/dark-mode.jpg"];
	for (NSString *path in candidates) { CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: path], NULL); if (src) { img = CGImageSourceCreateImageAtIndex(src, 0, NULL); CFRelease(src); } if (img) break; }
	return img;
}
static void ApplyPicture(CALayer *root, CGSize display)
{
	CGImageRef img = PictureToShow();
	if (img) {
		/* the picture scaled once to the display (fill), with a good filter: a large picture handed to the compositor as it is would be sampled down at every frame */
		size_t w = (size_t)display.width, h = (size_t)display.height; CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB); CGContextRef cg = CGBitmapContextCreate(NULL, w, h, 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little); CGColorSpaceRelease(cs);
		if (cg) {
			double iw = (double)CGImageGetWidth(img), ih = (double)CGImageGetHeight(img), k = fmax(display.width / iw, display.height / ih); CGContextSetInterpolationQuality(cg, kCGInterpolationHigh);
			CGContextDrawImage(cg, CGRectMake((display.width - iw * k) / 2, (display.height - ih * k) / 2, iw * k, ih * k), img); CGImageRef scaled = CGBitmapContextCreateImage(cg); WriteWallpaperGrid(cg, w, h); CGContextRelease(cg);
			if (scaled) { CGImageRelease(img); img = scaled; }
		}
		root.contents = (__bridge id)img; root.contentsGravity = kCAGravityResizeAspectFill; root.backgroundColor = NULL; CGImageRelease(img);
	}
	else { CGColorRef w = CGColorCreateGenericRGB(1, 1, 1, 1); root.contents = nil; root.backgroundColor = w; CGColorRelease(w); }
}
CALayer *DockWallpaperLayer(CGSize display)
{
	CALayer *root = [CALayer layer]; root.frame = CGRectMake(0, 0, display.width, display.height); ApplyPicture(root, display);
	/* the Finder says (Change Desktop Background…) that another picture was chosen: the same layer shows it */
	__weak CALayer *wr = root; [[NSDistributedNotificationCenter defaultCenter] addObserverForName: @"com.wsbsd.wallpaper.changed" object: nil queue: NSOperationQueue.mainQueue usingBlock: ^(NSNotification *n) { CALayer *r = wr; if (r) { [CATransaction begin]; [CATransaction setDisableActions: YES]; ApplyPicture(r, display); [CATransaction commit]; [CATransaction flush]; } }];
	return root;
}
