/* File operations of the Finder: names that do not collide, new folder, duplicate, alias, trash, rename, copy and move, kind and size strings. */
#import "FCCommon.h"
#import "FCEntry.h"
#import <objc/message.h>
#include <dlfcn.h>
#include <sys/stat.h>

NSString *FCUniqueName(NSString *dir, NSString *name, NSString *suffix)
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *base = name.stringByDeletingPathExtension, *ext = name.pathExtension;
	NSString *stem = suffix.length ? [base stringByAppendingFormat: @" %@", suffix] : base;
	NSString *first = suffix.length ? (ext.length ? [stem stringByAppendingPathExtension: ext] : stem) : name;
	if (![fm fileExistsAtPath: [dir stringByAppendingPathComponent: first]]) return first;
	for (int n = 2;; n++) { NSString *c = ext.length ? [[stem stringByAppendingFormat: @" %d", n] stringByAppendingPathExtension: ext] : [stem stringByAppendingFormat: @" %d", n]; if (![fm fileExistsAtPath: [dir stringByAppendingPathComponent: c]]) return c; }
}
NSString *FCNewFolderIn(NSString *dir)
{
	if ([dir hasPrefix: @"fc:"]) return nil;
	NSString *n = FCUniqueName(dir, @"untitled folder", nil), *p = [dir stringByAppendingPathComponent: n];
	return [[NSFileManager defaultManager] createDirectoryAtPath: p withIntermediateDirectories: NO attributes: nil error: NULL] ? p : nil;
}
NSArray<NSString *> *FCCopyPaths(NSArray<NSString *> *paths, NSString *dest, BOOL move)
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSMutableArray *out = [NSMutableArray array];
	for (NSString *p in paths) {
		NSString *n = p.lastPathComponent, *to = [dest stringByAppendingPathComponent: n];
		if ([p.stringByDeletingLastPathComponent isEqualToString: dest]) { if (move) continue; to = [dest stringByAppendingPathComponent: FCUniqueName(dest, n, @"copy")]; }
		else if ([fm fileExistsAtPath: to]) to = [dest stringByAppendingPathComponent: FCUniqueName(dest, n, nil)];
		BOOL ok = move ? [fm moveItemAtPath: p toPath: to error: NULL] : [fm copyItemAtPath: p toPath: to error: NULL]; if (ok) [out addObject: to];
	}
	return out;
}
NSArray<NSString *> *FCDuplicatePaths(NSArray<NSString *> *paths)
{
	NSMutableArray *out = [NSMutableArray array]; for (NSString *p in paths) [out addObjectsFromArray: FCCopyPaths(@[ p ], p.stringByDeletingLastPathComponent, NO)]; return out;
}
NSString *FCMakeAliasOf(NSString *path)
{
	NSString *dir = path.stringByDeletingLastPathComponent, *n = FCUniqueName(dir, path.lastPathComponent, @"alias"), *to = [dir stringByAppendingPathComponent: n];
	NSData *bm = [[NSURL fileURLWithPath: path] bookmarkDataWithOptions: NSURLBookmarkCreationSuitableForBookmarkFile includingResourceValuesForKeys: nil relativeToURL: nil error: NULL]; if (!bm) return nil;
	return [NSURL writeBookmarkData: bm toURL: [NSURL fileURLWithPath: to] options: NSURLBookmarkCreationSuitableForBookmarkFile error: NULL] ? to : nil;
}
/* Move to Trash keeps where an item came from for Put Back, as the real Finder does: the Trash folder's .DS_Store has ptbL (the original folder, without the leading slash) and ptbN (the original name) for the item's name there */
BOOL FCTrashPaths(NSArray<NSString *> *paths)
{
	BOOL all = YES; NSFileManager *fm = [NSFileManager defaultManager]; NSString *trash = [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"]; FCDSStore *ds = nil;
	for (NSString *p in paths) {
		NSURL *res = nil; NSError *e = nil; NSString *now = nil;
		if ([fm trashItemAtURL: [NSURL fileURLWithPath: p] resultingItemURL: &res error: &e]) now = res.path;
		else { [fm createDirectoryAtPath: trash withIntermediateDirectories: YES attributes: nil error: NULL];       /* no trash service: the folder itself */
			NSString *to = [trash stringByAppendingPathComponent: FCUniqueName(trash, p.lastPathComponent, nil)]; if ([fm moveItemAtPath: p toPath: to error: NULL]) now = to; else all = NO; }
		if (now.length && [now.stringByDeletingLastPathComponent isEqualToString: trash]) { if (!ds) ds = [FCDSStore storeForFolder: trash]; NSString *dir = p.stringByDeletingLastPathComponent; if ([dir hasPrefix: @"/"]) dir = [dir substringFromIndex: 1];
			[ds setValue: dir type: @"ustr" forName: now.lastPathComponent sid: @"ptbL"]; [ds setValue: p.lastPathComponent type: @"ustr" forName: now.lastPathComponent sid: @"ptbN"]; }
	}
	[ds write]; return all;
}
/* Put Back: every item that is in the Trash and has its record goes back to its folder (under a new name when that one is taken); the others are left; returns where they went */
NSArray<NSString *> *FCPutBackPaths(NSArray<NSString *> *paths)
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *trash = [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"]; FCDSStore *ds = [FCDSStore storeForFolder: trash]; NSMutableArray *out = [NSMutableArray array];
	for (NSString *p in paths) {
		if (![p.stringByDeletingLastPathComponent isEqualToString: trash]) continue; NSString *name = p.lastPathComponent, *dir = [ds valueForName: name sid: @"ptbL"], *orig = [ds valueForName: name sid: @"ptbN"]; if (![dir isKindOfClass: [NSString class]]) continue;
		NSString *d = [@"/" stringByAppendingString: dir]; BOOL isdir = NO; if (![fm fileExistsAtPath: d isDirectory: &isdir] || !isdir) continue;
		NSString *to = [d stringByAppendingPathComponent: FCUniqueName(d, [orig isKindOfClass: [NSString class]] && orig.length ? orig : name, nil)]; if ([fm moveItemAtPath: p toPath: to error: NULL]) { [out addObject: to]; [ds removeName: name sid: @"ptbL"]; [ds removeName: name sid: @"ptbN"]; }
	}
	[ds write]; return out;
}
BOOL FCPathInTrash(NSString *p) { return [p hasPrefix: [[NSHomeDirectory() stringByAppendingPathComponent: @".Trash"] stringByAppendingString: @"/"]]; }
BOOL FCEmptyTrash(void)
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *trash = [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"]; BOOL all = YES;
	for (NSString *n in [fm contentsOfDirectoryAtPath: trash error: NULL]) if (![fm removeItemAtPath: [trash stringByAppendingPathComponent: n] error: NULL]) all = NO;
	return all;
}
NSString *FCRenamePath(NSString *path, NSString *newName)
{
	if (!newName.length || [newName containsString: @"/"] || [newName isEqualToString: path.lastPathComponent]) return nil;
	NSString *to = [path.stringByDeletingLastPathComponent stringByAppendingPathComponent: newName]; if ([[NSFileManager defaultManager] fileExistsAtPath: to]) return nil;
	return [[NSFileManager defaultManager] moveItemAtPath: path toPath: to error: NULL] ? to : nil;
}
NSString *FCKindOfPath(NSString *path)
{
	NSURL *u = [NSURL fileURLWithPath: path]; NSNumber *dir = nil; [u getResourceValue: &dir forKey: NSURLIsDirectoryKey error: NULL];
	if ([path.pathExtension isEqualToString: @"app"]) return @"Application";
	if (dir.boolValue) return @"Folder";
	/* the Kind of Get Info and of the list: Launch Services' localized description ("Plain Text Document", "CSV Document"); UTTypeCopyDescription alone says "text" and "comma-separated values" (measured on the Mac VM, where the real Finder shows the former) */
	NSString *loc = nil; [u getResourceValue: &loc forKey: @"NSURLLocalizedTypeDescriptionKey" error: NULL]; if (![loc isKindOfClass: [NSString class]]) loc = nil;
	NSString *uti = nil; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
	if (!uti.length && path.pathExtension.length) { CFStringRef (*pref)(CFStringRef, CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCreatePreferredIdentifierForTag"); if (pref) uti = CFBridgingRelease(pref(CFSTR("public.filename-extension"), (__bridge CFStringRef)path.pathExtension, CFSTR("public.data"))); }
	CFStringRef (*desc)(CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCopyDescription"); NSString *d = uti.length && desc ? CFBridgingRelease(desc((__bridge CFStringRef)uti)) : nil;
	/* a system whose Launch Services database has no kind string for the type gives nothing, or the type's bare description ("text", "comma-separated values"): the Mac VM's kinds of the same files (Finder's `kind of`, 2026-12-07: txt md json sh py swift c = "Plain Text Document", csv = "CSV Document") */
	Boolean (*conforms)(CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeConformsTo");
	/* ISO 45: with claims in the Launch Services database the localized description of a .txt became the claim's CFBundleTypeName of TextEdit, "NSStringPboardType" (a pasteboard type name, never a kind: the Mac's
	 * kind comes from the type's own description); such a name counts as no kind string at all */
	BOOL legacyName = [loc hasPrefix: @"NS"] && [loc hasSuffix: @"PboardType"];
	if ((!loc.length || legacyName || (d.length && [loc isEqualToString: d])) && uti.length && conforms) {
		if (conforms((__bridge CFStringRef)uti, CFSTR("public.comma-separated-values-text"))) return @"CSV Document";
		if (conforms((__bridge CFStringRef)uti, CFSTR("public.plain-text"))) return @"Plain Text Document";
	}
	if (loc.length && !legacyName) return loc;
	if (d.length) return d; return path.pathExtension.length ? [NSString stringWithFormat: @"%@ document", path.pathExtension.uppercaseString] : @"Document";
}
/* test aid "kinds": the sources of a kind string for each path (space separated, no spaces in names) -> /tmp/kinds.txt */
void FCKindsProbe(NSString *paths)
{
	NSMutableString *o = [NSMutableString string];
	for (NSString *path in [paths componentsSeparatedByString: @" "]) {
		if (!path.length) continue; NSURL *u = [NSURL fileURLWithPath: path]; NSString *loc = nil, *uti = nil; [u getResourceValue: &loc forKey: @"NSURLLocalizedTypeDescriptionKey" error: NULL]; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
		CFStringRef (*desc)(CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCopyDescription"); NSString *d = uti.length && desc ? CFBridgingRelease(desc((__bridge CFStringRef)uti)) : nil;
		int (*lsk)(CFURLRef, CFStringRef *) = dlsym(RTLD_DEFAULT, "LSCopyKindStringForURL"); CFStringRef ks = NULL; int kr = lsk ? lsk((__bridge CFURLRef)u, &ks) : -1; NSString *k = CFBridgingRelease(ks);
		id ut = uti.length ? [NSClassFromString(@"UTType") performSelector: NSSelectorFromString(@"typeWithIdentifier:") withObject: uti] : nil; NSString *ld = [ut respondsToSelector: NSSelectorFromString(@"localizedDescription")] ? [ut valueForKey: @"localizedDescription"] : nil;
		[o appendFormat: @"%@\n  uti=%@\n  NSURLLocalizedTypeDescriptionKey=%@\n  UTTypeCopyDescription=%@\n  UTType.localizedDescription=%@\n  LSCopyKindStringForURL(%@)=%@\n  FCKindOfPath=%@ FCListKindString=%@\n", path, uti, loc, d, ld, lsk ? @"found" : @"missing", k, FCKindOfPath(path), FCListKindString(path)];
	}
	[o writeToFile: @"/tmp/kinds.txt" atomically: YES encoding: NSUTF8StringEncoding error: NULL];
}
/* test aid "utitime PATH...": the cost of what AppKit's Services menu does for a selected file (-[_NSMenuContext utisForURLs:error:]: NSURLTypeIdentifierKey of each URL, on a high priority global queue,
 * while the main thread waits at most NSServicesTimeoutForLoadingFileUTIs = 0.2 s, then gives the file types up: no service with NSSendFileTypes qualifies).  Appends to /tmp/utitime.txt: the first call in this
 * process, a repeated call, and the same on a global queue with the time until the block starts */
void FCUTITime(NSString *paths)
{
	NSMutableString *o = [NSMutableString stringWithFormat: @"utitime %@ pid %d\n", [NSDate date], getpid()];
	for (NSString *path in [paths componentsSeparatedByString: @" "]) {
		if (!path.length) continue; NSURL *u = [NSURL fileURLWithPath: path];
		for (int k = 0; k < 3; k++) {
			CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent(); NSString *uti = nil; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
			[o appendFormat: @"  %@ main thread call %d: %.1f ms -> %@\n", path.lastPathComponent, k, (CFAbsoluteTimeGetCurrent() - t0) * 1000, uti];
		}
		NSURL *u2 = [NSURL fileURLWithPath: path]; dispatch_semaphore_t sem = dispatch_semaphore_create(0);
		__block double started = 0, done = 0; __block NSString *q = nil; CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
		dispatch_async(dispatch_get_global_queue(2, 2), ^{ started = (CFAbsoluteTimeGetCurrent() - t0) * 1000; NSString *x = nil; [u2 getResourceValue: &x forKey: NSURLTypeIdentifierKey error: NULL]; q = x; done = (CFAbsoluteTimeGetCurrent() - t0) * 1000; dispatch_semaphore_signal(sem); });
		long to = dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC));
		[o appendFormat: @"  %@ global queue: started after %.1f ms, done after %.1f ms%@ -> %@\n", path.lastPathComponent, started, done, to ? @" (TIMEOUT 3 s)" : @"", q];
	}
	/* the wait itself, as -[_NSMenuContext _concurrentPortionOfQualify...] does it (decompiled): an NSCondition, the work on the high priority global queue, the main thread waits for it in a loop up to 0.2 s */
	for (int k = 0; k < 5; k++) {
		NSArray *urls = [NSArray arrayWithObject: [NSURL fileURLWithPath: [[paths componentsSeparatedByString: @" "] firstObject]]]; NSCondition *cond = [[NSCondition alloc] init]; __block NSSet *res = nil; CFAbsoluteTime t0 = CFAbsoluteTimeGetCurrent();
		dispatch_async(dispatch_get_global_queue(2, 2), ^{ NSMutableSet *set = [NSMutableSet set]; for (NSURL *x in urls) { NSString *t = nil; [x getResourceValue: &t forKey: NSURLTypeIdentifierKey error: NULL]; if (t) [set addObject: t]; } [cond lock]; res = set; [cond signal]; [cond unlock]; });
		NSDate *limit = [NSDate dateWithTimeIntervalSinceNow: 0.2]; int rounds = 0; [cond lock];
		while (res == nil) { if ([limit timeIntervalSinceNow] <= 0) break; [cond waitUntilDate: limit]; rounds++; }
		BOOL got = res != nil; [cond unlock];
		[o appendFormat: @"  condition wait %d: %.1f ms, %d wakeups, %@\n", k, (CFAbsoluteTimeGetCurrent() - t0) * 1000, rounds, got ? @"loaded" : @"TIMED OUT (0.2 s)"];
	}
	NSString *old = [NSString stringWithContentsOfFile: @"/tmp/utitime.txt" encoding: NSUTF8StringEncoding error: NULL];
	[[(old ?: @"") stringByAppendingString: o] writeToFile: @"/tmp/utitime.txt" atomically: NO encoding: NSUTF8StringEncoding error: NULL];
}
/* test aid "imgprobe BUNDLE NAME...": what a bundle's asset catalogue gives for the names (size, representations, pixels with alpha when drawn) -> /tmp/imgprobe.txt (the Quick Look panel's close and full screen buttons: QuickLookUI's Assets.car) */
void FCImgProbe(NSString *arg)
{
	NSArray *a = [arg componentsSeparatedByString: @" "]; NSMutableString *o = [NSMutableString string]; if (a.count < 2) return; NSBundle *b = [NSBundle bundleWithPath: a[0]]; [o appendFormat: @"bundle %@ -> %@\n", a[0], b];
	for (NSUInteger i = 1; i < a.count; i++) {
		NSString *n = a[i]; if (!n.length) continue;
		if ([n hasPrefix: @"+"]) {       /* "+Class.selector": a class method that returns an image (QuickLookUI's QLPreviewWindowCloseButtonCell buttonImage) */
			NSArray *cs = [[n substringFromIndex: 1] componentsSeparatedByString: @"."]; Class C = cs.count == 2 ? NSClassFromString(cs[0]) : nil; SEL sl = cs.count == 2 ? NSSelectorFromString(cs[1]) : NULL;
			id r = C && sl && [C respondsToSelector: sl] ? ((id (*)(id, SEL))objc_msgSend)(C, sl) : nil; [o appendFormat: @"%@: class %@ -> %@ (%@)\n", n, C, r, r ? [r class] : nil]; continue; }
		id im = ((id (*)(id, SEL, id))objc_msgSend)(b, NSSelectorFromString(@"imageForResource:"), n);
		if (!im) im = ((id (*)(id, SEL, id))objc_msgSend)(NSClassFromString(@"NSImage"), NSSelectorFromString(@"imageNamed:"), n);
		[o appendFormat: @"%@: image %@", n, im]; if (!im) { [o appendString: @"\n"]; continue; }
		NSSize s = ((NSSize (*)(id, SEL))objc_msgSend)(im, NSSelectorFromString(@"size")); [o appendFormat: @" size %gx%g template %d reps %lu", s.width, s.height, (int)[[im valueForKey: @"template"] boolValue], (unsigned long)[[im valueForKey: @"representations"] count]];
		CGImageRef cg = ((CGImageRef (*)(id, SEL, NSRect *, id, id))objc_msgSend)(im, NSSelectorFromString(@"CGImageForProposedRect:context:hints:"), NULL, nil, nil);
		if (!cg) { [o appendString: @" no CGImage\n"]; continue; }
		size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); unsigned char *px = calloc(w * h, 4);
		CGContextRef cx = CGBitmapContextCreate(px, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(cx, CGRectMake(0, 0, w, h), cg); CGContextRelease(cx); CGColorSpaceRelease(cs);
		long cnt = 0, dark = 0; for (size_t k = 0; k < w * h; k++) { unsigned char *q = px + k * 4; if (q[3] > 16) { cnt++; if (q[0] + q[1] + q[2] < 300) dark++; } } free(px);
		[o appendFormat: @" CGImage %zux%zu: %ld pixels with alpha, %ld dark\n", w, h, cnt, dark];
	}
	[o writeToFile: @"/tmp/imgprobe.txt" atomically: YES encoding: NSUTF8StringEncoding error: NULL];
}
/* test aid "viewtree CLASS": the controls (NSButton and the like) in the view tree of every window whose class name contains CLASS, with the cell, its image, the frame, hidden / alpha and the chain of superviews -> /tmp/viewtree.txt (the Quick Look panel: QLPreviewPanel) */
extern unsigned long CGImageGetTypeID(void);
static void FCTreeWalk(NSView *v, int depth, NSMutableString *o)
{
	BOOL ctl = [v isKindOfClass: [NSControl class]]; id cell = ctl ? ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"cell")) : nil; id img = [v respondsToSelector: NSSelectorFromString(@"image")] ? ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"image")) : nil;
	[o appendFormat: @"%*s%@ frame %@ hidden %d alpha %.2f%@", depth * 2, "", NSStringFromClass([v class]), NSStringFromRect(v.frame), (int)v.isHidden, [[v valueForKey: @"alphaValue"] doubleValue], ctl ? [NSString stringWithFormat: @" cell %@ image %@ title '%@' enabled %d", NSStringFromClass([cell class]), img, [(NSControl *)v stringValue], (int)[(NSControl *)v isEnabled]] : @""];
	if (ctl && [v isKindOfClass: [NSButton class]]) { NSButton *bt = (NSButton *)v; [o appendFormat: @" bezel %ld imagePosition %ld template %d alternate %@", (long)bt.bezelStyle, (long)bt.imagePosition, (int)[[img valueForKey: @"template"] boolValue], [bt valueForKey: @"alternateImage"]]; }
	{ id ly = ((id (*)(id, SEL))objc_msgSend)(v, NSSelectorFromString(@"layer")); id ct = ly ? [ly valueForKey: @"contents"] : nil; id fl = ly ? [ly valueForKey: @"compositingFilter"] : nil; if (ly && (ct || fl || [NSStringFromClass([v class]) containsString: @"ImageView"])) [o appendFormat: @" || layer contents %@ filter %@ opacity %@ bounds %@", ct ? NSStringFromClass([ct class]) : @"nil", fl, [ly valueForKey: @"opacity"], [ly valueForKey: @"bounds"]];
	  if (ct && CFGetTypeID((__bridge CFTypeRef)ct) == CGImageGetTypeID()) { CGImageRef ci = (__bridge CGImageRef)ct; size_t w = CGImageGetWidth(ci), h = CGImageGetHeight(ci); [o appendFormat: @" CGImage %zux%zu", w, h]; unsigned char *px = calloc(w * h, 4); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef cx = CGBitmapContextCreate(px, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(cx, CGRectMake(0, 0, w, h), ci); long n = 0, sr = 0; for (size_t k = 0; k < w * h; k++) if (px[k * 4 + 3] > 16) { n++; sr += px[k * 4]; } [o appendFormat: @" %ld pixels with alpha, mean red %ld", n, n ? sr / n : 0]; CGContextRelease(cx); CGColorSpaceRelease(cs); free(px); } }
	if ([v isKindOfClass: [NSTextField class]]) {      /* the ink a text field draws with: the colour object and what it resolves to under the view's own appearance (Dark: white-ish; Light: black-ish) */
		NSTextField *tf = (NSTextField *)v; NSColor *tc = tf.textColor; id ap = [v valueForKey: @"effectiveAppearance"]; __block CGFloat c0 = -1, c1 = -1, c2 = -1, c3 = -1;
		((void (*)(id, SEL, void (^)(void)))objc_msgSend)(ap, NSSelectorFromString(@"performAsCurrentDrawingAppearance:"), ^{ NSColor *r = [tc colorUsingColorSpace: NSColorSpace.sRGBColorSpace]; c0 = r.redComponent; c1 = r.greenComponent; c2 = r.blueComponent; c3 = [[r valueForKey: @"alphaComponent"] doubleValue]; });
		[o appendFormat: @" || TEXT '%@' color %@ resolved %.2f %.2f %.2f a %.2f under %@", [tf.stringValue substringToIndex: MIN((NSUInteger)12, tf.stringValue.length)], tc, c0, c1, c2, c3, [ap valueForKey: @"name"]]; }
	if ([v isKindOfClass: [NSTextField class]]) {      /* the layers AppKit draws a text field into: its content layer's format, tint colour, filter and the pixels (mean red of the pixels with alpha, premultiplied) */
		id vl = [v valueForKey: @"layer"]; for (id sl in [vl valueForKey: @"sublayers"]) { id ct = [sl valueForKey: @"contents"]; id fmt = [sl valueForKey: @"contentsFormat"]; id mc = nil; @try { mc = [sl valueForKey: @"contentsMultiplyColor"]; } @catch (id e) {}
			[o appendFormat: @" || SUB %@ format %@ multiply %@ filter %@ bg %@ contents %@", NSStringFromClass([sl class]), fmt, mc, [sl valueForKey: @"compositingFilter"], [sl valueForKey: @"backgroundColor"], ct ? NSStringFromClass([ct class]) : @"nil"];
			if (ct && CFGetTypeID((__bridge CFTypeRef)ct) != CGImageGetTypeID()) [o appendFormat: @" DESC %@", [(__bridge_transfer id)CFCopyDescription((__bridge CFTypeRef)ct) substringToIndex: MIN((NSUInteger)400, [(__bridge_transfer id)CFCopyDescription((__bridge CFTypeRef)ct) length])]];
			if (ct && CFGetTypeID((__bridge CFTypeRef)ct) == CGImageGetTypeID()) { CGImageRef ci = (__bridge CGImageRef)ct; size_t w = CGImageGetWidth(ci), h = CGImageGetHeight(ci); unsigned char *px = calloc(w * h, 4); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef cx = CGBitmapContextCreate(px, w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast); CGContextDrawImage(cx, CGRectMake(0, 0, w, h), ci); long n = 0, sr = 0, sa = 0; for (size_t k = 0; k < w * h; k++) if (px[k * 4 + 3] > 16) { n++; sr += px[k * 4]; sa += px[k * 4 + 3]; } [o appendFormat: @" CGImage %zux%zu bpp %zu alphaInfo %u: %ld pixels with alpha, mean red %ld mean alpha %ld", w, h, CGImageGetBitsPerPixel(ci), (unsigned)CGImageGetAlphaInfo(ci), n, n ? sr / n : 0, n ? sa / n : 0]; CGContextRelease(cx); CGColorSpaceRelease(cs); free(px); } } }
	[o appendString: @"\n"]; if (depth < 12) for (NSView *c in v.subviews) FCTreeWalk(c, depth + 1, o);
}
void FCViewTree(NSString *cls)
{
	NSMutableString *o = [NSMutableString string];
	for (NSWindow *w in NSApp.windows) { if (cls.length && [NSStringFromClass([w class]) rangeOfString: cls].location == NSNotFound) continue; [o appendFormat: @"=== window %@ frame %@ visible %d level %ld\n", NSStringFromClass([w class]), NSStringFromRect(w.frame), (int)w.isVisible, (long)w.level];
		NSView *top = w.contentView.superview ?: w.contentView; FCTreeWalk(top, 0, o); }
	[o writeToFile: @"/tmp/viewtree.txt" atomically: YES encoding: NSUTF8StringEncoding error: NULL];
}
NSString *FCSizeString(unsigned long long b)
{
	if (b < 1000) return [NSString stringWithFormat: @"%llu bytes", b]; double v = b; const char *u[] = { "KB", "MB", "GB", "TB" }; int i = -1; while (v >= 1000 && i < 3) { v /= 1000; i++; }
	return [NSString stringWithFormat: v < 10 ? @"%.1f %s" : @"%.0f %s", v, u[i]];
}
BOOL FCPathIsFolderLike(NSString *path)
{
	NSNumber *dir = nil, *pkg = nil; NSURL *u = [NSURL fileURLWithPath: path]; [u getResourceValue: &dir forKey: NSURLIsDirectoryKey error: NULL]; [u getResourceValue: &pkg forKey: NSURLIsPackageKey error: NULL];
	return dir.boolValue && !pkg.boolValue && ![path.pathExtension isEqualToString: @"app"];
}

NSArray<NSString *> *FCPathsOfDrag(id<NSDraggingInfo> info)
{
	NSArray *urls = [[info draggingPasteboard] readObjectsForClasses: @[ [NSURL class] ] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }]; NSMutableArray *p = [NSMutableArray array]; for (NSURL *u in urls) [p addObject: u.path]; return p;
}
static BOOL SameVolume(NSString *a, NSString *b) { struct stat sa, sb; return !stat(a.fileSystemRepresentation, &sa) && !stat(b.fileSystemRepresentation, &sb) && sa.st_dev == sb.st_dev; }
NSDragOperation FCDropOperation(id<NSDraggingInfo> info, NSString *dest)
{
	if ([dest hasPrefix: @"fc:"]) return NSDragOperationNone;       /* Recents, tags ...: not a place to drop into */
	NSArray *paths = FCPathsOfDrag(info); if (!paths.count || !FCPathIsFolderLike(dest)) return NSDragOperationNone;
	for (NSString *p in paths) if ([dest isEqualToString: p] || [dest hasPrefix: [p stringByAppendingString: @"/"]]) return NSDragOperationNone;       /* not into itself */
	/* the Finder's modifiers (macOS Help, "Move or copy items"): Option copies, Command moves (also to another volume), nothing moves on the same volume and copies to another one */
	NSEventModifierFlags mods = [NSEvent modifierFlags];
	if ((mods & NSEventModifierFlagOption) && (mods & NSEventModifierFlagCommand)) return (NSDragOperation)2;       /* Option-Command: an alias is made in the folder (NSDragOperationLink) */
	if (mods & NSEventModifierFlagOption) return NSDragOperationCopy;
	if (mods & NSEventModifierFlagCommand) return NSDragOperationMove;
	return SameVolume(paths[0], dest) ? NSDragOperationMove : NSDragOperationCopy;
}
BOOL FCPerformDrop(id<NSDraggingInfo> info, NSString *dest)
{
	NSDragOperation op = FCDropOperation(info, dest); if (op == NSDragOperationNone) return NO; NSArray *paths = FCPathsOfDrag(info);
	if (op == (NSDragOperation)2) { NSMutableArray *al = [NSMutableArray array]; for (NSString *p in paths) { NSString *a = FCMakeAliasOf(p); if (a) [al addObject: a]; } if ([dest isEqualToString: [paths[0] stringByDeletingLastPathComponent]]) return al.count > 0; return FCCopyPaths(al, dest, YES).count > 0; }
	NSArray *done = FCCopyPaths(paths, dest, op == NSDragOperationMove); return done.count > 0;
}
void FCStartDrag(NSView *view, NSArray<NSString *> *paths, NSArray<NSImage *> *images, NSArray *frames, NSEvent *event, id<NSDraggingSource> source)
{
	NSMutableArray *items = [NSMutableArray array];
	for (NSUInteger i = 0; i < paths.count; i++) { NSDraggingItem *di = [[NSDraggingItem alloc] initWithPasteboardWriter: [NSURL fileURLWithPath: paths[i]]]; NSImage *im = i < images.count && images[i] != (id)NSNull.null ? images[i] : nil; [di setDraggingFrame: [frames[i] rectValue] contents: im]; [items addObject: di]; }
	if (items.count) [view beginDraggingSessionWithItems: items event: event source: source];
}

