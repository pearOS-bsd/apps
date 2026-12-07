/* The desktop.  Measured on the real Finder (Mac VM 26.7.2, 1280 x 800, 2026-12-01; accessibility tree, CGWindowListCopyWindowInfo, screenshots):
 *   one window, owner Finder, level -2147483603, the whole screen; an AXScrollArea "desktop" > AXGroup "desktop" > one AXImage per item (title = file name, 64 x 64);
 *   icons 64 x 64, 124 apart across and 112 down; the first column is 34 from the right edge, the first row at y 38 (menu bar 30 + 8); a column holds the rows that fit above the Dock (6);
 *   items fill a column top to bottom, columns from the right edge to the left; selected: the icon gets a box 72 x 72 (icon + 4 each side), black at 28 % with a 2 px white rim at 27 %,
 *   the label a pill (0, 89, 209) 17 high with white text.
 * The places of the icons are the Iloc records of ~/Desktop/.DS_Store (centre of the icon, screen coordinates), as the Finder keeps them. */
#import "FCCommon.h"
#import "FCEntry.h"
#include <sys/event.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <dlfcn.h>

/* A click ended on the empty desktop (the button went up, nothing was dragged): on the Mac AppKit sends -notifyClickDidEndOnDesktopBackgroundWindow: to WindowManager
 * (com.apple.windowmanager.server), which reveals the desktop when com.apple.WindowManager EnableStandardClickToShowDesktop allows it.  Our AppKit has no client of that
 * service: the same event goes to the WindowManager daemon (d/darwin/windowmanager/showdesktop.c) as a notify(3) post; it reads the preference.  See DESKTOP-REVEAL.md. */
static void FCDesktopBackgroundClickEnd(void)
{
	static int (*post)(const char *); static BOOL looked;
	if (!looked) { looked = YES; post = (int (*)(const char *))dlsym(RTLD_DEFAULT, "notify_post"); }
	FCDebug(@"desktop: click ended on the background (notify_post %p)", (void *)post);
	if (post) post("com.apple.WindowManager.desktopBackgroundClickEnd");
}

static const CGFloat kIcon = 64, kPitchX = 124, kPitchY = 112, kRight = 34, kTop = 38, kDockReserve = 77, kLabelH = 17, kLabelGap = 6, kLabelWrap = 100;
static NSString *const kFinderDomain = @"com.apple.finder";
NSNumber *FCSettingsBool(NSString *key, BOOL def) { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)kFinderDomain)); return @(v ? [v boolValue] : def); }

static long long FCMTime(NSString *dir) { struct stat sb; return stat(dir.fileSystemRepresentation, &sb) ? 0 : (long long)sb.st_mtimespec.tv_sec * 1000000000LL + sb.st_mtimespec.tv_nsec; }

@interface FCItem : FCEntry
{ @public NSPoint pos; BOOL placed; }
@end
@implementation FCItem @end

@class FCDesktopView;
@interface FCItemAX : NSAccessibilityElement { @public __weak FCDesktopView *view; __weak FCItem *item; } @end

