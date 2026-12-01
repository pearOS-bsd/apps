/* Finder (Cocoa): the desktop.  One Objective-C source on the real AppKit, for pearOS (Mach-O on the Mac's frameworks) and for macOS, to be put next to the real Finder and compared.  docs/development/FINDER-REPLACEMENT.md.
 * Measured on the real Finder (Mac VM 26.7.2, 1280 x 800, 2026-12-01; accessibility tree, CGWindowListCopyWindowInfo, screenshots):
 *   one window, owner Finder, level -2147483603, the whole screen, title ""; an AXScrollArea "desktop" > AXGroup "desktop" > one AXImage per item (title = file name, 64 x 64);
 *   icons are 64 x 64, 124 apart across and 112 down; the first column is 34 from the right edge (x = width - 98), the first row at y 38 (menu bar 30 + 8); a column holds the rows that fit above the Dock (6 here);
 *   items fill a column top to bottom, columns from the right edge to the left;
 *   selected: the icon gets a box 72 x 72 (icon + 4 on every side), black at 28 %, with a 2 px white rim at 27 %; the label gets a pill (0, 89, 209), 17 high, text white.
 * Widgets are NOT the Finder's: on the Mac they are windows of Notification Center at level -2147483601 (docs/development/FINDER-REPLACEMENT.md). */
#ifdef FC_OPEN_HEADERS
#import "compat/FCAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#include <sys/event.h>
#include <dlfcn.h>
#import "../dock-cocoa/DockIcons.h"

static const CGFloat kIcon = 64, kPitchX = 124, kPitchY = 112, kRight = 34, kTop = 38, kDockReserve = 77, kLabelH = 17, kLabelGap = 6, kLabelWrap = 100;

@interface FCItem : NSObject
@property (copy) NSString *name; @property (copy) NSString *path; @property (strong) NSImage *icon; @property NSInteger col, row, tries; @property BOOL selected, asked;
@end
@implementation FCItem @end

@class FCDesktopView;
@interface FCItemAX : NSAccessibilityElement @property (weak) FCDesktopView *view; @property (weak) FCItem *item; @end

@interface FCDesktopView : NSView
{ NSMutableArray<FCItem *> *items; NSMutableDictionary<NSString *, NSValue *> *cells; NSPoint dragStart; NSRect rubber; BOOL rubbering; NSArray<FCItemAX *> *axItems; dispatch_source_t watch; }
- (void)reload;
- (NSRect)iconRect:(FCItem *)it;
@end

@implementation FCItemAX
- (NSRect)accessibilityFrame { NSRect r = [self.view iconRect: self.item]; return [self.view.window convertRectToScreen: [self.view convertRect: r toView: nil]]; }
- (BOOL)isAccessibilitySelected { return self.item.selected; }
@end

@implementation FCDesktopView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSString *)desktopPath { const char *e = getenv("FINDER_DESKTOP_DIR"); return e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Desktop"]; }       /* FINDER_DESKTOP_DIR: a test on a Mac, where TCC keeps ~/Desktop from a program that is not the Finder */
- (NSInteger)rows { return MAX(1, (NSInteger)floor((NSHeight(self.bounds) - kDockReserve - (kIcon + kLabelGap + kLabelH) - kTop) / kPitchY) + 1); }
- (NSRect)iconRect:(FCItem *)it { return NSMakeRect(NSWidth(self.bounds) - kRight - kIcon - it.col * kPitchX, kTop + it.row * kPitchY, kIcon, kIcon); }
- (NSString *)cellKey:(NSString *)path { return path; }
- (void)reload
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSString *dir = [self desktopPath]; NSArray *names = [[fm contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)];
	if (!items) { items = [NSMutableArray array]; cells = [NSMutableDictionary dictionary]; }
	NSMutableDictionary *old = [NSMutableDictionary dictionary]; for (FCItem *it in items) old[it.path] = it;
	NSMutableArray *next = [NSMutableArray array]; NSMutableSet *used = [NSMutableSet set]; NSInteger rows = [self rows];
	for (NSString *n in names) {
		if ([n hasPrefix: @"."]) continue;
		NSString *p = [dir stringByAppendingPathComponent: n]; FCItem *it = old[p];
		if (!it) { it = [FCItem new]; it.name = n; it.path = p; it.col = it.row = -1; }
		[next addObject: it]; if (!it.asked) [self loadIcon: it];
		if (it.col >= 0) [used addObject: @(it.col * 1000 + it.row)];
	}
	/* a new item takes the first free cell: down a column, columns from the right edge */
	for (FCItem *it in next) if (it.col < 0) { for (NSInteger c = 0;; c++) { BOOL done = NO; for (NSInteger r = 0; r < rows; r++) if (![used containsObject: @(c * 1000 + r)]) { it.col = c; it.row = r; [used addObject: @(c * 1000 + r)]; done = YES; break; } if (done) break; } }
	items = next;
	NSMutableArray *ax = [NSMutableArray array]; for (FCItem *it in items) { FCItemAX *a = [FCItemAX accessibilityElementWithRole: NSAccessibilityImageRole frame: NSZeroRect label: it.name parent: self]; a.view = self; a.item = it; a.accessibilityTitle = it.name; [ax addObject: a]; } axItems = ax;
	[self setNeedsDisplay: YES];
}
/* the icon of an item through IconServices, as the Dock asks for its tiles (NSWorkspace's iconForFile: gave a placeholder that never changed on pearOS): the type icon of the file's UTI, the bundle icon of an application;
 * asked again every 4 s when nothing comes (the agent may be starting) */