/* ---- a confirmation that does not need a modal session ----
 * NSAlert's runModal came back at once with 0 on pearOS (no alert shown: /tmp/Finder.log "cmdEmptyTrash: alert answered 0"), so the Empty Trash and Delete Immediately questions would never be asked.  When the
 * alert gives neither of its two answers the same question is shown in a window of its own (the alert's layout: message in bold, text, buttons Cancel and the action with Return) and the action runs when its button is pressed. */
@interface FCConfirmController : NSObject { @public NSWindow *window; void (^action)(void); }
- (void)ok:(id)s; - (void)cancel:(id)s;
@end
static FCConfirmController *gConfirm;
@implementation FCConfirmController
- (void)finish:(BOOL)yes { NSWindow *w = window; window = nil; void (^a)(void) = action; action = nil; gConfirm = nil; [w close]; if (yes && a) a(); }
- (void)ok:(id)s { [self finish: YES]; }
- (void)cancel:(id)s { [self finish: NO]; }
@end
static void FCConfirmPanelNow(NSString *message, NSString *info, NSString *okTitle, void (^action)(void));
static void FCConfirmPanelBuild(NSString *message, NSString *info, NSString *okTitle, void (^action)(void));
void FCConfirmPanel(NSString *message, NSString *info, NSString *okTitle, void (^action)(void))
{
	/* a moment later: not while the alert that gave no answer is still being taken down */
	FCDebug(@"confirm panel: asked '%@'", message); void (^a)(void) = [action copy]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ FCConfirmPanelNow(message, info, okTitle, a); });
}
static void FCConfirmPanelNow(NSString *message, NSString *info, NSString *okTitle, void (^action)(void))
{
	FCDebug(@"confirm panel: opening (have one: %d)", gConfirm != nil); if (gConfirm) return; @try { FCConfirmPanelBuild(message, info, okTitle, action); } @catch (id e) { FCDebug(@"confirm panel: %@", e); gConfirm = nil; }
}
static void FCConfirmPanelBuild(NSString *message, NSString *info, NSString *okTitle, void (^action)(void))
{
	NSRect sf = NSScreen.mainScreen.frame; CGFloat W = 440, H = 150;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(round((sf.size.width - W) / 2), round(sf.size.height * 0.55), W, H) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.level = 3; w.title = @"";
	FCConfirmController *c = [FCConfirmController new]; c->window = w; c->action = [action copy]; gConfirm = c;
	NSTextField *m = [[NSTextField alloc] initWithFrame: NSMakeRect(88, H - 60, W - 108, 36)]; m.stringValue = [NSString stringWithFormat: @"%@", message ?: @""]; m.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; m.bordered = NO; m.drawsBackground = NO; m.editable = NO; [w.contentView addSubview: m];
	NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(88, H - 96, W - 108, 32)]; t.stringValue = [NSString stringWithFormat: @"%@", info ?: @""]; t.font = [NSFont systemFontOfSize: 11]; t.bordered = NO; t.drawsBackground = NO; t.editable = NO; [w.contentView addSubview: t];
	NSButton *ok = [NSButton buttonWithTitle: okTitle target: c action: @selector(ok:)]; ok.frame = NSMakeRect(W - 120, 16, 100, 28); @try { [ok setValue: @"\r" forKey: @"keyEquivalent"]; } @catch (id e) { FCDebug(@"confirm panel: keyEquivalent: %@", e); } [w.contentView addSubview: ok];
	NSButton *no = [NSButton buttonWithTitle: @"Cancel" target: c action: @selector(cancel:)]; no.frame = NSMakeRect(W - 228, 16, 100, 28); @try { [no setValue: @"\033" forKey: @"keyEquivalent"]; } @catch (id e) { } [w.contentView addSubview: no];
	[NSApp activateIgnoringOtherApps: YES]; [w makeKeyAndOrderFront: nil]; FCDebug(@"confirm panel: frame %@ visible %d key %d", NSStringFromRect(w.frame), w.isVisible, w.isKeyWindow);
}