@interface FCDesktopView () <NSTextFieldDelegate, NSDraggingDestination>
{ NSMutableArray<FCItem *> *items; NSPoint dragStart, lastDrag; NSRect rubber; BOOL rubbering, moving, moved, emptyClick; NSArray *axItems; dispatch_source_t watch; NSTextField *editor; FCItem *editing; BOOL startingEdit; NSString *arrange; BOOL snap; }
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
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *dir = [self desktopPath]; NSMutableArray *names = [[[fm contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)] mutableCopy];
	if (!arrange) [self loadSettings]; if (!items) items = [NSMutableArray array];
	NSMutableDictionary *old = [NSMutableDictionary dictionary]; for (FCItem *it in items) old[it->path] = it; NSMutableArray *next = [NSMutableArray array]; FCDSStore *ds = [FCDSStore storeForFolder: dir];
	/* the volumes that are mounted (what the Finder shows on the desktop for External disks and Connected servers, on by default): the folders of /Volumes that are not the startup disk */
	NSMutableSet *volumes = [NSMutableSet set]; if ([FCSettingsBool(@"ShowExternalHardDrivesOnDesktop", YES) boolValue] && !getenv("FINDER_DESKTOP_DIR")) for (NSString *v in [fm contentsOfDirectoryAtPath: @"/Volumes" error: NULL]) {
		NSString *vp = [@"/Volumes" stringByAppendingPathComponent: v]; NSString *link = [fm destinationOfSymbolicLinkAtPath: vp error: NULL]; if ([v hasPrefix: @"."] || [link isEqualToString: @"/"]) continue; [volumes addObject: vp]; [names addObject: vp];
	}
	for (NSString *n in names) {
		if ([n hasPrefix: @"."]) continue; BOOL vol = [volumes containsObject: n]; NSString *p = vol ? n : [dir stringByAppendingPathComponent: n]; FCItem *it = old[p];
		if (!it) { it = [FCItem new]; it->name = vol ? n.lastPathComponent : n; it->path = p; int x, y; if ([ds iconLocationOfName: it->name x: &x y: &y]) { it->pos = NSMakePoint(x - kIcon / 2, y - kIcon / 2); it->placed = YES; } }
		[it refreshAttributes];
		[next addObject: it]; if (!it->asked) { __weak FCDesktopView *wv = self; [it loadIconPixels: kIcon changed: ^{ FCDesktopView *d = wv; if (d && d.window) [d setNeedsDisplay: YES]; }]; }
	}
	items = next; [self arrangeNewItems]; [self rebuildAX]; [self setNeedsDisplay: YES];
}
- (NSComparisonResult)compare:(FCItem *)a with:(FCItem *)b by:(NSString *)key
{
	if ([key isEqualToString: @"kind"]) { NSComparisonResult r = [[a kindString] localizedStandardCompare: [b kindString]]; if (r) return r; }
	else if ([key isEqualToString: @"dateModified"]) { NSComparisonResult r = [b->modified compare: a->modified]; if (r) return r; }
	else if ([key isEqualToString: @"dateCreated"]) { NSComparisonResult r = [b->created compare: a->created]; if (r) return r; }
	else if ([key isEqualToString: @"dateLastOpened"]) { NSComparisonResult r = [b->opened compare: a->opened]; if (r) return r; }
	else if ([key isEqualToString: @"dateAdded"]) { NSComparisonResult r = [b->added compare: a->added]; if (r) return r; }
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

- (NSString *)dropTargetAt:(NSPoint)p { FCItem *hit = [self itemAt: p]; if (hit && FCPathIsFolderLike(hit->path)) return hit->path; return [self desktopPath]; }
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)info { return FCDropOperation(info, [self dropTargetAt: [self convertPoint: info.draggingLocation fromView: nil]]); }
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)info { return [self draggingEntered: info]; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)info
{
	NSPoint p = [self convertPoint: info.draggingLocation fromView: nil]; NSString *dest = [self dropTargetAt: p]; NSArray *src = FCPathsOfDrag(info); NSDragOperation op = FCDropOperation(info, dest); if (op == NSDragOperationNone) return NO;
	NSArray *done = FCCopyPaths(src, dest, op == NSDragOperationMove);
	if ([dest isEqualToString: [self desktopPath]]) { [self reload]; for (NSString *n in done) for (FCItem *i in items) if ([i->path isEqualToString: n]) { i->pos = snap ? [self snapped: NSMakePoint(p.x - 32, p.y - 32)] : NSMakePoint(p.x - 32, p.y - 32); i->placed = YES; } [self saveLocations]; }
	else [self reload];
	[self setNeedsDisplay: YES]; return done.count > 0;
}
- (void)viewDidMoveToWindow
{
	[self registerForDraggedTypes: @[ NSPasteboardTypeFileURL ]]; [self reload]; if (watch || !self.window) return;
	int fd = open([[self desktopPath] fileSystemRepresentation], O_EVTONLY); if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME, dispatch_get_main_queue());
	__weak FCDesktopView *w = self; dispatch_source_set_event_handler(watch, ^{ [w reload]; }); dispatch_source_set_cancel_handler(watch, ^{ close(fd); }); dispatch_resume(watch);
	/* the vnode source is the primary way (the real Finder is told by FSEvents); the directory's modification time is checked once a second as well, for a kernel or file system that does not report a directory's writes */
	__block long long seen = FCMTime([self desktopPath]); [NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { FCDesktopView *s = w; if (!s) { [t invalidate]; return; } long long m = FCMTime([s desktopPath]); if (m != seen) { seen = m; [s reload]; } }];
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
	/* the window server hit-tests a transparent window by its pixels: a click on a pixel of alpha 0 goes to the window below (the wallpaper), so on a real Mac
	 * the empty desktop never got the click (no deselect, no context menu, no rubber band).  An alpha of 1/255 is invisible and makes the whole window hit. */
	[[NSColor colorWithWhite: 0 alpha: 1.0 / 255] setFill]; NSRectFillUsingOperation(dirty, NSCompositingOperationSourceOver);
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
	FCDebug(@"desktop mouseDown: clickCount %ld", (long)e.clickCount);
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; FCItem *hit = [self itemAt: p]; BOOL cmd = (e.modifierFlags & NSEventModifierFlagCommand) != 0, shift = (e.modifierFlags & NSEventModifierFlagShift) != 0;
	[self.window makeKeyWindow]; [NSApp activateIgnoringOtherApps: YES];
	if (hit && e.clickCount == 2) { [[FCController shared] openPath: hit->path]; return; }
	moved = NO; moving = NO; emptyClick = NO;
	if (hit) { if (cmd || shift) hit->selected = !hit->selected; else if (!hit->selected) { for (FCItem *i in items) i->selected = NO; hit->selected = YES; } moving = hit->selected; lastDrag = p; }
	else { if (!cmd && !shift) for (FCItem *i in items) i->selected = NO; dragStart = p; rubbering = YES; rubber = NSMakeRect(p.x, p.y, 0, 0); emptyClick = !cmd && !shift; }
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
	if (!rubbering) return; if (fabs(p.x - dragStart.x) > 3 || fabs(p.y - dragStart.y) > 3) emptyClick = NO;
	rubber = NSMakeRect(MIN(p.x, dragStart.x), MIN(p.y, dragStart.y), fabs(p.x - dragStart.x), fabs(p.y - dragStart.y));
	for (FCItem *i in items) i->selected = NSIntersectsRect(rubber, NSInsetRect([self iconRect: i], -4, -4)); [self setNeedsDisplay: YES];
}
- (void)mouseUp:(NSEvent *)e
{
	if (moving && moved) {
		if (snap) { NSMutableArray *sel = [NSMutableArray array]; for (FCItem *i in items) if (i->selected) { i->placed = NO; [sel addObject: i]; }
			for (FCItem *i in sel) { NSPoint o = [self snapped: i->pos]; if (![self cellFree: o]) { BOOL done = NO; for (NSInteger c = 0; !done && c < 200; c++) for (NSInteger r = 0; r < [self rows]; r++) { NSPoint q = [self cellOrigin: c row: r]; if ([self cellFree: q]) { o = q; done = YES; break; } } } i->pos = o; i->placed = YES; } }
		[self saveLocations];
	}
	BOOL clickEnd = emptyClick && rubbering; emptyClick = NO;
	rubbering = NO; moving = NO; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged];
	if (clickEnd) FCDesktopBackgroundClickEnd();
}