- (void)loadIcon:(FCItem *)it
{
	it.asked = YES; NSString *uti = nil; NSURL *u = [NSURL fileURLWithPath: it.path]; [u getResourceValue: &uti forKey: NSURLTypeIdentifierKey error: NULL];
	if (!uti.length) {	/* the file system's own answer is missing on pearOS: a folder, else the type the extension stands for (CoreServices) */
		NSNumber *dir = nil; [u getResourceValue: &dir forKey: (__bridge NSString *)kCFURLIsDirectoryKey error: NULL];
		if (dir.boolValue) uti = @"public.folder";
		else if (it.path.pathExtension.length) { CFStringRef (*pref)(CFStringRef, CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCreatePreferredIdentifierForTag"); if (pref) { CFStringRef t = pref(CFSTR("public.filename-extension"), (__bridge CFStringRef)it.path.pathExtension, CFSTR("public.data")); uti = CFBridgingRelease(t); } }
	}
	BOOL app = [it.path.pathExtension isEqualToString: @"app"]; CGDirectDisplayID did = CGMainDisplayID(); CGFloat scale = CGDisplayBounds(did).size.width > 0 ? (CGFloat)CGDisplayPixelsWide(did) / CGDisplayBounds(did).size.width : 1; if (scale < 1) scale = 1;
	__weak FCDesktopView *w = self; __weak FCItem *wi = it;
	DockIconCompletion done = ^(CGImageRef im) {
		if (!im) { if (wi && ++wi.tries < 30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (wi) [w loadIcon: wi]; }); return; }
		CGImageRetain(im); dispatch_async(dispatch_get_main_queue(), ^{ if (wi) { wi.icon = [[NSImage alloc] initWithCGImage: im size: NSMakeSize(kIcon, kIcon)]; [w setNeedsDisplay: YES]; } CGImageRelease(im); });
	};
	if (app) DockLoadBundleIcon(it.path, kIcon, scale, done); else DockLoadTypeIcon(uti.length && it.tries < 2 ? uti : @"public.data", kIcon, scale, done);       /* a type with no icon of its own: the generic document */
}
- (void)viewDidMoveToWindow
{
	[self reload]; if (watch || !self.window) return;
	int fd = open([[self desktopPath] fileSystemRepresentation], O_EVTONLY); if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME, dispatch_get_main_queue());
	__weak FCDesktopView *w = self; dispatch_source_set_event_handler(watch, ^{ [w reload]; }); dispatch_source_set_cancel_handler(watch, ^{ close(fd); }); dispatch_resume(watch);
}
- (NSDictionary *)labelAttributes:(BOOL)selected
{
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByWordWrapping;
	NSShadow *sh = nil; if (!selected) { sh = [NSShadow new]; sh.shadowOffset = NSMakeSize(0, -1); sh.shadowBlurRadius = 2; sh.shadowColor = [NSColor colorWithWhite: 0 alpha: 0.7]; }
	NSMutableDictionary *d = [@{ NSFontAttributeName: [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.whiteColor, NSParagraphStyleAttributeName: ps } mutableCopy]; if (sh) d[NSShadowAttributeName] = sh; return d;
}
- (void)drawRect:(NSRect)dirty
{
	for (FCItem *it in items) {
		NSRect ir = [self iconRect: it]; if (!NSIntersectsRect(NSInsetRect(ir, -8, -8), dirty) && !NSIntersectsRect(NSMakeRect(NSMinX(ir) - 30, NSMaxY(ir), 124, 60), dirty)) continue;
		if (it.selected) {
			NSBezierPath *box = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(ir, -4, -4) xRadius: 8 yRadius: 8]; [[NSColor colorWithWhite: 0 alpha: 0.28] setFill]; [box fill];
			NSBezierPath *rim = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(ir, -3, -3) xRadius: 7 yRadius: 7]; rim.lineWidth = 2; [[NSColor colorWithWhite: 1 alpha: 0.27] setStroke]; [rim stroke];
		}
		if (it.icon) [it.icon drawInRect: ir fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
		NSDictionary *at = [self labelAttributes: it.selected]; NSRect tb = [it.name boundingRectWithSize: NSMakeSize(kLabelWrap, 200) options: NSStringDrawingUsesLineFragmentOrigin attributes: at]; CGFloat w = ceil(NSWidth(tb)), h = ceil(NSHeight(tb));
		NSRect lr = NSMakeRect(NSMidX(ir) - w / 2, NSMaxY(ir) + kLabelGap, w, MAX(h, 15));
		if (it.selected) { NSRect pill = NSMakeRect(NSMinX(lr) - 6, NSMinY(lr) - 1, w + 12, MAX(kLabelH, h + 2)); [[NSColor colorWithSRGBRed: 0 green: 89 / 255.0 blue: 209 / 255.0 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: pill xRadius: 5 yRadius: 5] fill]; }
		[it.name drawWithRect: lr options: NSStringDrawingUsesLineFragmentOrigin attributes: at];
	}
	if (rubbering) { [[NSColor colorWithWhite: 1 alpha: 0.12] setFill]; NSRectFillUsingOperation(rubber, NSCompositingOperationSourceOver); [[NSColor colorWithWhite: 1 alpha: 0.5] setStroke]; NSFrameRect(rubber); }
}
- (FCItem *)itemAt:(NSPoint)p
{
	for (FCItem *it in [items reverseObjectEnumerator]) { NSRect ir = [self iconRect: it]; if (NSPointInRect(p, NSInsetRect(ir, -2, -2)) || NSPointInRect(p, NSMakeRect(NSMinX(ir) - 20, NSMaxY(ir), kIcon + 40, kLabelGap + kLabelH))) return it; }
	return nil;
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; FCItem *hit = [self itemAt: p]; BOOL cmd = (e.modifierFlags & NSEventModifierFlagCommand) != 0, shift = (e.modifierFlags & NSEventModifierFlagShift) != 0;
	if (hit && e.clickCount == 2) { [[NSWorkspace sharedWorkspace] openURL: [NSURL fileURLWithPath: hit.path]]; return; }
	if (hit) { if (cmd || shift) hit.selected = !hit.selected; else if (!hit.selected) { for (FCItem *i in items) i.selected = NO; hit.selected = YES; } }
	else { if (!cmd && !shift) for (FCItem *i in items) i.selected = NO; dragStart = p; rubbering = YES; rubber = NSMakeRect(p.x, p.y, 0, 0); }
	[self.window makeKeyWindow]; [self setNeedsDisplay: YES];
}
- (void)mouseDragged:(NSEvent *)e
{
	if (!rubbering) return; NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; rubber = NSMakeRect(MIN(p.x, dragStart.x), MIN(p.y, dragStart.y), fabs(p.x - dragStart.x), fabs(p.y - dragStart.y));
	for (FCItem *i in items) i.selected = NSIntersectsRect(rubber, NSInsetRect([self iconRect: i], -4, -4)); [self setNeedsDisplay: YES];
}
- (void)mouseUp:(NSEvent *)e { rubbering = NO; [self setNeedsDisplay: YES]; }
- (NSMenu *)menuForEvent:(NSEvent *)e
{
	NSMenu *m = [NSMenu new]; [m addItemWithTitle: @"New Folder" action: @selector(newFolder:) keyEquivalent: @""].target = self;
	if ([self selectedItems].count) { [m addItemWithTitle: @"Open" action: @selector(openSelection:) keyEquivalent: @""].target = self; [m addItemWithTitle: @"Move to Trash" action: @selector(trashSelection:) keyEquivalent: @""].target = self; }
	return m;
}
- (NSArray<FCItem *> *)selectedItems { NSMutableArray *a = [NSMutableArray array]; for (FCItem *i in items) if (i.selected) [a addObject: i]; return a; }
- (void)newFolder:(id)s { NSString *d = [self desktopPath], *p = [d stringByAppendingPathComponent: @"untitled folder"]; for (int n = 2; [[NSFileManager defaultManager] fileExistsAtPath: p]; n++) p = [d stringByAppendingPathComponent: [NSString stringWithFormat: @"untitled folder %d", n]]; [[NSFileManager defaultManager] createDirectoryAtPath: p withIntermediateDirectories: NO attributes: nil error: NULL]; }
- (void)openSelection:(id)s { for (FCItem *i in [self selectedItems]) [[NSWorkspace sharedWorkspace] openURL: [NSURL fileURLWithPath: i.path]]; }
- (void)trashSelection:(id)s { for (FCItem *i in [self selectedItems]) [[NSFileManager defaultManager] trashItemAtURL: [NSURL fileURLWithPath: i.path] resultingItemURL: NULL error: NULL]; }
- (void)keyDown:(NSEvent *)e
{
	NSString *c = e.charactersIgnoringModifiers; if ([c isEqualToString: @"a"] && (e.modifierFlags & NSEventModifierFlagCommand)) { for (FCItem *i in items) i.selected = YES; [self setNeedsDisplay: YES]; }
	else if ([c isEqualToString: @"\r"]) [self openSelection: nil]; else if ((e.modifierFlags & NSEventModifierFlagCommand) && e.keyCode == 51) [self trashSelection: nil];
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return NSAccessibilityGroupRole; }
- (NSString *)accessibilityLabel { return @"desktop"; }
- (NSArray *)accessibilityChildren { return axItems; }
@end

