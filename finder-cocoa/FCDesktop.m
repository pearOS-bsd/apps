/* The desktop.  Measured on the real Finder (Mac VM 26.7.2, 1280 x 800, 2026-12-01; accessibility tree, CGWindowListCopyWindowInfo, screenshots):
 *   one window, owner Finder, level -2147483603, the whole screen; an AXScrollArea "desktop" > AXGroup "desktop" > one AXImage per item (title = file name, 64 x 64);
 *   icons 64 x 64, 124 apart across and 112 down; the first column is 34 from the right edge, the first row at y 38 (menu bar 30 + 8); a column holds the rows that fit above the Dock (6);
 *   items fill a column top to bottom, columns from the right edge to the left; selected: the icon gets a box 72 x 72 (icon + 4 each side), black at 28 % with a 2 px white rim at 27 %,
 *   the label a pill (0, 89, 209) 17 high with white text.
 * The places of the icons are the Iloc records of ~/Desktop/.DS_Store (centre of the icon, screen coordinates), as the Finder keeps them. */
#import "FCCommon.h"
#include <sys/event.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <dlfcn.h>
#import "../dock-cocoa/DockIcons.h"

static const CGFloat kIcon = 64, kPitchX = 124, kPitchY = 112, kRight = 34, kTop = 38, kDockReserve = 77, kLabelH = 17, kLabelGap = 6, kLabelWrap = 100;
static NSString *const kFinderDomain = @"com.apple.finder";

@interface FCItem : NSObject
{ @public NSString *name, *path, *kind; NSImage *icon; NSPoint pos; BOOL placed, selected, asked, thumb; NSInteger tries; NSDate *modified, *created; unsigned long long size; }
@end
@implementation FCItem @end

@class FCDesktopView;
@interface FCItemAX : NSAccessibilityElement { @public __weak FCDesktopView *view; __weak FCItem *item; } @end

@interface FCDesktopView () <NSTextFieldDelegate>
{ NSMutableArray<FCItem *> *items; NSPoint dragStart, lastDrag; NSRect rubber; BOOL rubbering, moving, moved; NSArray *axItems; dispatch_source_t watch; NSTextField *editor; FCItem *editing; NSString *arrange; BOOL snap; }
@end

@implementation FCItemAX
- (NSRect)accessibilityFrame { NSRect r = [(FCDesktopView *)view iconRect: item]; return [view.window convertRectToScreen: [view convertRect: r toView: nil]]; }
- (BOOL)isAccessibilitySelected { return item->selected; }
@end

@implementation FCDesktopView
@synthesize snapToGrid = snap, arrangeBy = arrange;
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSString *)desktopPath { const char *e = getenv("FINDER_DESKTOP_DIR"); return e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Desktop"]; }       /* FINDER_DESKTOP_DIR: a test on a Mac, where TCC keeps ~/Desktop from a program that is not the Finder */
- (NSInteger)rows { return MAX(1, (NSInteger)floor((NSHeight(self.bounds) - kDockReserve - (kIcon + kLabelGap + kLabelH) - kTop) / kPitchY) + 1); }
- (NSRect)iconRect:(FCItem *)it { return NSMakeRect(it->pos.x, it->pos.y, kIcon, kIcon); }
- (NSPoint)cellOrigin:(NSInteger)col row:(NSInteger)row { return NSMakePoint(NSWidth(self.bounds) - kRight - kIcon - col * kPitchX, kTop + row * kPitchY); }
- (NSPoint)snapped:(NSPoint)p { NSInteger col = (NSInteger)lround((NSWidth(self.bounds) - kRight - kIcon - p.x) / kPitchX), row = (NSInteger)lround((p.y - kTop) / kPitchY); return [self cellOrigin: MAX(0, col) row: MAX(0, MIN(row, [self rows] - 1))]; }

/* ---- settings: com.apple.finder DesktopViewSettings > IconViewSettings > arrangeBy ("none", "grid", "name", "kind", "dateModified", "dateCreated", "size") ---- */
- (void)loadSettings
{
	NSDictionary *d = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("DesktopViewSettings"), (__bridge CFStringRef)kFinderDomain)); NSString *a = d[@"IconViewSettings"][@"arrangeBy"];
	arrange = a.length ? a : @"grid"; snap = [arrange isEqualToString: @"grid"];
}
- (void)saveSettings
{
	NSMutableDictionary *d = [CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("DesktopViewSettings"), (__bridge CFStringRef)kFinderDomain)) mutableCopy] ?: [NSMutableDictionary dictionary];
	NSMutableDictionary *iv = [d[@"IconViewSettings"] mutableCopy] ?: [NSMutableDictionary dictionary]; iv[@"arrangeBy"] = arrange; d[@"IconViewSettings"] = iv;
	CFPreferencesSetAppValue(CFSTR("DesktopViewSettings"), (__bridge CFPropertyListRef)d, (__bridge CFStringRef)kFinderDomain); CFPreferencesAppSynchronize((__bridge CFStringRef)kFinderDomain);
}

