#import "FCEntry.h"
#include <sys/stat.h>
#include <dlfcn.h>
#import <objc/message.h>
#import "../dock-cocoa/DockIcons.h"

@implementation FCEntry
+ (NSArray<FCEntry *> *)entriesOfFolder:(NSString *)dir showHidden:(BOOL)hidden
{
	NSMutableArray *out = [NSMutableArray array];
	for (NSString *n in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)]) {
		if (!hidden && [n hasPrefix: @"."]) continue; FCEntry *e = [self new]; e->name = n; e->path = [dir stringByAppendingPathComponent: n]; [e refreshAttributes]; [out addObject: e];
	}
	return out;
}
- (void)refreshAttributes
{
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; size = (unsigned long long)sb.st_size; modified = [NSDate dateWithTimeIntervalSince1970: sb.st_mtime]; created = [NSDate dateWithTimeIntervalSince1970: sb.st_ctime];
}
- (NSString *)kindString { if (!kind) kind = FCKindOfPath(path); return kind; }
- (void)loadIconPixels:(CGFloat)points changed:(void (^)(void))changed
{
	asked = YES; NSString *uti = nil; NSURL *u = [NSURL fileURLWithPath: path]; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
	if (!uti.length) {
		NSNumber *dir = nil; [u getResourceValue: &dir forKey: NSURLIsDirectoryKey error: NULL];
		if (dir.boolValue) uti = @"public.folder";
		else if (path.pathExtension.length) { CFStringRef (*pref)(CFStringRef, CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCreatePreferredIdentifierForTag"); if (pref) uti = CFBridgingRelease(pref(CFSTR("public.filename-extension"), (__bridge CFStringRef)path.pathExtension, CFSTR("public.data"))); }
	}
	BOOL app = [path.pathExtension isEqualToString: @"app"]; CGDirectDisplayID did = CGMainDisplayID(); CGFloat scale = CGDisplayBounds(did).size.width > 0 ? (CGFloat)CGDisplayPixelsWide(did) / CGDisplayBounds(did).size.width : 1; if (scale < 1) scale = 1;
	Boolean (*conforms)(CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeConformsTo");
	/* a picture: by its type, or by its extension where the type table does not know it; its own thumbnail is the icon */
	BOOL image = uti.length && conforms && conforms((__bridge CFStringRef)uti, CFSTR("public.image")); if (!image) image = [@[ @"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"bmp", @"heic", @"webp", @"ico", @"icns" ] containsObject: path.pathExtension.lowercaseString];
	if (!app && image) {
		__weak FCEntry *w = self; NSString *p = path;
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
			CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: p], NULL); if (!src) return;
			NSDictionary *o = @{ (__bridge id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (__bridge id)kCGImageSourceCreateThumbnailWithTransform: @YES, (__bridge id)kCGImageSourceThumbnailMaxPixelSize: @(points * scale) };
			CGImageRef t = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)o); CFRelease(src); if (!t) return;
			dispatch_async(dispatch_get_main_queue(), ^{ FCEntry *s = w; if (s) { s->icon = [[NSImage alloc] initWithCGImage: t size: NSMakeSize(CGImageGetWidth(t) / scale, CGImageGetHeight(t) / scale)]; s->thumb = YES; if (changed) changed(); } CGImageRelease(t); });
		});
	}
	__weak FCEntry *w = self;
	DockIconCompletion done = ^(CGImageRef im) {
		FCEntry *s0 = w; if (!im) { if (s0 && ++s0->tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ FCEntry *s1 = w; if (s1) [s1 loadIconPixels: points changed: changed]; }); return; }
		CGImageRetain(im); dispatch_async(dispatch_get_main_queue(), ^{ FCEntry *s1 = w; if (s1 && !s1->thumb) { s1->icon = [[NSImage alloc] initWithCGImage: im size: NSMakeSize(points, points)]; if (changed) changed(); } CGImageRelease(im); });
	};
	if (app) DockLoadBundleIcon(path, points, scale, done); else DockLoadTypeIcon(uti.length && tries < 2 ? uti : @"public.data", points, scale, done);       /* a type with no icon of its own: the generic document */
}
@end

/* ---- strings as the real Finder shows them ---- */
NSString *FCByteString(unsigned long long bytes)
{
	Class C = NSClassFromString(@"NSByteCountFormatter"); SEL sel = NSSelectorFromString(@"stringFromByteCount:countStyle:"); if (C && [C respondsToSelector: sel]) return ((NSString *(*)(id, SEL, long long, NSInteger))objc_msgSend)(C, sel, (long long)bytes, 0);       /* NSByteCountFormatterCountStyleFile: decimal units, "Zero bytes", "2 bytes", "1.2 MB" as the Finder */
	return FCSizeString(bytes);
}
static NSDateFormatter *Formatter(NSUInteger date, NSUInteger time, BOOL relative)
{
	NSDateFormatter *f = [NSDateFormatter new]; f.dateStyle = date; f.timeStyle = time; f.doesRelativeDateFormatting = relative; return f;
}
NSString *FCListDateString(NSDate *d) { static NSDateFormatter *f; if (!f) f = Formatter(NSDateFormatterMediumStyle, NSDateFormatterShortStyle, YES); return d ? [f stringFromDate: d] : @"--"; }
NSString *FCLongDateString(NSDate *d) { static NSDateFormatter *f; if (!f) f = Formatter(NSDateFormatterLongStyle, NSDateFormatterShortStyle, NO); return d ? [f stringFromDate: d] : @"--"; }
NSString *FCRelativeDateString(NSDate *d)
{
	static NSDateFormatter *day, *time; if (!day) { day = Formatter(NSDateFormatterMediumStyle, NSDateFormatterNoStyle, YES); time = Formatter(NSDateFormatterNoStyle, NSDateFormatterShortStyle, NO); }
	return d ? [NSString stringWithFormat: @"%@, %@", [day stringFromDate: d], [time stringFromDate: d]] : @"--";
}
NSString *FCListKindString(NSString *path) { NSString *k = FCKindOfPath(path); return [k isEqualToString: @"Plain Text Document"] ? @"Plain Text" : k; }