/* ---- the context menu ---- */
- (NSMenu *)menuForEvent:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; FCItem *hit = [self itemAt: p]; if (hit && !hit->selected) { for (FCItem *i in items) i->selected = NO; hit->selected = YES; [self setNeedsDisplay: YES]; }
	return FCBuildContextMenu(hit ? 1 : 0, hit ? [self selectedPaths] : @[], [FCController shared]);       /* FCMenu.m: the rows of the real Finder's desktop and icon menus */
}
- (void)keyDown:(NSEvent *)e
{
	NSString *c = e.charactersIgnoringModifiers; FCController *ctl = [FCController shared];
	if ([c isEqualToString: @"\r"] && !(e.modifierFlags & NSEventModifierFlagCommand)) [self beginRename];
	else if ([c isEqualToString: @"\r"]) [ctl performSelector: @selector(cmdOpen:) withObject: nil];
	else if (c.length == 1 && [self moveSelection: [c characterAtIndex: 0] extend: (e.modifierFlags & NSEventModifierFlagShift) != 0]) return;
	else [super keyDown: e];
}
/* the arrow keys select the neighbouring icon in that direction (the real Finder does on the desktop, and Quick Look then shows it): of the icons beyond the selected one, along the arrow, the nearest, a mismatch across it counting four times */
- (BOOL)moveSelection:(unichar)key extend:(BOOL)extend
{
	if (key < 0xF700 || key > 0xF703 || !items.count) return NO;
	FCItem *cur = nil; for (FCItem *i in items) if (i->selected) cur = i; if (!cur) { for (FCItem *i in items) i->selected = NO; items[0]->selected = YES; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; return YES; }
	FCItem *best = nil; CGFloat bestScore = 1e30;
	for (FCItem *i in items) {
		if (i == cur) continue; CGFloat dx = i->pos.x - cur->pos.x, dy = i->pos.y - cur->pos.y, along = key == 0xF700 ? -dy : key == 0xF701 ? dy : key == 0xF702 ? -dx : dx, across = (key == 0xF700 || key == 0xF701) ? fabs(dx) : fabs(dy);
		if (along < 8) continue; CGFloat score = along + 4 * across; if (score < bestScore) { bestScore = score; best = i; }
	}
	if (!best) return YES; if (!extend) for (FCItem *i in items) i->selected = NO; best->selected = YES; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; return YES;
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
/* Quick Look: the zoom starts at the icon and ends in it */
- (FCItem *)itemForPath:(NSString *)p { for (FCItem *i in items) if ([i->path isEqualToString: p]) return i; return nil; }
- (NSRect)quickLookScreenFrameForPath:(NSString *)p { FCItem *i = [self itemForPath: p]; if (!i || !self.window) return NSZeroRect; return [self.window convertRectToScreen: [self convertRect: [self iconRect: i] toView: nil]]; }
- (NSImage *)quickLookImageForPath:(NSString *)p { return [self itemForPath: p]->icon; }
- (NSWindow *)quickLookWindow { return self.window; }
- (void)selectAllItems { for (FCItem *i in items) i->selected = YES; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; }
- (void)deselectAllItems { for (FCItem *i in items) i->selected = NO; [self setNeedsDisplay: YES]; [[FCController shared] contextChanged]; }
- (void)beginRename
{
	FCItem *it = nil; for (FCItem *i in items) if (i->selected) { it = i; break; } if (!it) return; [self endEditing];
	NSRect lr = [self labelRect: it]; NSRect fr = NSMakeRect(NSMidX(lr) - 52, NSMinY(lr) - 2, 104, MAX(NSHeight(lr) + 4, 19)); editor = [[NSTextField alloc] initWithFrame: fr]; editing = it;
	editor.stringValue = it->name; editor.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium]; editor.alignment = NSTextAlignmentCenter; editor.delegate = self; editor.target = self; editor.action = @selector(endEditing);
	/* making the field the first responder replaces the window's field editor: on a Mac that posts controlTextDidEndEditing of the field itself (movement 0) before the editing has begun, which ended the rename at once */
	startingEdit = YES; [self addSubview: editor]; BOOL ok = [self.window makeFirstResponder: editor]; [editor selectText: nil]; startingEdit = NO; [self setNeedsDisplay: YES]; FCDebug(@"desktop beginRename: field %@ first responder %d key %d app active %d", NSStringFromRect(fr), ok, self.window.isKeyWindow, NSApp.isActive);
}
- (void)controlTextDidEndEditing:(NSNotification *)n { if (startingEdit) return; [self endEditing]; }