/* ---- the items ---- */
- (void)reload
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *dir = [self desktopPath]; NSArray *names = [[fm contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)];
	if (!arrange) [self loadSettings]; if (!items) items = [NSMutableArray array];
	NSMutableDictionary *old = [NSMutableDictionary dictionary]; for (FCItem *it in items) old[it->path] = it; NSMutableArray *next = [NSMutableArray array]; FCDSStore *ds = [FCDSStore storeForFolder: dir];
	for (NSString *n in names) {
		if ([n hasPrefix: @"."]) continue; NSString *p = [dir stringByAppendingPathComponent: n]; FCItem *it = old[p];
		if (!it) { it = [FCItem new]; it->name = n; it->path = p; int x, y; if ([ds iconLocationOfName: n x: &x y: &y]) { it->pos = NSMakePoint(x - kIcon / 2, y - kIcon / 2); it->placed = YES; } }
		struct stat sb; if (!stat(p.fileSystemRepresentation, &sb)) { it->size = (unsigned long long)sb.st_size; it->modified = [NSDate dateWithTimeIntervalSince1970: sb.st_mtime]; it->created = [NSDate dateWithTimeIntervalSince1970: sb.st_ctime]; }
		[next addObject: it]; if (!it->asked) [self loadIcon: it];
	}
	items = next; [self arrangeNewItems]; [self rebuildAX]; [self setNeedsDisplay: YES];
}
- (NSComparisonResult)compare:(FCItem *)a with:(FCItem *)b by:(NSString *)key
{
	if ([key isEqualToString: @"kind"]) { if (!a->kind) a->kind = FCKindOfPath(a->path); if (!b->kind) b->kind = FCKindOfPath(b->path); NSComparisonResult r = [a->kind localizedStandardCompare: b->kind]; if (r) return r; }
	else if ([key isEqualToString: @"dateModified"]) { NSComparisonResult r = [b->modified compare: a->modified]; if (r) return r; }
	else if ([key isEqualToString: @"dateCreated"]) { NSComparisonResult r = [b->created compare: a->created]; if (r) return r; }
	else if ([key isEqualToString: @"size"]) { if (a->size != b->size) return a->size > b->size ? NSOrderedAscending : NSOrderedDescending; }
	return [a->name localizedStandardCompare: b->name];
}
- (BOOL)cellFree:(NSPoint)o
{
	NSRect r = NSMakeRect(o.x, o.y, kIcon, kIcon); r = NSInsetRect(r, 8, 8); for (FCItem *it in items) if (it->placed && NSIntersectsRect(r, NSInsetRect([self iconRect: it], 8, 8))) return NO; return YES;
}
- (void)arrangeNewItems
{
	BOOL sorted = ![arrange isEqualToString: @"none"] && ![arrange isEqualToString: @"grid"]; NSInteger rows = [self rows];
	if (sorted) { for (FCItem *it in items) it->placed = NO; }
	NSArray *order = sorted ? [items sortedArrayUsingComparator: ^NSComparisonResult(FCItem *a, FCItem *b) { return [self compare: a with: b by: arrange]; }] : items;
	for (FCItem *it in order) if (!it->placed) {
		BOOL done = NO; for (NSInteger c = 0; !done && c < 200; c++) for (NSInteger r = 0; r < rows; r++) { NSPoint o = [self cellOrigin: c row: r]; if ([self cellFree: o]) { it->pos = o; it->placed = YES; done = YES; break; } }
	}
}
- (void)rebuildAX
{
	NSMutableArray *ax = [NSMutableArray array];
	for (FCItem *it in items) { FCItemAX *a = [FCItemAX accessibilityElementWithRole: NSAccessibilityImageRole frame: NSZeroRect label: it->name parent: self]; a->view = self; a->item = it; a.accessibilityTitle = it->name; [ax addObject: a]; }
	axItems = ax;
}
- (void)saveLocations
{
	FCDSStore *ds = [FCDSStore storeForFolder: [self desktopPath]]; for (FCItem *it in items) if (it->placed) [ds setIconLocation: NSMakePoint(it->pos.x + kIcon / 2, it->pos.y + kIcon / 2) ofName: it->name]; [ds write];
}