/* every view of a window is told to redraw and the window displays at once: after an appearance change a layer that was committed in the old one keeps its old ink on the window server until its contents are drawn again (main.m; the test aid "redrawwin" does it for the front window) */
static void FCRedrawTree(NSView *v) { [v setNeedsDisplay: YES]; for (NSView *c in v.subviews) FCRedrawTree(c); }
void FCRedrawWindow(NSWindow *w) { FCRedrawTree(w.contentView.superview ?: w.contentView); [w performSelector: NSSelectorFromString(@"displayIfNeeded")]; }

/* test aid "wins": every window of the application (class, number, frame, visible, level, tab group, title) in the debug log: which windows exist after a long run, where they are, who is tabbed with whom */
void FCListWindows(void)
{
	NSUInteger i = 0; FCDebug(@"wins: %lu windows", (unsigned long)NSApp.windows.count);
	for (NSWindow *w in NSApp.windows) {
		NSArray *tg = [w respondsToSelector: NSSelectorFromString(@"tabbedWindows")] ? [w valueForKey: @"tabbedWindows"] : nil;
		FCDebug(@"wins[%lu]: %@ #%ld frame %@ visible %d key %d level %ld tabs %lu title '%@' delegate %@", (unsigned long)i++, NSStringFromClass([w class]), [[w valueForKey: @"windowNumber"] longValue], NSStringFromRect(w.frame), w.isVisible, w.isKeyWindow, (long)w.level, (unsigned long)tg.count, w.title, NSStringFromClass([w.delegate class]));
	}
}

