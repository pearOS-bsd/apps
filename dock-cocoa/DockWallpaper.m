#import "DockWallpaper.h"
#import <ImageIO/ImageIO.h>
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
			CGContextDrawImage(cg, CGRectMake((display.width - iw * k) / 2, (display.height - ih * k) / 2, iw * k, ih * k), img); CGImageRef scaled = CGBitmapContextCreateImage(cg); CGContextRelease(cg);
			if (scaled) { CGImageRelease(img); img = scaled; }
		}
		root.contents = (__bridge id)img; root.contentsGravity = kCAGravityResizeAspectFill; CGImageRelease(img);
	}
	else { CGColorRef w = CGColorCreateGenericRGB(1, 1, 1, 1); root.backgroundColor = w; CGColorRelease(w); }
	return root;
}