/* the icon of an item through IconServices, as the Dock asks for its tiles; a picture gets its own thumbnail.  Asked again every 4 s when nothing comes (the agent may be starting). */
- (void)loadIcon:(FCItem *)it
{
	it->asked = YES; NSString *uti = nil; NSURL *u = [NSURL fileURLWithPath: it->path]; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
	if (!uti.length) {
		NSNumber *dir = nil; [u getResourceValue: &dir forKey: NSURLIsDirectoryKey error: NULL];
		if (dir.boolValue) uti = @"public.folder";
		else if (it->path.pathExtension.length) { CFStringRef (*pref)(CFStringRef, CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCreatePreferredIdentifierForTag"); if (pref) uti = CFBridgingRelease(pref(CFSTR("public.filename-extension"), (__bridge CFStringRef)it->path.pathExtension, CFSTR("public.data"))); }
	}
	BOOL app = [it->path.pathExtension isEqualToString: @"app"]; CGDirectDisplayID did = CGMainDisplayID(); CGFloat scale = CGDisplayBounds(did).size.width > 0 ? (CGFloat)CGDisplayPixelsWide(did) / CGDisplayBounds(did).size.width : 1; if (scale < 1) scale = 1;
	Boolean (*conforms)(CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeConformsTo");
	/* a picture: by its type, or by its extension where the type table does not know it */
	BOOL image = uti.length && conforms && conforms((__bridge CFStringRef)uti, CFSTR("public.image")); if (!image) image = [@[ @"png", @"jpg", @"jpeg", @"gif", @"tif", @"tiff", @"bmp", @"heic", @"webp", @"ico", @"icns" ] containsObject: it->path.pathExtension.lowercaseString];
	if (!app && image) [self loadThumbnail: it scale: scale];
	__weak FCDesktopView *w = self; __weak FCItem *wi = it;
	DockIconCompletion done = ^(CGImageRef im) {
		FCItem *s0 = wi; if (!im) { if (s0 && ++s0->tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ FCItem *s1 = wi; if (s1) [w loadIcon: s1]; }); return; }
		CGImageRetain(im); dispatch_async(dispatch_get_main_queue(), ^{ FCItem *s1 = wi; if (s1 && !s1->thumb) { s1->icon = [[NSImage alloc] initWithCGImage: im size: NSMakeSize(kIcon, kIcon)]; [w setNeedsDisplay: YES]; } CGImageRelease(im); });
	};
	if (app) DockLoadBundleIcon(it->path, kIcon, scale, done); else DockLoadTypeIcon(uti.length && it->tries < 2 ? uti : @"public.data", kIcon, scale, done);       /* a type with no icon of its own: the generic document */
}
- (void)loadThumbnail:(FCItem *)it scale:(CGFloat)scale
{
	__weak FCDesktopView *w = self; __weak FCItem *wi = it; NSString *path = it->path;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
		CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: path], NULL); if (!src) return;
		NSDictionary *o = @{ (__bridge id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (__bridge id)kCGImageSourceCreateThumbnailWithTransform: @YES, (__bridge id)kCGImageSourceThumbnailMaxPixelSize: @(kIcon * scale) };
		CGImageRef t = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)o); CFRelease(src); if (!t) return;
		dispatch_async(dispatch_get_main_queue(), ^{ FCItem *s1 = wi; if (s1) { s1->icon = [[NSImage alloc] initWithCGImage: t size: NSMakeSize(CGImageGetWidth(t) / scale, CGImageGetHeight(t) / scale)]; s1->thumb = YES; [w setNeedsDisplay: YES]; } CGImageRelease(t); });
	});
}
- (void)viewDidMoveToWindow
{
	[self reload]; if (watch || !self.window) return;
	int fd = open([[self desktopPath] fileSystemRepresentation], O_EVTONLY); if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME, dispatch_get_main_queue());
	__weak FCDesktopView *w = self; dispatch_source_set_event_handler(watch, ^{ [w reload]; }); dispatch_source_set_cancel_handler(watch, ^{ close(fd); }); dispatch_resume(watch);
}

