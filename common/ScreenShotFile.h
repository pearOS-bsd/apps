/* ScreenShotFile.h: what `screencapture` and `screencaptureui` share: the preferences of com.apple.screencapture, the picture of a
 * rectangle or a window through the window-list call of CoreGraphics, the file metadata of a screenshot, the image types, writing a
 * picture and the default file name ("Screenshot 2026-12-14 at 16.50.28.png" in the preference's location).  Header only, static.
 * The including file brings Foundation, ImageIO and CoreGraphics (AppKit or the pearOS compat header) and <dlfcn.h>, <sys/xattr.h>, <time.h>.
 * Written for pearOS, BSD-2-Clause (moved out of screencapture.m unchanged). */
#ifndef PEAR_SCREENSHOTFILE_H
#define PEAR_SCREENSHOTFILE_H

static CFStringRef const kDomain = CFSTR("com.apple.screencapture");
static id pref(NSString *key) { return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, kDomain)); }
static int fail(NSString *m) { fprintf(stderr, "screencapture: %s\n", m.UTF8String); return 1; }

typedef CGImageRef (*WindowListImage)(CGRect, uint32_t, uint32_t, uint32_t);
static CGImageRef grab(CGRect r, uint32_t list, uint32_t window, uint32_t image) {
	static WindowListImage f;       /* obsoleted in the SDK of macOS 15, still exported */
	if (!f) f = (WindowListImage)dlsym(RTLD_DEFAULT, "CGWindowListCreateImage");
	return f ? f(r, list, window, image) : NULL;
}

static void mark(NSString *path, NSString *type, CGRect r) {
	NSDictionary *m = @{ @"kMDItemIsScreenCapture": @YES, @"kMDItemScreenCaptureType": type,
		@"kMDItemScreenCaptureGlobalRect": @[ @((double)r.origin.x), @((double)r.origin.y), @((double)r.size.width), @((double)r.size.height) ] };
	for (NSString *k in m) {
		NSData *d = [NSPropertyListSerialization dataWithPropertyList: m[k] format: NSPropertyListBinaryFormat_v1_0 options: 0 error: NULL];
		setxattr(path.fileSystemRepresentation, [@"com.apple.metadata:" stringByAppendingString: k].UTF8String, d.bytes, d.length, 0, 0);
	}
}

/* -t name -> uniform type; the default is png */
static NSString *uti(NSString *t) {
	NSDictionary *m = @{ @"png": @"public.png", @"jpg": @"public.jpeg", @"jpeg": @"public.jpeg", @"tif": @"public.tiff", @"tiff": @"public.tiff", @"gif": @"com.compuserve.gif", @"bmp": @"com.microsoft.bmp", @"heic": @"public.heic", @"jp2": @"public.jpeg-2000", @"pdf": @"com.adobe.pdf" };
	return m[t.lowercaseString] ?: @"public.png";
}

static BOOL save(CGImageRef img, NSString *path, NSString *type, double dpi) {
	NSURL *url = [NSURL fileURLWithPath: path];
	if ([type isEqualToString: @"com.adobe.pdf"]) {
		CGRect box = CGRectMake(0, 0, CGImageGetWidth(img) * 72 / dpi, CGImageGetHeight(img) * 72 / dpi);
		CGContextRef c = CGPDFContextCreateWithURL((__bridge CFURLRef)url, &box, NULL);
		if (!c) return NO;
		CGPDFContextBeginPage(c, NULL); CGContextDrawImage(c, box, img); CGPDFContextEndPage(c); CGPDFContextClose(c); CGContextRelease(c);
		return YES;
	}
	CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, (__bridge CFStringRef)type, 1, NULL);
	if (!d) return NO;
	CGImageDestinationAddImage(d, img, (__bridge CFDictionaryRef)@{ (id)kCGImagePropertyDPIWidth: @(dpi), (id)kCGImagePropertyDPIHeight: @(dpi) });
	BOOL ok = CGImageDestinationFinalize(d);
	CFRelease(d);
	return ok;
}

/* "Screenshot 2026-12-14 at 16.50.28.png" (the time as the locale writes it, "1.19.40 PM" on a 12 hour clock, with the locale's narrow space) in the preference's location (the Desktop);
 * name, type, include-date change it; an existing file gets " 1", " 2" ... */
static NSString *defaultPath(NSString *ext, NSString *which) {
	NSString *dir = [pref(@"location") description].stringByExpandingTildeInPath ?: [NSHomeDirectory() stringByAppendingPathComponent: @"Desktop"];
	NSString *name = [pref(@"name") description] ?: @"Screenshot";
	id date = pref(@"include-date");
	if (!date || [date boolValue]) {
		NSDateFormatter *f = [NSDateFormatter new];
		f.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"];
		f.dateFormat = @"yyyy-MM-dd";
		NSString *day = [f stringFromDate: [NSDate date]];
		f.locale = [NSLocale currentLocale];
		f.dateFormat = [NSDateFormatter dateFormatFromTemplate: @"jmmss" options: 0 locale: f.locale];
		NSString *clock = [[f stringFromDate: [NSDate date]] stringByReplacingOccurrencesOfString: @":" withString: @"."];
		if (!day.length || !clock.length) {       /* a system whose date formatter gives nothing (pearOS: ICU data): the 24 hour form */
			char d[16], t[16]; time_t now = 0; time(&now); struct tm tm; localtime_r(&now, &tm);
			strftime(d, sizeof d, "%Y-%m-%d", &tm); strftime(t, sizeof t, "%H.%M.%S", &tm);
			day = @(d); clock = @(t);
		}
		name = [NSString stringWithFormat: @"%@ %@ at %@", name, day, clock];
	}
	if (which) name = [name stringByAppendingFormat: @" (%@)", which];
	NSString *p = [dir stringByAppendingPathComponent: [name stringByAppendingPathExtension: ext]];
	for (int i = 1; [[NSFileManager defaultManager] fileExistsAtPath: p]; i++) p = [dir stringByAppendingPathComponent: [[NSString stringWithFormat: @"%@ %d", name, i] stringByAppendingPathExtension: ext]];
	return p;
}

#endif
