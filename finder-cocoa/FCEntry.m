#import "FCEntry.h"
#import "FCVirtual.h"
#include <sys/stat.h>
#include <dlfcn.h>
#import <objc/message.h>
#import "../dock-cocoa/DockIcons.h"

/* Finder Settings > Advanced > Keep folders on top: In windows when sorting by name (com.apple.finder _FXSortFoldersFirst) */
BOOL FCFoldersFirst(void) { id v = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("_FXSortFoldersFirst"), CFSTR("com.apple.finder"))); return [v boolValue]; }
/* the Sort By keys are the ones Apple stores (arrangeBy / sortColumn of the view settings: name, kind, dateLastOpened, dateAdded, dateModified, dateCreated, size, label = Tags, none, grid = Snap to Grid); the old short names of the menu commands map to them */
NSString *FCSortKeyName(NSString *k)
{
	static NSDictionary *m; if (!m) m = @{ @"modified": @"dateModified", @"created": @"dateCreated", @"opened": @"dateLastOpened", @"added": @"dateAdded", @"tags": @"label" }; return m[k] ?: k;
}
/* the thumbnail of a text file: a page 3:4 (42 x 56 at the 64 pt icon), white, corner radius 5/42 of the width, the text from 36 pt in at the scale w/612 (the speck of "x" the Mac shows at the top left); the gallery strip of the Mac draws the same page as a square with square corners and a hairline (FCDrawTextPage) */
void FCDrawTextPage(NSString *t, NSRect r, BOOL rounded)
{
	CGFloat w = NSWidth(r); NSBezierPath *page = rounded ? [NSBezierPath bezierPathWithRoundedRect: r xRadius: w * 5 / 42 yRadius: w * 5 / 42] : [NSBezierPath bezierPathWithRect: NSInsetRect(r, 0.25, 0.25)];
	[[NSColor whiteColor] setFill]; [page fill]; [[NSColor colorWithWhite: 0 alpha: rounded ? 0.08 : 0.2] setStroke]; page.lineWidth = rounded ? 0.5 : 0.5; [page stroke];
	[NSGraphicsContext saveGraphicsState]; [page performSelector: @selector(addClip)]; CGFloat k = w / 612; NSAffineTransform *tf = [NSAffineTransform transform]; [tf translateXBy: NSMinX(r) yBy: NSMinY(r)]; [tf scaleBy: k]; [tf concat];
	[(t ?: @"") drawWithRect: NSMakeRect(36, 36, 540, 744) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 10], NSForegroundColorAttributeName: [NSColor colorWithWhite: 0 alpha: 0.9] }];
	[NSGraphicsContext restoreGraphicsState];
}
NSImage *FCTextPageImage(NSString *text, NSSize size, BOOL rounded)
{
	NSString *t = text ?: @"";
	return [NSImage imageWithSize: size flipped: YES drawingHandler: ^BOOL(NSRect r) { FCDrawTextPage(t, r, rounded); return YES; }];
}
@implementation FCEntry
+ (NSArray<FCEntry *> *)entriesOfFolder:(NSString *)dir showHidden:(BOOL)hidden
{
	if (FCIsVirtualPath(dir)) return FCVirtualEntries(dir);
	NSMutableArray *out = [NSMutableArray array];
	for (NSString *n in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)]) {
		if (!hidden && [n hasPrefix: @"."]) continue; FCEntry *e = [self new]; e->name = n; e->path = [dir stringByAppendingPathComponent: n]; [e refreshAttributes]; [out addObject: e];
	}
	return out;
}
- (void)refreshAttributes
{
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; size = (unsigned long long)sb.st_size; modified = [NSDate dateWithTimeIntervalSince1970: sb.st_mtime]; created = [NSDate dateWithTimeIntervalSince1970: sb.st_birthtime ?: sb.st_ctime]; opened = [NSDate dateWithTimeIntervalSince1970: sb.st_atime]; added = [NSDate dateWithTimeIntervalSince1970: sb.st_ctime];
}
+ (void)sortEntries:(NSMutableArray<FCEntry *> *)a byKey:(NSString *)k
{
	k = FCSortKeyName(k);
	if (!k.length || [k isEqualToString: @"none"] || [k isEqualToString: @"grid"] || [k isEqualToString: @"name"]) { BOOL ff = FCFoldersFirst(); [a sortUsingComparator: ^NSComparisonResult(FCEntry *x, FCEntry *y) { if (ff) { BOOL dx = FCPathIsFolderLike(x->path), dy = FCPathIsFolderLike(y->path); if (dx != dy) return dx ? NSOrderedAscending : NSOrderedDescending; } return [x->name localizedStandardCompare: y->name]; }]; return; }
	[a sortUsingComparator: ^NSComparisonResult(FCEntry *x, FCEntry *y) {
		NSComparisonResult r = NSOrderedSame;
		if ([k isEqualToString: @"kind"]) r = [[x kindString] localizedStandardCompare: [y kindString]];
		else if ([k isEqualToString: @"dateModified"]) r = [y->modified compare: x->modified]; else if ([k isEqualToString: @"dateCreated"]) r = [y->created compare: x->created];
		else if ([k isEqualToString: @"dateLastOpened"]) r = [y->opened compare: x->opened]; else if ([k isEqualToString: @"dateAdded"]) r = [y->added compare: x->added];
		else if ([k isEqualToString: @"size"]) r = x->size > y->size ? NSOrderedAscending : x->size < y->size ? NSOrderedDescending : NSOrderedSame;
		else if ([k isEqualToString: @"label"]) { NSArray *tx = nil, *ty = nil; [[NSURL fileURLWithPath: x->path] getResourceValue: &tx forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; [[NSURL fileURLWithPath: y->path] getResourceValue: &ty forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; r = [(tx.firstObject ?: @"~") localizedStandardCompare: (ty.firstObject ?: @"~")]; }
		return r ?: [x->name localizedStandardCompare: y->name]; }];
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
	/* a plain text document: its icon is a thumbnail of the text (Quick Look's), a white rounded page with the beginning of the text at the scale of a letter page (612 pt wide) in the page's size, so a two byte file is a white page with a speck (measured on the Mac VM 26.7.2: 42 x 56 pt at 64, corner radius 5, soft shadow; the type icon with the lines of text is what Get Info shows) */
	BOOL plain = points >= 32 && !skipThumb && !app && !image && uti.length && conforms && conforms((__bridge CFStringRef)uti, CFSTR("public.plain-text")) && !(size > 4 * 1024 * 1024);       /* the list and column views (16 pt) and Get Info keep the type icon, as the Mac VM */
	if (plain) {
		__weak FCEntry *wt = self; NSString *p = path;
		dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
			NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath: p]; NSData *d = [fh readDataOfLength: 3000]; [fh closeFile]; NSString *txt = d.length ? [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] ?: [[NSString alloc] initWithData: d encoding: NSISOLatin1StringEncoding] : @"";
			dispatch_async(dispatch_get_main_queue(), ^{ FCEntry *s = wt; if (s) { s->icon = FCTextPageImage(txt, NSMakeSize(points * 0.875 * 0.75, points * 0.875), YES); s->thumb = YES; s->textPage = YES; s->thumbText = txt; if (changed) changed(); } });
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
NSString *FCListDateStringRelative(NSDate *d, BOOL relative) { static NSDateFormatter *f; if (relative) return FCListDateString(d); if (!f) f = Formatter(NSDateFormatterMediumStyle, NSDateFormatterShortStyle, NO); return d ? [f stringFromDate: d] : @"--"; }
NSString *FCLongDateString(NSDate *d) { static NSDateFormatter *f; if (!f) f = Formatter(NSDateFormatterLongStyle, NSDateFormatterShortStyle, NO); return d ? [f stringFromDate: d] : @"--"; }
NSString *FCRelativeDateString(NSDate *d)
{
	/* Get Info's "Modified:" and the gallery inspector's Created / Modified (measured on the Mac VM 26.7.2, locale en_US@rg=gb): "Today, 12:16" and "Yesterday, 12:16" (relative, date style SHORT: "Today at 12:16" is what the medium and long styles give), every other day the long date: "4 December 2026 at 08:53" */
	static NSDateFormatter *dayRel, *dayLong, *shortRel, *longShort; if (!dayRel) { dayRel = Formatter(NSDateFormatterLongStyle, NSDateFormatterNoStyle, YES); dayLong = Formatter(NSDateFormatterLongStyle, NSDateFormatterNoStyle, NO); shortRel = Formatter(NSDateFormatterShortStyle, NSDateFormatterShortStyle, YES); longShort = Formatter(NSDateFormatterLongStyle, NSDateFormatterShortStyle, NO); }
	if (!d) return @"--";
	return [[dayRel stringFromDate: d] isEqualToString: [dayLong stringFromDate: d]] ? [longShort stringFromDate: d] : [shortRel stringFromDate: d];
}
NSString *FCListKindString(NSString *path) { NSString *k = FCKindOfPath(path); return [k isEqualToString: @"Plain Text Document"] ? @"Plain Text" : k; }

/* ---- Group By: the sections of a list (title, entries), in the order the real Finder shows them: names and kinds alphabetically, dates and sizes newest / largest first ---- */
static NSString *DateBucket(NSDate *d, NSInteger *rank)
{
	NSCalendar *cal = NSCalendar.currentCalendar; NSDate *now = [NSDate date]; NSInteger days = [cal components: NSCalendarUnitDay fromDate: [cal startOfDayForDate: d] toDate: [cal startOfDayForDate: now] options: 0].day;
	if (days <= 0) { *rank = 0; return @"Today"; } if (days == 1) { *rank = 1; return @"Yesterday"; } if (days <= 7) { *rank = 2; return @"Previous 7 Days"; } if (days <= 30) { *rank = 3; return @"Previous 30 Days"; }
	NSDateComponents *c = [cal components: NSCalendarUnitYear | NSCalendarUnitMonth fromDate: d], *n = [cal components: NSCalendarUnitYear fromDate: now]; NSDateFormatter *f = [NSDateFormatter new];
	if (c.year == n.year) { f.dateFormat = @"MMMM"; *rank = 100 + (NSInteger)(12 - c.month); return [f stringFromDate: d]; } *rank = 1000 + (NSInteger)(3000 - c.year); return [NSString stringWithFormat: @"%ld", (long)c.year];
}
/* Group By Kind and the desktop's stacks use these titles (Mac VM 26.7.2: a folder of text files, a picture and two folders shows "Folders", "Documents", "Images"); the rank is the order of the groups */
#define CONF(u) (uti.length && conforms && conforms((__bridge CFStringRef)uti, CFSTR(u)))
NSString *FCKindGroupTitle(NSString *path, NSInteger *rank)
{
	NSInteger r = 90; NSString *t = @"Other"; NSString *ext = path.pathExtension.lowercaseString; NSString *uti = nil; [[NSURL fileURLWithPath: path] getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
	Boolean (*conforms)(CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeConformsTo");
	if ([ext isEqualToString: @"app"]) { t = @"Applications"; r = 1; } else if (FCPathIsFolderLike(path)) { t = @"Folders"; r = 0; }
	else if ([@[ @"pdf" ] containsObject: ext] || CONF("com.adobe.pdf")) { t = @"PDF Documents"; r = 3; }
	else if ([@[ @"xls", @"xlsx", @"numbers", @"ods" ] containsObject: ext]) { t = @"Spreadsheets"; r = 4; }
	else if ([@[ @"ppt", @"pptx", @"key", @"odp" ] containsObject: ext]) { t = @"Presentations"; r = 5; }
	else if ([@[ @"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"bmp", @"heic", @"webp", @"ico", @"icns", @"svg" ] containsObject: ext] || CONF("public.image")) { t = @"Images"; r = 6; }
	else if ([@[ @"mov", @"mp4", @"m4v", @"avi", @"mkv", @"webm" ] containsObject: ext] || CONF("public.movie")) { t = @"Movies"; r = 7; }
	else if ([@[ @"mp3", @"m4a", @"aac", @"wav", @"aif", @"aiff", @"flac", @"ogg" ] containsObject: ext] || CONF("public.audio")) { t = @"Music"; r = 8; }
	else if ([@[ @"zip", @"tar", @"gz", @"tgz", @"bz2", @"xz", @"7z", @"rar", @"dmg" ] containsObject: ext]) { t = @"Archives"; r = 9; }
	else if ([@[ @"txt", @"rtf", @"doc", @"docx", @"pages", @"odt", @"md", @"html", @"htm", @"xml", @"json", @"log", @"c", @"h", @"m", @"py", @"sh", @"csv", @"tsv" ] containsObject: ext] || CONF("public.text") || CONF("public.content")) { t = @"Documents"; r = 2; }
	if (rank) *rank = r; return t;
}
#undef CONF
NSArray<NSDictionary *> *FCGroupEntries(NSArray<FCEntry *> *entries, NSString *key)
{
	key = FCSortKeyName(key); if (!key.length || [key isEqualToString: @"none"]) return nil; NSMutableDictionary *by = [NSMutableDictionary dictionary], *rank = [NSMutableDictionary dictionary];
	for (FCEntry *e in entries) {
		NSString *t; NSInteger r = 0;
		if ([key isEqualToString: @"name"]) { unichar c = e->name.length ? [e->name characterAtIndex: 0] : '#'; NSString *u = [[NSString stringWithCharacters: &c length: 1] uppercaseString]; t = [u rangeOfCharacterFromSet: NSCharacterSet.letterCharacterSet].length ? u : @"#"; }
		else if ([key isEqualToString: @"kind"] || [key isEqualToString: @"application"]) t = FCKindGroupTitle(e->path, &r);
		else if ([key isEqualToString: @"dateModified"]) t = DateBucket(e->modified, &r); else if ([key isEqualToString: @"dateCreated"]) t = DateBucket(e->created, &r);
		else if ([key isEqualToString: @"dateLastOpened"]) t = DateBucket(e->opened, &r); else if ([key isEqualToString: @"dateAdded"]) t = DateBucket(e->added, &r);
		else if ([key isEqualToString: @"size"]) { unsigned long long z = e->size; BOOL dir = FCPathIsFolderLike(e->path); NSArray *lim = @[ @10000ULL, @100000ULL, @1000000ULL, @10000000ULL, @100000000ULL, @1000000000ULL ]; NSArray *nm = @[ @"0 – 10 KB", @"10 – 100 KB", @"100 KB – 1 MB", @"1 – 10 MB", @"10 – 100 MB", @"100 MB – 1 GB", @"Over 1 GB" ]; NSUInteger i = 0; while (i < lim.count && z >= [lim[i] unsignedLongLongValue]) i++; t = dir ? @"Folders" : nm[i]; r = dir ? 100 : (NSInteger)(10 - i); }
		else if ([key isEqualToString: @"label"]) { NSArray *tg = nil; [[NSURL fileURLWithPath: e->path] getResourceValue: &tg forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; t = tg.firstObject ?: @"No Tags"; r = tg.count ? 0 : 1; }
		else t = @"";
		NSMutableArray *a = by[t]; if (!a) { a = [NSMutableArray array]; by[t] = a; rank[t] = @(r); } [a addObject: e];
	}
	NSArray *titles = [by.allKeys sortedArrayUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { NSComparisonResult c = [rank[x] compare: rank[y]]; return c ?: [x localizedStandardCompare: y]; }];
	NSMutableArray *out = [NSMutableArray array]; for (NSString *t in titles) [out addObject: @{ @"title": t, @"entries": by[t] }]; return out;
}