/* ---- drawing ---- */
- (NSDictionary *)labelAttributes:(BOOL)selected
{
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByWordWrapping;
	NSShadow *sh = nil; if (!selected) { sh = [NSShadow new]; sh.shadowOffset = NSMakeSize(0, -1); sh.shadowBlurRadius = 2; sh.shadowColor = [NSColor colorWithWhite: 0 alpha: 0.7]; }
	NSMutableDictionary *d = [@{ NSFontAttributeName: [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.whiteColor, NSParagraphStyleAttributeName: ps } mutableCopy]; if (sh) d[NSShadowAttributeName] = sh; return d;
}
- (NSRect)labelRect:(FCItem *)it
{
	NSRect ir = [self iconRect: it]; NSRect tb = [it->name boundingRectWithSize: NSMakeSize(kLabelWrap, 200) options: NSStringDrawingUsesLineFragmentOrigin attributes: [self labelAttributes: it->selected]];
	CGFloat w = ceil(NSWidth(tb)), h = ceil(NSHeight(tb)); return NSMakeRect(NSMidX(ir) - w / 2, NSMaxY(ir) + kLabelGap, w, MAX(h, 15));
}
- (void)drawRect:(NSRect)dirty
{
	for (FCItem *it in items) {
		NSRect ir = [self iconRect: it]; NSRect lr = [self labelRect: it]; if (!NSIntersectsRect(NSInsetRect(ir, -8, -8), dirty) && !NSIntersectsRect(NSInsetRect(lr, -12, -4), dirty)) continue;
		if (it->selected) {
			NSBezierPath *box = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(ir, -4, -4) xRadius: 8 yRadius: 8]; [[NSColor colorWithWhite: 0 alpha: 0.28] setFill]; [box fill];
			NSBezierPath *rim = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(ir, -3, -3) xRadius: 7 yRadius: 7]; rim.lineWidth = 2; [[NSColor colorWithWhite: 1 alpha: 0.27] setStroke]; [rim stroke];
		}
		if (it->icon) {
			NSSize s = it->icon.size; NSRect dr = it->thumb ? NSMakeRect(NSMidX(ir) - s.width / 2, NSMidY(ir) - s.height / 2, s.width, s.height) : ir;
			[it->icon drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
		}
		if (it == editing) continue;
		NSDictionary *at = [self labelAttributes: it->selected];
		if (it->selected) { NSRect pill = NSMakeRect(NSMinX(lr) - 6, NSMinY(lr) - 1, NSWidth(lr) + 12, MAX(kLabelH, NSHeight(lr) + 2)); [[NSColor colorWithSRGBRed: 0 green: 89 / 255.0 blue: 209 / 255.0 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: pill xRadius: 5 yRadius: 5] fill]; }
		[it->name drawWithRect: lr options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
	}
	if (rubbering) { [[NSColor colorWithWhite: 1 alpha: 0.12] setFill]; NSRectFillUsingOperation(rubber, NSCompositingOperationSourceOver); [[NSColor colorWithWhite: 1 alpha: 0.5] setStroke]; NSFrameRect(rubber); }
}

/* ---- the mouse ---- */
- (FCItem *)itemAt:(NSPoint)p
{
	for (FCItem *it in [items reverseObjectEnumerator]) { NSRect ir = [self iconRect: it]; if (NSPointInRect(p, NSInsetRect(ir, -2, -2)) || NSPointInRect(p, NSInsetRect([self labelRect: it], -6, -2))) return it; }
	return nil;
}
- (void)endEditing
{
	if (!editor) return; FCItem *it = editing; NSString *n = editor.stringValue; NSTextField *ed = editor; editor = nil; editing = nil; [ed removeFromSuperview];
	if (it && n.length && ![n isEqualToString: it->name]) { NSString *to = FCRenamePath(it->path, n); if (to) { FCDSStore *ds = [FCDSStore storeForFolder: [self desktopPath]]; (void)ds; it->path = to; it->name = n; } }
	[self reload]; [self.window makeFirstResponder: self];
}
- (void)mouseDown:(NSEvent *)e
{
	if (editor) [self endEditing];
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; FCItem *hit = [self itemAt: p]; BOOL cmd = (e.modifierFlags & NSEventModifierFlagCommand) != 0, shift = (e.modifierFlags & NSEventModifierFlagShift) != 0;
	[self.window makeKeyWindow]; [NSApp activateIgnoringOtherApps: YES];
	if (hit && e.clickCount == 2) { [[FCController shared] openPath: hit->path]; return; }
	moved = NO; moving = NO;
	if (hit) { if (cmd || shift) hit->selected = !hit->selected; else if (!hit->selected) { for (FCItem *i in items) i->selected = NO; hit->selected = YES; } moving = hit->selected; lastDrag = p; }
	else { if (!cmd && !shift) for (FCItem *i in items) i->selected = NO; dragStart = p; rubbering = YES; rubber = NSMakeRect(p.x, p.y, 0, 0); }
	[[FCController shared] contextChanged]; [self setNeedsDisplay: YES];
}
- (void)mouseDragged:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	if (moving) {
		CGFloat dx = p.x - lastDrag.x, dy = p.y - lastDrag.y; if (!moved && fabs(dx) < 3 && fabs(dy) < 3) return; moved = YES; lastDrag = p;
		if (![arrange isEqualToString: @"none"] && ![arrange isEqualToString: @"grid"]) return;
		for (FCItem *i in items) if (i->selected) i->pos = NSMakePoint(i->pos.x + dx, i->pos.y + dy); [self setNeedsDisplay: YES]; return;
	}
	if (!rubbering) return; rubber = NSMakeRect(MIN(p.x, dragStart.x), MIN(p.y, dragStart.y), fabs(p.x - dragStart.x), fabs(p.y - dragStart.y));
	for (FCItem *i in items) i->selected = NSIntersectsRect(rubber, NSInsetRect([self iconRect: i], -4, -4)); [self setNeedsDisplay: YES];
}
- (void)mouseUp:(NSEvent *)e
{
	if (moving && moved) {
		if (snap) { NSMutableArray *sel = [NSMutableArray array]; for (FCItem *i in items) if (i->selected) { i->placed = NO; [sel addObject: i]; }
			for (FCItem *i in sel) { NSPoint o = [self snapped: i->pos]; if (![self cellFree: o]) { BOOL done = NO; for (NSInteger c = 0; !done && c < 200; c++) for (NSInteger r = 0; r < [self rows]; r++) { NSPoint q = [self cellOrigin: c row: r]; if ([self cellFree: q]) { o = q; done = YES; break; } } } i->pos = o; i->placed = YES; } }
		[self saveLocations];
	}
	rubbering = NO; moving = NO; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged];
}