/* ---- the accessibility tree ---- */
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityGroupRole; }
- (NSString *)accessibilityLabel { return @"desktop"; }
- (NSArray *)accessibilityChildren { return axItems; }
@end

/* ---- the window ---- */
/* the desktop window takes the keyboard (Return renames, typing a name, Cmd-N shortcuts of the desktop) although it has no title bar: a borderless NSWindow answers NO to canBecomeKeyWindow, so the rename field never got the key focus */
@interface FCDesktopWindow : NSWindow
@end
@implementation FCDesktopWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

static NSMutableArray *gDesktopWindows; static __weak FCDesktopView *gDesktopView;
FCDesktopView *FCTheDesktopView(void) { return gDesktopView; }
void FCCreateDesktopWindows(void)
{
	gDesktopWindows = [NSMutableArray array]; NSScreen *s = NSScreen.mainScreen; NSRect f = s.frame;
	NSWindow *desk = [[FCDesktopWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: s];
	desk.level = getenv("FINDER_DESKTOP_LEVEL") ? (NSWindowLevel)atoll(getenv("FINDER_DESKTOP_LEVEL")) : (NSWindowLevel)-2147483603; desk.opaque = NO; desk.backgroundColor = NSColor.clearColor; desk.hasShadow = NO; desk.releasedWhenClosed = NO; desk.title = @"";
	desk.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
	FCDesktopView *v = [[FCDesktopView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; sv.hasVerticalScroller = sv.hasHorizontalScroller = NO; sv.drawsBackground = NO; sv.documentView = v; sv.accessibilityLabel = @"desktop";
	desk.contentView = sv; [desk makeKeyAndOrderFront: nil]; [gDesktopWindows addObject: desk]; gDesktopView = v;
}