/* test aid "tintprobe": a panel with template symbols drawn by AppKit in the current appearance: default ink, an explicit contentTintColor (red, white), an image view with the baked white ink, a button, a segmented control with the selected segment; the Dark / Light check of template tinting */
void FCTintProbe(void)
{
	FCDebug(@"tintprobe: start");
	NSImage *(^sym)(NSString *) = ^NSImage *(NSString *n) { return ((id (*)(id, SEL, id, id))objc_msgSend)(NSClassFromString(@"NSImage"), NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:"), n, nil) ?: [NSImage new]; };
	NSWindow *p = [[NSWindow alloc] initWithContentRect: NSMakeRect(300, 300, 420, 200) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; p.title = @"tintprobe"; NSView *cv = p.contentView;
	NSArray *tints = @[ [NSNull null], [NSColor colorWithSRGBRed: 0.1234 green: 0.5678 blue: 0.9012 alpha: 0.7], NSColor.whiteColor, NSColor.labelColor ]; CGFloat x = 16;
	for (id t in tints) { NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(x, 140, 40, 40)]; NSImage *im = sym(@"square.and.arrow.up"); im.template = YES; iv.image = im; if (t != NSNull.null) iv.contentTintColor = t; [cv addSubview: iv]; x += 60; }
	NSButton *b = [NSButton buttonWithImage: sym(@"tag") target: nil action: NULL]; b.frame = NSMakeRect(16, 90, 50, 30); [cv addSubview: b];
	NSButton *b2 = [NSButton buttonWithImage: sym(@"tag") target: nil action: NULL]; b2.frame = NSMakeRect(76, 90, 50, 30); @try { [b2 setValue: NSColor.whiteColor forKey: @"contentTintColor"]; } @catch (id e) { FCDebug(@"tintprobe: %@", e); } [cv addSubview: b2];
	NSSegmentedControl *sc = [NSSegmentedControl segmentedControlWithImages: @[ sym(@"square.grid.2x2"), sym(@"list.bullet"), sym(@"rectangle.split.3x1") ] trackingMode: NSSegmentSwitchTrackingSelectOne target: nil action: NULL]; sc.frame = NSMakeRect(140, 90, 150, 30); sc.selectedSegment = 0; [cv addSubview: sc];
	NSSegmentedControl *s2 = [NSSegmentedControl segmentedControlWithImages: @[ sym(@"square.grid.2x2"), sym(@"list.bullet"), sym(@"rectangle.split.3x1") ] trackingMode: NSSegmentSwitchTrackingSelectOne target: nil action: NULL]; s2.frame = NSMakeRect(140, 50, 150, 30); s2.selectedSegment = 1; @try { [s2 setValue: NSColor.whiteColor forKey: @"selectedContentTintColor"]; } @catch (id e) { FCDebug(@"tintprobe: %@", e); } [cv addSubview: s2];
	NSTextField *tf = [NSTextField labelWithString: @"label text"]; tf.frame = NSMakeRect(16, 20, 100, 20); [cv addSubview: tf];
	[p makeKeyAndOrderFront: nil]; FCDebug(@"tintprobe: ordered front %@", p);
}