/* ---- the context menu ---- */
- (NSMenu *)menuForEvent:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; FCItem *hit = [self itemAt: p]; if (hit && !hit->selected) { for (FCItem *i in items) i->selected = NO; hit->selected = YES; [self setNeedsDisplay: YES]; }
	FCController *c = [FCController shared]; NSMenu *m = [NSMenu new];
	void (^add)(NSString *, NSString *) = ^(NSString *t, NSString *s) { SEL a = s ? NSSelectorFromString(s) : NULL; NSMenuItem *it = [m addItemWithTitle: t action: ([c respondsToSelector: a] ? a : NULL) keyEquivalent: @""]; it.target = c; };
	if (hit) {
		add(@"Open", @"cmdOpen:"); [m addItem: NSMenuItem.separatorItem]; add(@"Move to Trash", @"cmdTrash:"); [m addItem: NSMenuItem.separatorItem];
		add(@"Get Info", @"cmdGetInfo:"); add(@"Rename", @"cmdRename:"); add(@"Compress", @"cmdCompress:"); add(@"Duplicate", @"cmdDuplicate:"); add(@"Make Alias", @"cmdMakeAlias:"); add(@"Quick Look", @"cmdQuickLook:"); [m addItem: NSMenuItem.separatorItem]; add(@"Copy", @"cmdCopy:");
	} else {
		add(@"New Folder", @"cmdNewFolder:"); [m addItem: NSMenuItem.separatorItem]; add(@"Get Info", @"cmdGetInfo:"); add(@"Change Desktop Background…", @"cmdChangeBackground:"); [m addItem: NSMenuItem.separatorItem];
		add(@"Use Stacks", nil); NSMenuItem *sb = [m addItemWithTitle: @"Sort By" action: NULL keyEquivalent: @""]; NSMenu *sm = [[NSMenu alloc] initWithTitle: @"Sort By"]; sb.submenu = sm;
		for (NSArray *r in @[ @[ @"None", @"cmdSortNone:" ], @[ @"Snap to Grid", @"cmdSnapToGrid:" ], @[ @"Name", @"cmdSortName:" ], @[ @"Kind", @"cmdSortKind:" ], @[ @"Date Modified", @"cmdSortModified:" ], @[ @"Date Created", @"cmdSortCreated:" ], @[ @"Size", @"cmdSortSize:" ] ]) {
			SEL a = NSSelectorFromString(r[1]); NSMenuItem *it = [sm addItemWithTitle: r[0] action: [c respondsToSelector: a] ? a : NULL keyEquivalent: @""]; it.target = c; }
		add(@"Clean Up", @"cmdCleanUp:"); NSMenuItem *cu = [m addItemWithTitle: @"Clean Up By" action: NULL keyEquivalent: @""]; NSMenu *cm = [[NSMenu alloc] initWithTitle: @"Clean Up By"]; cu.submenu = cm;
		for (NSArray *r in @[ @[ @"Name", @"cmdCleanUpName:" ], @[ @"Kind", @"cmdCleanUpKind:" ], @[ @"Date Modified", @"cmdCleanUpModified:" ], @[ @"Size", @"cmdCleanUpSize:" ] ]) { SEL a = NSSelectorFromString(r[1]); NSMenuItem *it = [cm addItemWithTitle: r[0] action: [c respondsToSelector: a] ? a : NULL keyEquivalent: @""]; it.target = c; }
		[m addItem: NSMenuItem.separatorItem]; add(@"Show View Options", @"cmdViewOptions:");
	}
	return m;
}
- (void)keyDown:(NSEvent *)e
{
	NSString *c = e.charactersIgnoringModifiers; FCController *ctl = [FCController shared];
	if ([c isEqualToString: @"\r"] && !(e.modifierFlags & NSEventModifierFlagCommand)) [self beginRename];
	else if ([c isEqualToString: @"\r"]) [ctl performSelector: @selector(cmdOpen:) withObject: nil];
	else [super keyDown: e];
}