@interface FCDelegate : NSObject <NSApplicationDelegate> { NSWindow *desk; } @end
@implementation FCDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	NSScreen *s = NSScreen.mainScreen; NSRect f = s.frame;
	desk = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: s];
	desk.level = getenv("FINDER_DESKTOP_LEVEL") ? (NSWindowLevel)atoll(getenv("FINDER_DESKTOP_LEVEL")) : (NSWindowLevel)-2147483603; desk.opaque = NO; desk.backgroundColor = NSColor.clearColor; desk.hasShadow = NO; desk.releasedWhenClosed = NO; desk.title = @"";
	desk.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
	FCDesktopView *v = [[FCDesktopView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; sv.hasVerticalScroller = sv.hasHorizontalScroller = NO; sv.drawsBackground = NO; sv.documentView = v; sv.accessibilityLabel = @"desktop";
	desk.contentView = sv; [desk makeKeyAndOrderFront: nil];
	NSMenu *bar = [NSMenu new]; NSMenuItem *appItem = [NSMenuItem new]; [bar addItem: appItem]; NSMenu *app = [[NSMenu alloc] initWithTitle: @"Finder"]; [app addItemWithTitle: @"About Finder" action: @selector(orderFrontStandardAboutPanel:) keyEquivalent: @""]; [app addItem: NSMenuItem.separatorItem];
	[app addItemWithTitle: @"Hide Finder" action: @selector(hide:) keyEquivalent: @"h"]; appItem.submenu = app; NSApp.mainMenu = bar;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return NO; }
@end

int main(int argc, char **argv)
{
	@autoreleasepool { NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyRegular; FCDelegate *d = [FCDelegate new]; a.delegate = d; [a run]; }
	return 0;
}