/* ---- sorting and arranging (View > Sort By, Clean Up) ---- */
- (void)sortBy:(NSString *)key { arrange = key; snap = [key isEqualToString: @"grid"]; for (FCItem *i in items) i->placed = NO; if ([key isEqualToString: @"none"] || snap) { for (FCItem *i in items) i->placed = NO; } [self saveSettings]; [self reloadKeepingNothing]; }
- (void)reloadKeepingNothing { [self arrangeNewItems]; [self saveLocations]; [self setNeedsDisplay: YES]; }
- (void)setSnapToGrid:(BOOL)on { snap = on; arrange = on ? @"grid" : @"none"; [self saveSettings]; if (on) [self cleanUp]; }
- (void)cleanUp
{
	NSArray *order = [items sortedArrayUsingComparator: ^NSComparisonResult(FCItem *a, FCItem *b) { return a->pos.x != b->pos.x ? (a->pos.x > b->pos.x ? NSOrderedAscending : NSOrderedDescending) : (a->pos.y < b->pos.y ? NSOrderedAscending : NSOrderedDescending); }];
	for (FCItem *i in items) i->placed = NO; (void)order; NSArray *byPos = order; items = [byPos mutableCopy]; [self arrangeNewItems]; [self saveLocations]; [self setNeedsDisplay: YES];
}

/* ---- FCContext ---- */
- (NSArray<NSString *> *)selectedPaths { NSMutableArray *a = [NSMutableArray array]; for (FCItem *i in items) if (i->selected) [a addObject: i->path]; return a; }
- (NSString *)targetFolder { return [self desktopPath]; }
- (void)selectPaths:(NSArray<NSString *> *)paths { for (FCItem *i in items) i->selected = [paths containsObject: i->path]; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; }
- (void)reloadContents { [self reload]; }
- (void)selectAllItems { for (FCItem *i in items) i->selected = YES; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; }
- (void)deselectAllItems { for (FCItem *i in items) i->selected = NO; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; }
- (void)beginRename
{
	FCItem *it = nil; for (FCItem *i in items) if (i->selected) { it = i; break; } if (!it) return; [self endEditing];
	NSRect lr = [self labelRect: it]; NSRect fr = NSMakeRect(NSMidX(lr) - 52, NSMinY(lr) - 2, 104, MAX(NSHeight(lr) + 4, 19)); editor = [[NSTextField alloc] initWithFrame: fr]; editing = it;
	editor.stringValue = it->name; editor.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium]; editor.alignment = NSTextAlignmentCenter; editor.delegate = self; editor.target = self; editor.action = @selector(endEditing);
	[self addSubview: editor]; [self.window makeFirstResponder: editor]; [editor selectText: nil]; [self setNeedsDisplay: YES];
}
- (void)controlTextDidEndEditing:(NSNotification *)n { [self endEditing]; }

/* ---- the accessibility tree ---- */
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityGroupRole; }
- (NSString *)accessibilityLabel { return @"desktop"; }
- (NSArray *)accessibilityChildren { return axItems; }
@end

/* ---- the window ---- */
static NSMutableArray *gDesktopWindows; static __weak FCDesktopView *gDesktopView;
FCDesktopView *FCTheDesktopView(void) { return gDesktopView; }
void FCCreateDesktopWindows(void)
{
	gDesktopWindows = [NSMutableArray array]; NSScreen *s = NSScreen.mainScreen; NSRect f = s.frame;
	NSWindow *desk = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: s];
	desk.level = getenv("FINDER_DESKTOP_LEVEL") ? (NSWindowLevel)atoll(getenv("FINDER_DESKTOP_LEVEL")) : (NSWindowLevel)-2147483603; desk.opaque = NO; desk.backgroundColor = NSColor.clearColor; desk.hasShadow = NO; desk.releasedWhenClosed = NO; desk.title = @"";
	desk.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
	FCDesktopView *v = [[FCDesktopView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; sv.hasVerticalScroller = sv.hasHorizontalScroller = NO; sv.drawsBackground = NO; sv.documentView = v; sv.accessibilityLabel = @"desktop";
	desk.contentView = sv; [desk makeKeyAndOrderFront: nil]; [gDesktopWindows addObject: desk]; gDesktopView = v;
}
