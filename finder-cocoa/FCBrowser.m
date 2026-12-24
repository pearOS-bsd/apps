/* Finder windows.  Measured on the real Finder (Mac VM 26.7.2, window "Documents"): AXWindow 920 x 436 at 180,96 > AXSplitGroup > AXSplitGroup > AXScrollArea > AXList "icon view" (content),
 * a status bar 28 high under it with a static text "0 items, 235.49 GB available" and a slider "resize icon" (82 x 16); AXToolbar 52 high: the group "Back/Forward" (buttons "back" and "forward", 36 x 36),
 * the radio group of the four views ("icon view", "list view", "column view", "gallery view"), buttons "Share" and "Edit Tags", the group with the button "Search"; the title is a static text.
 * The window, split view, toolbar and controls are AppKit's own, so they look as the system's; the contents (icon view and the lists) are ours. */
#import "FCCommon.h"
#import "FCBrowser.h"
#import "FCSidebar.h"
#import <objc/message.h>
#import "FCPreviewPane.h"
#import "FCEntry.h"
#import "FCViewOptions.h"
#import "FCVirtual.h"
#import "../controlcenter-cocoa/CCSymbols.h"
#import <objc/message.h>
#include <dlfcn.h>
#include <unistd.h>
#include <fcntl.h>

static NSMutableArray *gBrowsers;
/* the identifiers of the real Finder (26.4): TToolbarController builds them as "com.apple.finder.%c%c%c%c" from four-character codes (BACK, SWCH view switcher, ARNG arrange / group by, SHAR, LABL edit tags, ACTN, SRCH; found as the immediates of the item table of the x86_64 slice) */
static NSString *const kBack = @"com.apple.finder.BACK", *const kViews = @"com.apple.finder.SWCH", *const kGroup = @"com.apple.finder.ARNG", *const kShare = @"com.apple.finder.SHAR", *const kTags = @"com.apple.finder.LABL", *const kAction = @"com.apple.finder.ACTN", *const kSearch = @"com.apple.finder.SRCH";
static NSArray *ViewSymbols(void) { return @[ @"square.grid.2x2", @"list.bullet", @"rectangle.split.3x1", @"squares.below.rectangle" ]; }       /* the symbols of the real Finder's view switcher (toolbar probe, Finder 26.4: icons, list, columns, gallery) */
/* /tmp/fc-tb: words that put one piece of the toolbar back to the old build, to find out which piece makes a difference (test aid, no file = the real Finder's build):
 * oldback oldswch oldarng oldact oldshare oldsearch flex pref0 collapsed */
static BOOL TBOld(NSString *w) { NSString *f = [NSString stringWithContentsOfFile: @"/tmp/fc-tb" encoding: NSUTF8StringEncoding error: NULL] ?: @""; return [[f componentsSeparatedByCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] containsObject: w]; }
/* a real system symbol image with the default configuration, as the real Finder's items have (NSImageSymbolRepProvider; 18 x 16 for the Group glyph); a name AppKit does not know falls back to the baked glyph */
/* the real Finder's toolbar buttons and pop-ups: bezel style 11, bordered, image only (1), image scaling none (2), control size 4 (extra large) */
static void TBStyle(NSButton *b) { ((void (*)(id, SEL, NSInteger))objc_msgSend)(b, NSSelectorFromString(@"setBezelStyle:"), 11); [b setBordered: YES]; ((void (*)(id, SEL, NSInteger))objc_msgSend)(b, NSSelectorFromString(@"setImagePosition:"), 1); ((void (*)(id, SEL, NSInteger))objc_msgSend)(b, NSSelectorFromString(@"setImageScaling:"), 2); ((void (*)(id, SEL, NSInteger))objc_msgSend)(b, NSSelectorFromString(@"setControlSize:"), 4); }
extern NSImage *FCInkedSymbol(NSImage *sys, CGFloat grey); extern BOOL FCDarkAppearance(void);
static NSImage *TBSymbol(NSString *n) { NSImage *sys = ((id (*)(id, SEL, id, id))objc_msgSend)(NSClassFromString(@"NSImage"), NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:"), n, nil); return sys && FCDarkAppearance() ? FCInkedSymbol(sys, 233) : sys; }      /* 233: the real Finder's Dark ink (FCBrowserViews.m) */
static NSArray *ViewLabels(void) { return @[ @"as Icons", @"as List", @"as Columns", @"as Gallery" ]; }

/* the content column of the split view: it lays its children out itself (below the toolbar, above the bars) */
@interface FCBrowserContainer : NSView
@property (weak) FCBrowser *owner;
@end
/* the bar of the search scope, its scope buttons and the suggestion list */
@interface FCScopeBar : NSView @end
@implementation FCScopeBar
- (BOOL)isFlipped { return NO; }
- (void)drawRect:(NSRect)r { [[NSColor.separatorColor colorWithAlphaComponent: 0.5] setFill]; NSRectFill(NSMakeRect(0, 0, NSWidth(self.bounds), 1)); }
@end
@interface FCScopeButton : NSButton { @public NSString *title; BOOL on; } @end
@implementation FCScopeButton
- (void)drawRect:(NSRect)r
{
	if (on) { [[NSColor colorWithWhite: 0.5 alpha: 0.28] setFill]; [[NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: 5 yRadius: 5] fill]; }
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 12 weight: on ? NSFontWeightSemibold : NSFontWeightRegular], NSForegroundColorAttributeName: on ? NSColor.labelColor : NSColor.secondaryLabelColor }; NSSize z = [title sizeWithAttributes: at]; [title drawAtPoint: NSMakePoint(NSMidX(self.bounds) - z.width / 2, NSMidY(self.bounds) - z.height / 2) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e { [self.target performSelector: self.action withObject: self]; }
@end
@interface FCSuggestView : NSView { @public NSArray<NSArray *> *rows; __weak id target; } @end
@implementation FCSuggestView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r
{
	NSBezierPath *bp = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 0.5, 0.5) xRadius: 10 yRadius: 10]; [NSColor.windowBackgroundColor setFill]; [bp fill]; [[NSColor colorWithWhite: 0.5 alpha: 0.4] setStroke]; [bp stroke];
	CGFloat y = 8; BOOL first = YES; for (NSArray *rw in rows) {
		if ([rw[0] isEqual: @"h"]) { if (!first) { [[NSColor.separatorColor colorWithAlphaComponent: 0.6] setFill]; NSRectFill(NSMakeRect(16, y + 2, NSWidth(self.bounds) - 32, 1)); y += 6; } first = NO; [rw[1] drawAtPoint: NSMakePoint(16, y) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.secondaryLabelColor }]; }
		else [rw[1] drawAtPoint: NSMakePoint(18, y + 1) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.labelColor }];
		y += 19;
	}
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; CGFloat y = 8; BOOL first = YES;
	for (NSArray *rw in rows) { if ([rw[0] isEqual: @"h"]) { if (!first) y += 6; first = NO; } else if (p.y >= y && p.y < y + 19) { if ([target respondsToSelector: @selector(suggestionChosen:)]) [target performSelector: @selector(suggestionChosen:) withObject: rw]; return; } y += 19; }
}
@end

@implementation FCBrowserContainer
- (void)resizeSubviewsWithOldSize:(NSSize)o { [super resizeSubviewsWithOldSize: o]; [(id)self.owner performSelector: @selector(relayout)]; }
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; [(id)self.owner performSelector: @selector(relayout)]; }
@end

static BOOL Pref(NSString *k, BOOL d) { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.finder"))); return v ? [v boolValue] : d; }
static void SetPref(NSString *k, BOOL on) { CFPreferencesSetAppValue((__bridge CFStringRef)k, on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); }

/* the status bar's text: a view that draws its string itself, centred in its bounds.  An NSTextField there came out drawn about its left edge (half a width too far left, under the sidebar,
 * cut) on the first window after a boot of pearOS: the text field's own layers are placed by commits that can be lost, a view with its own drawRect has one layer and one content */
/* the status bar's free space the way the real Finder writes it: "233.91 GB available" (two decimals from GB up, one for MB) */
static NSString *FCFreeString(unsigned long long b) { if (b < 1000) return [NSString stringWithFormat: @"%llu bytes", b]; double v = b; const char *u[] = { "KB", "MB", "GB", "TB" }; int i = -1; while (v >= 1000 && i < 3) { v /= 1000; i++; } return [NSString stringWithFormat: i >= 2 ? @"%.2f %s" : i == 1 ? @"%.1f %s" : @"%.0f %s", v, u[i]]; }
@interface FCStatusLabel : NSView
@property (copy, nonatomic) NSString *stringValue;
@end
@implementation FCStatusLabel
- (void)setStringValue:(NSString *)s { if ([s isEqualToString: _stringValue]) return; _stringValue = [s copy]; [self setNeedsDisplay: YES]; }
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty
{
	{ extern BOOL FCDarkAppearance(void); [[NSColor colorWithWhite: 0 alpha: FCDarkAppearance() ? 1.0 : 0.15] setFill]; NSRectFill(NSMakeRect(0, 0, NSWidth(self.bounds), 1)); }       /* the rule above the status bar: (217,217,217) in Light, black in Dark, at 28 pt from the window's bottom edge (measured on the Mac) */
	if (!_stringValue.length) return;
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;
	NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightRegular], NSForegroundColorAttributeName: [NSColor secondaryLabelColor], NSParagraphStyleAttributeName: ps };
	NSSize z = [_stringValue sizeWithAttributes: a]; [_stringValue drawWithRect: NSMakeRect(0, floor((NSHeight(self.bounds) - z.height) / 2), NSWidth(self.bounds), ceil(z.height)) options: NSStringDrawingUsesLineFragmentOrigin attributes: a];
}
- (BOOL)isAccessibilityElement { return YES; }
- (NSAccessibilityRole)accessibilityRole { return @"AXStaticText"; }
- (id)accessibilityValue { return _stringValue; }
@end

@implementation FCBrowser
{ NSString *searchOrigin, *searchToken, *searchKind, *searchQuery; BOOL searchThisMac; NSView *scopeBar; NSPanel *suggestPanel, *savePanel; NSTextField *saveName; NSPopUpButton *saveWhere; NSButton *saveSidebar; NSMutableDictionary *vset; NSWindow *window; NSString *folder; NSMutableArray<NSString *> *back, *forward; NSToolbarItemGroup *navGroup, *viewGroup; NSSegmentedControl *navSeg; NSButton *shareButton, *tagsButton; NSToolbarItem *shareItem, *tagsItem; NSView<FCFolderContent> *content; FCStatusLabel *status; NSSlider *sizeSlider; NSSearchField *searchField; NSView *pathBar; BOOL statusShown, pathShown; FCBrowserContainer *container; FCSidebarController *sidebarVC; NSSplitViewItem *sidebarItem; FCPreviewPane *pane; NSView *manualRoot, *manualSide; NSInteger viewMode; dispatch_source_t watch; FCWatch *events; }
@synthesize window = window, folder = folder;

/* a test aid like /tmp/finder-open: /tmp/finder-do holds one command per line for the front window: "select NAME", "info NAME" (Get Info), "settings", "statusbar", "pathbar", "sidebar", "mode N", "size N" (icon size), "frame X Y W H" (top left origin), "dark" */
extern void FCAGState(void); extern void FCViewShot(NSWindow *w, NSString *cls); extern void FCSettingsSelectPane(NSString *name); extern void FCInfoAddACL(NSString *path, NSString *spec); extern void FCInfoUnlock(NSString *path, NSString *pw); extern void FCInfoCollapse(NSString *path); extern void FCLayerDump(void); extern void FCToolbarProbe(void); extern void FCKindsProbe(NSString *paths); extern void FCUTITime(NSString *paths); extern void FCImgProbe(NSString *arg); extern void FCViewTree(NSString *cls); extern void FCRedrawWindow(NSWindow *w); extern void FCTintProbe(void); extern void FCSymHookInstall(void); extern void FCSymExp(void); extern void FCPopExp(void); extern void FCPopFix(void); extern void FCSolProbe(NSWindow *w); extern void FCShowGetInfo(NSString *path); extern void FCShowSettings(void);
static void FCTestAid(void);
extern void FCListWindows(void);
void FCStartTestAid(void) { static dispatch_once_t once; dispatch_once(&once, ^{ [NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { FCTestAid(); }]; }); }       /* started with the application: a Finder that was restarted has no window yet and must still answer the aids */
static void FCTestAid(void)
{
	NSString *p = [NSString stringWithContentsOfFile: @"/tmp/finder-do" encoding: NSUTF8StringEncoding error: NULL]; if (!p.length) return; [[NSFileManager defaultManager] removeItemAtPath: @"/tmp/finder-do" error: NULL]; FCBrowser *b = [FCBrowser frontBrowser];
	for (NSString *l in [p componentsSeparatedByString: @"\n"]) {
		NSRange sp = [l rangeOfString: @" "]; NSString *cmd = sp.length ? [l substringToIndex: sp.location] : l, *arg = sp.length ? [l substringFromIndex: sp.location + 1] : @"";
		if ([cmd isEqualToString: @"pref"]) {      /* "pref DOMAIN KEY bool|string VALUE": a preference written through cfprefsd as `defaults write` does (DOMAIN -g = NSGlobalDomain); the test scenes use it for Dark appearance and hidden widgets */
			NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count == 4) {
				CFStringRef dom = [a[0] isEqualToString: @"-g"] ? kCFPreferencesAnyApplication : (__bridge CFStringRef)a[0]; id v = [a[2] isEqualToString: @"bool"] ? (id)([a[3] boolValue] ? kCFBooleanTrue : kCFBooleanFalse) : (id)a[3];
				CFPreferencesSetValue((__bridge CFStringRef)a[1], (__bridge CFPropertyListRef)v, dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(dom, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); }
			continue; }
		if ([cmd isEqualToString: @"closewin"]) { FCDebug(@"closewin: browser %@ window %@ key %@", b, b.window, NSApp.keyWindow); [b.window performSelector: @selector(orderOut:) withObject: nil]; [b.window close]; continue; }      /* closes the front Finder window (the Get Info scene has no window of the folder) */
		if ([cmd isEqualToString: @"select"]) [b selectPaths: @[ [b.folder stringByAppendingPathComponent: arg] ]]; else if ([cmd isEqualToString: @"info"]) FCShowGetInfo([b.folder stringByAppendingPathComponent: arg]);
		else if ([cmd isEqualToString: @"nav"]) [b dumpNav];       /* test aid: /tmp/finder-nav.txt = the back/forward history and the enabled state of the two items */
		else if ([cmd isEqualToString: @"settings"]) FCShowSettings(); else if ([cmd isEqualToString: @"statusbar"]) [b toggleStatusBar]; else if ([cmd isEqualToString: @"pathbar"]) [b togglePathBar]; else if ([cmd isEqualToString: @"sidebar"]) [b toggleSidebar];
		else if ([cmd isEqualToString: @"frame"]) { NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count == 4) { NSRect sf = NSScreen.mainScreen.frame; [b.window setFrame: NSMakeRect([a[0] doubleValue], sf.size.height - [a[1] doubleValue] - [a[3] doubleValue], [a[2] doubleValue], [a[3] doubleValue]) display: YES]; } }
		else if ([cmd isEqualToString: @"light"]) { [NSApp setValue: nil forKey: @"appearance"]; FCDebug(@"light aid: the application follows the system appearance again (effective %@)", [NSApp valueForKeyPath: @"effectiveAppearance.name"]); }      /* undoes the "dark" aid (it forces this application dark; "theme light" alone leaves it dark) */
		else if ([cmd isEqualToString: @"dark"]) { id ap = [NSClassFromString(@"NSAppearance") performSelector: NSSelectorFromString(@"appearanceNamed:") withObject: @"NSAppearanceNameDarkAqua"]; [NSApp setValue: ap forKey: @"appearance"]; FCDebug(@"dark aid: appearance %@ -> %@ (effective %@)", ap, [NSApp valueForKeyPath: @"appearance.name"], [NSApp valueForKeyPath: @"effectiveAppearance.name"]);
			}       /* the menus too: the system draws a menu with its own appearance, not the application's */
		else if ([cmd isEqualToString: @"solprobe"]) FCSolProbe(b.window);
		else if ([cmd isEqualToString: @"agstate"]) FCAGState();
		else if ([cmd isEqualToString: @"popfix"]) FCPopFix();
		else if ([cmd isEqualToString: @"popexp"]) FCPopExp();      /* pop-up size with the indicator replaced (FCToolbarProbe.m) */
		else if ([cmd isEqualToString: @"symexp"]) FCSymExp();      /* the chevron symbol of a pop-up by hand (FCToolbarProbe.m) */
		else if ([cmd isEqualToString: @"deskreset"]) [FCTheDesktopView() forgetPlaces];      /* the harness removed ~/Desktop/.DS_Store: the icons go back to the first free cells in name order, as a fresh Desktop */
		else if ([cmd isEqualToString: @"imgprobe"]) FCImgProbe(arg);      /* test aid "imgprobe BUNDLE NAME...": the images a bundle's asset catalogue gives (FCFileOps.m), to /tmp/imgprobe.txt */
		else if ([cmd isEqualToString: @"viewtree"]) FCViewTree(arg);      /* test aid "viewtree CLASS": the controls of the windows whose class name contains CLASS (FCFileOps.m), to /tmp/viewtree.txt */
		else if ([cmd isEqualToString: @"utitime"]) FCUTITime(arg);      /* test aid "utitime PATH...": the cost of the file type lookup of the Services menu (FCFileOps.m), appended to /tmp/utitime.txt */
		else if ([cmd isEqualToString: @"kinds"]) FCKindsProbe(arg);      /* test aid "kinds PATH...": every source of a kind string for the files to /tmp/kinds.txt (gallery inspector "Plain Text - 2 bytes") */
		else if ([cmd isEqualToString: @"tbprobe"]) FCToolbarProbe();      /* the toolbar of every window (items, views, cells, symbols) to /tmp/tbprobe-PID.txt (FCToolbarProbe.m) */
		else if ([cmd isEqualToString: @"scroll"]) {      /* test aid "scroll Y": the content scroll view of the front window is scrolled to Y points below the top of its content (the toolbar inset is not counted), as a wheel would; the scroll pocket scenario (s35) sets exact offsets with it */
			NSScrollView *best = nil; NSMutableArray *q = [NSMutableArray arrayWithObject: b.window.contentView];
			while (q.count) { NSView *v = q.firstObject; [q removeObjectAtIndex: 0]; if ([v isKindOfClass: [NSScrollView class]] && (!best || v.frame.size.width > best.frame.size.width)) best = (NSScrollView *)v; [q addObjectsFromArray: v.subviews]; }
			if (best && best.documentView) { NSView *cv = [best valueForKey: @"contentView"], *dv = best.documentView; struct { CGFloat t, l, b, r; } ei = { 0, 0, 0, 0 }; NSValue *ev = [best valueForKey: @"contentInsets"]; if (ev) [ev getValue: &ei];
				CGFloat top = ei.t, off = [arg doubleValue], y = dv.isFlipped ? off - top : dv.frame.size.height - cv.bounds.size.height - off + top;
				((void (*)(id, SEL, NSPoint))objc_msgSend)(cv, NSSelectorFromString(@"scrollToPoint:"), NSMakePoint(cv.bounds.origin.x, y)); [best performSelector: NSSelectorFromString(@"reflectScrolledClipView:") withObject: cv]; FCDebug(@"scroll aid: offset %g inset %g -> clip origin y %g (doc %@ %g high, clip %g high)", off, top, cv.bounds.origin.y, dv.isFlipped ? @"flipped" : @"not flipped", dv.frame.size.height, cv.bounds.size.height); } }
		else if ([cmd isEqualToString: @"layerdump"]) FCLayerDump();      /* the view and layer tree of every window to /tmp/layerdump-PID.txt (FCLayerDump.m) */
		else if ([cmd isEqualToString: @"viewshot"]) FCViewShot(b.window, arg);      /* a view of the front window drawn to /tmp/viewshot-CLASS.png (FCLayerDump.m) */
		else if ([cmd isEqualToString: @"theme"]) { void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); void (*set)(int) = sl ? dlsym(sl, "SLSSetAppearanceThemeLegacy") : NULL; if (set) set([arg isEqualToString: @"dark"] ? 1 : 0); FCDebug(@"theme aid: system appearance %@ (SLSSetAppearanceThemeLegacy %p)", arg, set); }      /* the SYSTEM appearance (what Control Center's Dark Mode toggle does): menus and the bar follow it, the "dark" aid above is only this application's */
		else if ([cmd isEqualToString: @"wallpaper"]) { CFPreferencesSetAppValue(CFSTR("DesktopPicture"), (__bridge CFStringRef)arg, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.wsbsd.wallpaper.changed" object: nil userInfo: nil deliverImmediately: YES]; FCDebug(@"wallpaper aid: %@", arg); }      /* "wallpaper PATH": what Change Desktop Background... does after the panel (cmdChangeBackground), without the panel: the menu bar scenes use grey pictures */
		else if ([cmd isEqualToString: @"vset"]) {      /* "vset KEY int|bool|str VALUE": a view setting of the front window (what the View Options panel does) */
			NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count >= 3) [b changeViewSetting: [a[1] isEqualToString: @"str"] ? (id)a[2] : [a[1] isEqualToString: @"bool"] ? (id)@([a[2] boolValue]) : (id)@([a[2] integerValue]) forKey: a[0]]; }
		else if ([cmd isEqualToString: @"dset"]) {      /* "dset KEY int|bool|str VALUE": a setting of the desktop's View Options (stackBy, arrangeBy, iconSize, ...) */
			NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count >= 3) [FCTheDesktopView() setViewSetting: [a[1] isEqualToString: @"str"] ? (id)a[2] : [a[1] isEqualToString: @"bool"] ? (id)@([a[2] boolValue]) : (id)@([a[2] integerValue]) forKey: a[0]]; }
		else if ([cmd isEqualToString: @"search"]) { b->searchField.stringValue = arg; [b searchChanged: b->searchField]; }      /* "search TEXT": types into the toolbar field */
		else if ([cmd isEqualToString: @"stoken"]) { NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count >= 2) [b suggestionChosen: @[ a[0], a[0], [[a subarrayWithRange: NSMakeRange(1, a.count - 1)] componentsJoinedByString: @" "] ]]; }      /* "stoken name|content|kind VALUE" */
		else if ([cmd isEqualToString: @"savesearch"]) [b saveSearchNamed: arg inFolder: [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Saved Searches"]];
		else if ([cmd isEqualToString: @"pane"]) FCSettingsSelectPane(arg);
		else if ([cmd isEqualToString: @"infopath"]) FCShowGetInfo(arg);
		else if ([cmd isEqualToString: @"infocollapse"]) FCInfoCollapse(arg);
		else if ([cmd isEqualToString: @"tintprobe"]) FCTintProbe();
		else if ([cmd isEqualToString: @"redrawwin"]) FCRedrawWindow(b.window);
		else if ([cmd isEqualToString: @"wins"]) FCListWindows();
		else if ([cmd isEqualToString: @"infoacl"]) { NSRange r = [arg rangeOfString: @" "]; if (r.length) FCInfoAddACL([arg substringToIndex: r.location], [arg substringFromIndex: NSMaxRange(r)]); }
		else if ([cmd isEqualToString: @"infounlock"]) { NSRange r = [arg rangeOfString: @" "]; if (r.length) FCInfoUnlock([arg substringToIndex: r.location], [arg substringFromIndex: NSMaxRange(r)]); }
		else if ([cmd isEqualToString: @"goto"]) [b navigateTo: arg history: YES];
		else if ([cmd isEqualToString: @"viewoptions"]) FCToggleViewOptions();
		else if ([cmd isEqualToString: @"tags"]) FCShowTags([b selectedPaths]);
		else if ([cmd isEqualToString: @"newtab"]) [[FCController shared] openFolderInNewTab: arg.length ? arg : NSHomeDirectory()];
		else if ([cmd isEqualToString: @"mode"]) [b setViewMode: arg.integerValue]; else if ([cmd isEqualToString: @"size"]) [b setIconSize: arg.doubleValue];
	}
}
+ (FCBrowser *)browserForFolder:(NSString *)path
{
	if (!gBrowsers) gBrowsers = [NSMutableArray array];
	FCStartTestAid();
	FCBrowser *b = [FCBrowser new]; [gBrowsers addObject: b]; [b buildWindow]; [b navigateTo: path history: NO]; [b restoreFolderBounds]; [b.window makeKeyAndOrderFront: nil]; [b relayout]; if (access("/tmp/finder-debug", F_OK) == 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [b dumpLayers]; }); return b;
}
/* a new tab in the window of `b` (File > New Tab, Open in New Tab): a window of its own, added to the tab group of the first as AppKit does for NSWindow tabbing */
+ (FCBrowser *)openTabForFolder:(NSString *)path inWindowOf:(FCBrowser *)b
{
	if (!b) return [FCBrowser browserForFolder: path]; if (!gBrowsers) gBrowsers = [NSMutableArray array]; FCBrowser *nb = [FCBrowser new]; [gBrowsers addObject: nb]; [nb buildWindow]; [nb navigateTo: path history: NO];
	[nb.window setFrame: b.window.frame display: NO]; [b.window addTabbedWindow: nb.window ordered: NSWindowAbove]; [nb.window makeKeyAndOrderFront: nil]; [nb relayout]; return nb;
}
+ (BOOL)hasBrowsers { return gBrowsers.count > 0; }
+ (FCBrowser *)frontBrowser { for (FCBrowser *b in gBrowsers) if (b.window == NSApp.keyWindow) return b; return gBrowsers.lastObject; }

extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey); extern void FCMarkTemplate(NSImage *im);
- (NSImage *)symbol:(NSString *)n size:(CGFloat)s { NSImage *i = FCSymbol(n, s, 60); FCMarkTemplate(i); return i; }
- (void)buildWindow
{
	NSRect sf = NSScreen.mainScreen.frame; NSRect fr = NSMakeRect(round((sf.size.width - 920) / 2) + 20 * (gBrowsers.count - 1), round(sf.size.height - 96 - 436) - 20 * (gBrowsers.count - 1), 920, 436);
	/* the real Finder: a full-size content view (the sidebar runs under the toolbar, the traffic lights are inside it), a split view controller with the sidebar item and the content */
	window = [[NSWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	window.delegate = self; window.releasedWhenClosed = NO; window.minSize = NSMakeSize(300, 200); window.tabbingMode = NSWindowTabbingModePreferred; window.tabbingIdentifier = @"com.apple.finder.browser";       /* AppKit's own tabs: Cmd-T, the tab bar, dragging a tab out, Merge All Windows */
	back = [NSMutableArray array]; forward = [NSMutableArray array];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"Browser"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.allowsUserCustomization = YES; window.toolbar = tb;
	/* the contents: the folder's view with the optional bars and the preview pane */
	statusShown = Pref(@"ShowStatusBar", NO); pathShown = Pref(@"ShowPathbar", NO);     /* both off in the real Finder until View > Show Status Bar / Show Path Bar */
	container = [[FCBrowserContainer alloc] initWithFrame: NSMakeRect(0, 0, 720, 436)]; container.owner = self; container.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	content = [self makeContent: 0]; content.frame = NSMakeRect(0, 0, 720, 436);
	[self makeStatusViews];

	/* the status bar and the slider are in the container only while shown (see toggleStatusBar) */
	[container addSubview: content]; if (statusShown) { [container addSubview: status]; [container addSubview: sizeSlider]; }       /* the bars are added and removed, not hidden and shown: on pearOS a view that was hidden at its first commit stayed blank when it was unhidden later (the layer's hidden flag change never reached the screen) */
	sidebarVC = [FCSidebarController new]; sidebarVC.owner = self; NSViewController *contentVC = [NSViewController new]; contentVC.view = container;
	sidebarItem = [NSSplitViewItem sidebarWithViewController: sidebarVC]; sidebarItem.minimumThickness = 150; sidebarItem.maximumThickness = 350; sidebarItem.canCollapse = YES;
	if (access("/tmp/finder-nosplit", F_OK) == 0) {      /* a test aid: the same window without the split view controller (the sidebar is a rounded material view inset 8 pt), to compare what AppKit does on pearOS */
		NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 920, 436)]; root.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; manualRoot = root;
		NSVisualEffectView *ve = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(8, 8, 192, 420)]; ve.material = NSVisualEffectMaterialSidebar; ve.blendingMode = NSVisualEffectBlendingModeBehindWindow; ve.state = NSVisualEffectStateFollowsWindowActiveState; ve.autoresizingMask = NSViewHeightSizable; ve.wantsLayer = YES; [ve.layer setValue: @18 forKey: @"cornerRadius"]; [ve.layer setValue: @YES forKey: @"masksToBounds"];
		sidebarVC.view.frame = ve.bounds; sidebarVC.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [ve addSubview: sidebarVC.view]; manualSide = ve; [root addSubview: ve]; container.frame = NSMakeRect(200, 0, 720, 436); [root addSubview: container]; window.contentView = root; [window setFrame: fr display: NO];
	} else {
	NSSplitViewController *split = [NSSplitViewController new]; [split addSplitViewItem: sidebarItem]; [split addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: contentVC]];
	window.contentViewController = split; [window setFrame: fr display: NO]; }
	if (pathShown) { pathBar = [[FCPathBar alloc] initWithFrame: NSMakeRect(0, 0, 720, 24)]; pathBar.autoresizingMask = NSViewWidthSizable; [container addSubview: pathBar]; }
	{ __weak FCBrowser *wb = self; dispatch_async(dispatch_get_main_queue(), ^{ [wb refreshToolbarInk]; }); }      /* AppKit has made the search item's button by now: its magnifier gets the ink of the appearance too */
}

/* ---- navigation ---- */
static NSArray *ViewCodes(void) { return @[ @"icnv", @"Nlsv", @"clmv", @"glyv" ]; }
- (NSInteger)savedViewMode { id v = [[FCDSStore storeForFolder: folder] valueForName: @"." sid: @"vstl"]; NSUInteger i = [v isKindOfClass: [NSString class]] ? [ViewCodes() indexOfObject: v] : NSNotFound; if (i != NSNotFound) return (NSInteger)i; NSString *pv = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXPreferredViewStyle"), CFSTR("com.apple.finder"))); i = [pv isKindOfClass: [NSString class]] ? [ViewCodes() indexOfObject: pv] : NSNotFound; return i == NSNotFound ? 0 : (NSInteger)i; }
/* the window opens where the folder's .DS_Store (record bwsp, key WindowBounds "{{x, y}, {w, h}}", y from the top of the screen) says it was, as the real Finder does; before the window is ordered in:
 * a frame set on a window that is already on the screen (the test aid "frame") leaves the layers of the sidebar and the toolbar at their old places on pearOS (WindowServer layer positions of a resized window) */
- (void)restoreFolderBounds0 {}
- (void)restoreFolderBounds
{
	NSString *tf = [NSString stringWithContentsOfFile: @"/tmp/finder-frame" encoding: NSUTF8StringEncoding error: NULL];      /* a test aid: "X Y W H" (top left origin) for the next window; read once */
	if (tf.length) { [[NSFileManager defaultManager] removeItemAtPath: @"/tmp/finder-frame" error: NULL]; NSArray *a = [[tf stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsSeparatedByString: @" "];
		if (a.count == 4) { NSRect sf = NSScreen.mainScreen.frame; [window setFrame: NSMakeRect([a[0] doubleValue], sf.size.height - [a[1] doubleValue] - [a[3] doubleValue], [a[2] doubleValue], [a[3] doubleValue]) display: NO]; return; } }
	if (!folder.length || [folder isEqualToString: @"/"] || FCIsVirtualPath(folder)) return; NSDictionary *bw = [[FCDSStore storeForFolder: folder] plistForName: @"." sid: @"bwsp"]; NSString *s = [bw[@"WindowBounds"] isKindOfClass: [NSString class]] ? bw[@"WindowBounds"] : nil; int x, y, w, h;
	if (!s || sscanf(s.UTF8String, "{{%d, %d}, {%d, %d}}", &x, &y, &w, &h) != 4 || w < 300 || h < 200) return;
	NSRect sf = NSScreen.mainScreen.frame; [window setFrame: NSMakeRect(x, sf.size.height - y - h, w, h) display: NO];
}
- (void)saveFolderState
{
	if (!folder.length || [folder isEqualToString: @"/"] || FCIsVirtualPath(folder)) return; FCDSStore *ds = [FCDSStore storeForFolder: folder]; [ds setValue: ViewCodes()[viewMode] type: @"type" forName: @"." sid: @"vstl"];
	NSRect f = window.frame; NSRect sf = NSScreen.mainScreen.frame; NSMutableDictionary *bw = [ds plistForName: @"." sid: @"bwsp"] ?: [NSMutableDictionary dictionary];
	bw[@"WindowBounds"] = [NSString stringWithFormat: @"{{%d, %d}, {%d, %d}}", (int)f.origin.x, (int)(sf.size.height - NSMaxY(f)), (int)f.size.width, (int)f.size.height]; bw[@"ShowSidebar"] = @([self sidebarIsShown]); bw[@"ShowStatusBar"] = @(statusShown); bw[@"ShowPathbar"] = @(pathShown); bw[@"ShowToolbar"] = @YES; [ds setPlist: bw forName: @"." sid: @"bwsp"]; [ds write];
}
- (void)navigateTo:(NSString *)path history:(BOOL)push
{
	if (searchOrigin && !FCIsSearchPath(path)) { searchOrigin = nil; [scopeBar removeFromSuperview]; scopeBar = nil; searchField.stringValue = @""; }
	if (push && folder && ![folder isEqualToString: path]) { [back addObject: folder]; [forward removeAllObjects]; }
	folder = [path copy]; { NSInteger m = [self savedViewMode]; if (m != viewMode) [self setViewMode: m]; } window.title = FCVirtualTitle(folder) ?: [folder isEqualToString: [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"]] ? @"Trash" : folder.lastPathComponent.length ? folder.lastPathComponent : @"Macintosh HD"; window.representedFilename = FCIsVirtualPath(folder) ? @"" : folder;
	[self reloadViewSettings]; [content setFolder: folder]; [self applyViewSettings]; [sidebarVC setCurrent: folder]; FCRememberRecentFolder(folder); if (pathShown) [(FCPathBar *)pathBar setFolder: folder owner: self]; [self updateStatus]; [self watchFolder]; [self updateNav];
}
- (NSView<FCFolderContent> *)makeContent:(NSInteger)mode
{
	NSView<FCFolderContent> *v = mode == 1 ? [[FCListContent alloc] initWithFrame: NSZeroRect] : mode == 2 ? [[FCColumnContent alloc] initWithFrame: NSZeroRect] : mode == 3 ? [[FCGalleryContent alloc] initWithFrame: NSZeroRect] : [[FCIconContent alloc] initWithFrame: NSZeroRect];
	v.owner = self; return v;
}
- (void)setViewMode:(NSInteger)m
{
	if (m == viewMode && content) return; BOOL fresh = folder != nil; viewMode = m; vset = nil;       /* the settings of the old view must not be taken for the new one's (a column resize of the new list view stored the icon view's dictionary under lsvp) */ if (viewGroup) [self updateViewSwitcher]; NSArray *sel = [content selectedPaths]; NSRect fr = content.frame; NSUInteger mask = content.autoresizingMask; [content removeFromSuperview];
	if (pane) { [pane removeFromSuperview]; pane = nil; } content = [self makeContent: m]; content.frame = fr; content.autoresizingMask = mask; [container addSubview: content]; [self reloadViewSettings]; [content setFolder: folder]; [self applyViewSettings]; [content selectPaths: sel]; [self updateStatus]; [self relayout]; [window makeFirstResponder: content]; if ([content respondsToSelector: NSSelectorFromString(@"focusInner")]) [content performSelector: NSSelectorFromString(@"focusInner")]; if (fresh) [self saveFolderState];
}
- (void)sliderMoved:(NSSlider *)s { [self setIconSize: s.doubleValue]; }
- (void)setIconSize:(CGFloat)s { if (viewMode == FCModeIcon) [self changeViewSetting: @((int)round(MAX(16, MIN(128, s)))) forKey: @"iconSize"]; else if ([content respondsToSelector: @selector(setIconSize:)]) [content setIconSize: s]; }
- (void)setSearch:(NSString *)t { if ([content respondsToSelector: @selector(setFilter:)]) [content setFilter: t]; [self updateStatus]; }
- (void)setSortKey:(NSString *)k { k = FCSortKeyName(k); if (viewMode == FCModeList) { if ([k isEqualToString: @"none"] || [k isEqualToString: @"grid"]) k = @"name"; [self changeViewSetting: k forKey: @"sortColumn"]; } else [self changeViewSetting: k forKey: @"arrangeBy"]; }
/* ---- the view settings (FCViewOptions.m): the folder's own record of the current view over the defaults; every change is applied to the view and saved to the folder's .DS_Store ---- */
- (NSMutableDictionary *)viewSettings { if (!vset) [self reloadViewSettings]; return vset; }
- (void)reloadViewSettings { vset = FCFolderViewSettings(folder, viewMode); if ([folder isEqualToString: FCPathRecents] && !vset[@"groupBy"]) vset[@"groupBy"] = @"dateLastOpened"; }       /* Recents is grouped by Date Last Opened (RecentsArrangeGroupViewBy) */
- (void)applyViewSettings { if (!vset) [self reloadViewSettings]; if ([content respondsToSelector: @selector(applyViewSettings:)]) [content applyViewSettings: vset]; if (sizeSlider && viewMode == FCModeIcon) sizeSlider.doubleValue = [vset[@"iconSize"] doubleValue]; [self relayout]; FCViewOptionsRefresh(); }
- (void)changeViewSettings:(NSDictionary *)d { if (!vset) [self reloadViewSettings]; [vset addEntriesFromDictionary: d]; FCSaveFolderViewSettings(folder, viewMode, vset); if ([content respondsToSelector: @selector(applyViewSettings:)]) [content applyViewSettings: vset]; [self relayout]; }
- (void)changeViewSetting:(id)v forKey:(NSString *)k { [self changeViewSettings: @{ k: v }]; }
- (void)storeViewSettings { FCSaveFolderViewSettings(folder, viewMode, vset); }       /* saved, not applied: the view itself made the change (column widths) */
- (void)saveViewStyle { [self saveFolderState]; }
- (void)resetViewSettingsToDefaults { vset = FCDefaultViewSettings(viewMode); FCSaveFolderViewSettings(folder, viewMode, vset); [self applyViewSettings]; }
- (void)focusSearch { if (searchField) [window makeFirstResponder: searchField]; }
/* Search: the text in the toolbar field finds files and folders by name below the scope: "This Mac" (the home folder and /Applications) or the folder the search started in; which one comes first is Finder Settings > Advanced > When performing a search (FXDefaultSearchScope: SCev This Mac, SCcf the current folder, SCsp the previous one).  The results are shown by the same views, as a virtual folder (FCVirtual.m). */
/* the text of the field without the token's attachment character */
- (NSString *)searchText { NSString *t = [searchField.stringValue stringByReplacingOccurrencesOfString: @"￼" withString: @""]; return searchKind ? @"" : [t stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; }
- (void)searchChanged:(NSSearchField *)f
{
	if ((searchToken || searchKind) && [f.stringValue rangeOfString: @"￼"].location == NSNotFound) { searchToken = nil; searchKind = nil; }       /* the token was deleted */
	NSString *q = [self searchText]; if (!q.length && !searchKind) { [self hideSuggestions]; [self endSearch]; return; }
	if (!searchOrigin) { searchOrigin = FCIsVirtualPath(folder) ? NSHomeDirectory() : folder; NSString *sc = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXDefaultSearchScope"), CFSTR("com.apple.finder"))); if ([sc isEqual: @"SCsp"]) sc = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXLastSearchScope"), CFSTR("com.apple.finder"))); searchThisMac = ![sc isEqual: @"SCcf"]; }
	[self runSearch: q]; if (!searchToken && !searchKind) [self showSuggestions: q]; else [self hideSuggestions];
}
- (void)runSearch:(NSString *)q
{
	NSMutableString *full = [NSMutableString stringWithString: q ?: @""]; if (searchKind) [full appendFormat: @"\x1e" "kind=%@", searchKind]; if ([searchToken isEqual: @"content"]) [full appendString: @"\x1e" "content=1"]; searchQuery = full;
	folder = FCSearchPath(searchThisMac ? @"*" : searchOrigin, full); window.title = FCVirtualTitle(folder); window.representedFilename = @""; [content setFolder: folder]; [self applyViewSettings]; [self showScopeBar]; [self updateStatus]; [sidebarVC setCurrent: nil];
}
- (void)endSearch { [self hideSuggestions]; if (!searchOrigin) return; NSString *o = searchOrigin; searchOrigin = nil; searchToken = nil; searchKind = nil; [scopeBar removeFromSuperview]; scopeBar = nil; [self navigateTo: o history: NO]; [self relayout]; }
- (void)scopeChosen:(NSButton *)b { searchThisMac = b.tag == 0; CFPreferencesSetAppValue(CFSTR("FXLastSearchScope"), searchThisMac ? CFSTR("SCev") : CFSTR("SCcf"), CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [self runSearch: [self searchText]]; }
/* the bar under the toolbar (Mac VM 26.7.2): "Search:", the scopes "This Mac" and the folder (the chosen one has a grey pill), and at the right the Save button */
- (void)showScopeBar
{
	[scopeBar removeFromSuperview]; scopeBar = [[FCScopeBar alloc] initWithFrame: NSMakeRect(0, 0, 720, 30)]; scopeBar.autoresizingMask = NSViewWidthSizable; CGFloat x = 12;
	NSTextField *lb = [NSTextField labelWithString: @"Search:"]; lb.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightSemibold]; lb.textColor = NSColor.secondaryLabelColor; lb.frame = NSMakeRect(x, 6, 52, 16); [scopeBar addSubview: lb]; x += 52;
	for (int i = 0; i < 2; i++) { NSString *t = i == 0 ? @"This Mac" : [NSString stringWithFormat: @"“%@”", searchOrigin.lastPathComponent.length ? searchOrigin.lastPathComponent : @"Macintosh HD"]; BOOL on = (i == 0) == searchThisMac;
		FCScopeButton *b = [[FCScopeButton alloc] initWithFrame: NSMakeRect(x, 5, 16 + t.length * 7, 20)]; b->title = t; b->on = on; b.target = self; b.action = @selector(scopeChosen:); b.tag = i; [scopeBar addSubview: b]; x += NSWidth(b.frame) + 4; }
	NSButton *save = [NSButton buttonWithTitle: @"Save" target: self action: @selector(showSavePanel:)]; save.controlSize = NSControlSizeSmall; save.font = [NSFont systemFontOfSize: 11]; save.frame = NSMakeRect(640, 4, 56, 22); save.autoresizingMask = NSViewMinXMargin; save.accessibilityLabel = @"Save"; [scopeBar addSubview: save];
	[container addSubview: scopeBar]; [self relayout];
}
/* ---- the suggestions under the field: Filenames > Name Contains, Content > Contains, Kinds (a panel of our own: the real one is a private popover) ---- */
- (void)hideSuggestions { if (suggestPanel) { [window removeChildWindow: suggestPanel]; [suggestPanel orderOut: nil]; suggestPanel = nil; } }
- (void)showSuggestions:(NSString *)q
{
	[self hideSuggestions]; if (!q.length || !searchField.window) return;
	NSMutableArray *rows = [NSMutableArray array]; [rows addObject: @[ @"h", @"Filenames" ]]; [rows addObject: @[ @"name", [NSString stringWithFormat: @"Name Contains “%@”", q], q ]]; [rows addObject: @[ @"h", @"Content" ]]; [rows addObject: @[ @"content", [NSString stringWithFormat: @"Contains “%@”", q], q ]];
	NSMutableArray *kinds = [NSMutableArray array]; NSDictionary *syn = @{ @"Folder": @"folder dir", @"Image": @"image picture photo png jpg jpeg gif tif bmp heic", @"Document": @"document doc docx pages", @"Text": @"text txt rtf md log csv", @"PDF": @"pdf", @"Movie": @"movie video mov mp4 m4v avi", @"Music": @"music audio mp3 m4a wav aac", @"Application": @"application app program", @"Archive": @"archive zip tar gz dmg" };
	for (NSString *k in FCSearchKinds()) for (NSString *w in [syn[k] componentsSeparatedByString: @" "]) if ([w hasPrefix: q.lowercaseString]) { [kinds addObject: k]; break; }
	if (kinds.count) { [rows addObject: @[ @"h", @"Kinds" ]]; for (NSString *k in kinds) [rows addObject: @[ @"kind", k, k ]]; }
	FCSuggestView *v = [[FCSuggestView alloc] initWithFrame: NSMakeRect(0, 0, 240, 8 + 19 * (CGFloat)rows.count + 6 * (CGFloat)(kinds.count ? 2 : 1))]; v->rows = rows; v->target = self;
	NSRect fr = [window convertRectToScreen: [searchField convertRect: searchField.bounds toView: nil]]; NSRect pr = NSMakeRect(NSMaxX(fr) - 240, NSMinY(fr) - NSHeight(v.frame) - 2, 240, NSHeight(v.frame));
	suggestPanel = [[NSPanel alloc] initWithContentRect: pr styleMask: (NSWindowStyleMask)(1 << 7) backing: NSBackingStoreBuffered defer: NO]; suggestPanel.releasedWhenClosed = NO; suggestPanel.level = 101; suggestPanel.opaque = NO; suggestPanel.backgroundColor = NSColor.clearColor; suggestPanel.hasShadow = YES; suggestPanel.contentView = v;
	[window addChildWindow: suggestPanel ordered: NSWindowAbove]; [suggestPanel orderFront: nil];
}
/* a suggestion was clicked: the token is put in the field (a pill "NAME" or "KIND", then the text) and the search runs with it */
- (void)suggestionChosen:(NSArray *)row
{
	NSString *type = row[0]; NSString *text = row[2]; [self hideSuggestions];
	if ([type isEqual: @"kind"]) { searchKind = text; searchToken = @"kind"; } else { searchToken = type; searchKind = nil; }
	NSString *label = [type isEqual: @"kind"] ? @"KIND" : [type isEqual: @"content"] ? @"CONTENTS" : @"NAME"; NSImage *pill = [NSImage imageWithSize: NSMakeSize(14 + label.length * 7 + 10, 16) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		[[NSColor colorWithWhite: 0.5 alpha: 0.35] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, 0.5, 0.5) xRadius: 4 yRadius: 4] fill];
		[[label stringByAppendingString: @" ⌄"] drawAtPoint: NSMakePoint(5, 2) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 9 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.secondaryLabelColor }]; return YES; }];
	NSTextAttachment *att = [NSTextAttachment new]; att.image = pill; NSMutableAttributedString *as = [[NSAttributedString attributedStringWithAttachment: att] mutableCopy]; [as appendAttributedString: [[NSAttributedString alloc] initWithString: [@" " stringByAppendingString: text] attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13] }]];
	searchField.attributedStringValue = as; [self runSearch: [self searchText]];
}
/* ---- Save (the smart folder): "Specify a name and location for your Smart Folder": Save As, Tags, Where (Saved Searches), Add To Sidebar ---- */
- (void)showSavePanel:(id)s
{
	if (savePanel) { [savePanel makeKeyAndOrderFront: nil]; return; }
	NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 370, 180) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; p.title = @""; p.releasedWhenClosed = NO; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 370, 180)]; p.contentView = v; savePanel = p;
	NSTextField *t = [NSTextField labelWithString: @"Specify a name and location for your Smart Folder"]; t.font = [NSFont systemFontOfSize: 13]; t.frame = NSMakeRect(20, 150, 340, 18); [v addSubview: t];
	NSTextField *l1 = [NSTextField labelWithString: @"Save As:"]; l1.textColor = NSColor.secondaryLabelColor; l1.frame = NSMakeRect(20, 118, 60, 16); l1.alignment = NSTextAlignmentRight; [v addSubview: l1];
	saveName = [[NSTextField alloc] initWithFrame: NSMakeRect(86, 114, 240, 24)]; saveName.stringValue = window.title ?: @"Searching “This Mac”"; [v addSubview: saveName];
	NSTextField *l2 = [NSTextField labelWithString: @"Tags:"]; l2.textColor = NSColor.secondaryLabelColor; l2.frame = NSMakeRect(20, 86, 60, 16); l2.alignment = NSTextAlignmentRight; [v addSubview: l2]; NSTextField *tg = [[NSTextField alloc] initWithFrame: NSMakeRect(86, 82, 240, 24)]; [v addSubview: tg];
	NSTextField *l3 = [NSTextField labelWithString: @"Where:"]; l3.textColor = NSColor.secondaryLabelColor; l3.frame = NSMakeRect(20, 54, 60, 16); l3.alignment = NSTextAlignmentRight; [v addSubview: l3];
	saveWhere = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(86, 50, 200, 24) pullsDown: NO]; for (NSString *w in @[ @"Saved Searches", @"Desktop", @"Documents" ]) [saveWhere addItemWithTitle: w]; [v addSubview: saveWhere];
	saveSidebar = [NSButton checkboxWithTitle: @"Add To Sidebar" target: nil action: NULL]; saveSidebar.state = NSControlStateValueOn; saveSidebar.frame = NSMakeRect(110, 22, 160, 20); [v addSubview: saveSidebar];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(saveCancel:)]; c.frame = NSMakeRect(190, 4, 80, 26); [v addSubview: c]; NSButton *ok = [NSButton buttonWithTitle: @"Save" target: self action: @selector(saveDo:)]; ok.frame = NSMakeRect(276, 4, 80, 26); [v addSubview: ok];
	NSRect f = window.frame; [p setFrameTopLeftPoint: NSMakePoint(NSMidX(f) - 185, NSMaxY(f) - 100)]; [p makeKeyAndOrderFront: nil]; [p makeFirstResponder: saveName];
}
- (void)saveCancel:(id)s { [savePanel orderOut: nil]; savePanel = nil; }
- (void)saveDo:(id)s
{
	NSString *name = [saveName.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (!name.length) return; name = [name stringByReplacingOccurrencesOfString: @"/" withString: @":"]; NSString *home = NSHomeDirectory(), *where = saveWhere.titleOfSelectedItem, *dir = [where isEqual: @"Saved Searches"] ? [home stringByAppendingPathComponent: @"Library/Saved Searches"] : [home stringByAppendingPathComponent: where];
	[self saveSearchNamed: name inFolder: dir]; [savePanel orderOut: nil]; savePanel = nil;
}
/* the file is written, the sidebar shows it (Saved Searches), and the window shows the saved search */
- (void)saveSearchNamed:(NSString *)name inFolder:(NSString *)dir
{
	NSString *scope = searchThisMac ? @"*" : searchOrigin; NSString *file = FCWriteSavedSearch(name, scope, searchQuery ?: @"", dir); FCDebug(@"saved search %@ -> %@", name, file); if (!file) return;
	[[NSNotificationCenter defaultCenter] postNotificationName: FCSidebarChanged object: nil]; [scopeBar removeFromSuperview]; scopeBar = nil; searchOrigin = nil; searchToken = nil; searchKind = nil; searchField.stringValue = @""; [self navigateTo: FCSavedSearchPath(file) history: YES]; [self relayout];
}
- (NSInteger)viewMode { return viewMode; }
/* new views every time the bar is shown: a status bar or slider that was removed and added again stayed blank on pearOS (a view that was not drawn at its first commit is not drawn later) */
- (void)makeStatusViews
{
	double v = sizeSlider ? sizeSlider.doubleValue : 64; NSString *t = status.stringValue;
	status = [[FCStatusLabel alloc] initWithFrame: NSMakeRect(0, 0, 720, 28)]; status.autoresizingMask = NSViewWidthSizable;
	sizeSlider = [[NSSlider alloc] initWithFrame: NSMakeRect(720 - 98, 6, 82, 16)]; sizeSlider.minValue = 16; sizeSlider.maxValue = 128; sizeSlider.doubleValue = 64; sizeSlider.target = self; sizeSlider.action = @selector(sliderMoved:); sizeSlider.accessibilityLabel = @"resize icon"; sizeSlider.autoresizingMask = NSViewMinXMargin;
	sizeSlider.doubleValue = v; if (t.length) status.stringValue = t;
}
- (void)toggleStatusBar { statusShown = !statusShown; SetPref(@"ShowStatusBar", statusShown); if (statusShown) { [self makeStatusViews]; [container addSubview: status]; [container addSubview: sizeSlider]; } else { [status removeFromSuperview]; [sizeSlider removeFromSuperview]; } [self updateStatus]; [self relayout]; [status setNeedsDisplay: YES]; [sizeSlider setNeedsDisplay: YES]; [container setNeedsDisplay: YES]; FCDebug(@"toggleStatusBar: shown %d status frame %@ hidden %d text '%@' slider frame %@ hidden %d", statusShown, NSStringFromRect(status.frame), status.hidden, status.stringValue, NSStringFromRect(sizeSlider.frame), sizeSlider.hidden); }       /* the text is set again and the views are told to draw: a field that was hidden at its first commit stayed blank on pearOS */
- (void)toggleSidebar { if (manualRoot) { manualSide.hidden = !manualSide.hidden; NSRect b = manualRoot.bounds; CGFloat sw = manualSide.hidden ? 0 : 200; container.frame = NSMakeRect(sw, 0, NSWidth(b) - sw, NSHeight(b)); return; } sidebarItem.collapsed = !sidebarItem.collapsed; }
- (void)togglePathBar { pathShown = !pathShown; SetPref(@"ShowPathbar", pathShown); if (pathShown && !pathBar) { pathBar = [[FCPathBar alloc] initWithFrame: NSMakeRect(0, 0, 720, 24)]; pathBar.autoresizingMask = NSViewWidthSizable; } if (pathShown) [container addSubview: pathBar]; else [pathBar removeFromSuperview]; [(FCPathBar *)pathBar setFolder: folder owner: self]; [self relayout]; }
- (BOOL)statusBarShown { return statusShown; } - (BOOL)pathBarShown { return pathShown; } - (BOOL)sidebarIsShown { return manualRoot ? !manualSide.hidden : !sidebarItem.collapsed; }
/* the width of the preview pane: the gallery's inspector always, the column view's preview while one file is selected */
- (CGFloat)paneWidth
{
	NSDictionary *vs = [self viewSettings];
	if (viewMode == 3) return vs[@"showPreviewColumn"] && ![vs[@"showPreviewColumn"] boolValue] ? 0 : 240;
	if (viewMode == 2) { if (vs[@"ColumnShowPreviewColumn"] && ![vs[@"ColumnShowPreviewColumn"] boolValue]) return 0; NSArray *s = [content selectedPaths]; if (s.count == 1 && !FCPathIsFolderLike(s[0])) return 240; }
	return 0;
}
- (void)relayout
{
	if (!container.window) return; NSRect b = container.bounds; CGFloat top = 0, cw = NSHeight(window.contentView.bounds);
	if (cw > 0) { top = cw - NSMaxY(window.contentLayoutRect); if (top < 0 || top > 120) top = 0; }       /* the toolbar and title bar: the content starts under them */
	CGFloat inset = 0; if (viewMode == 0 && !scopeBar && [content respondsToSelector: NSSelectorFromString(@"setTopInset:")]) { inset = top; top = 0; }       /* the icon view's scroll view runs under the toolbar and takes its height as the top content inset: what scrolls under the toolbar fades and blurs in AppKit's NSScrollPocket (as the Mac's Finder 26); not while the search scope bar is shown: it sits under the toolbar, so the icon view keeps its place below the bar */
	if ([content respondsToSelector: NSSelectorFromString(@"setTopInset:")]) ((void (*)(id, SEL, CGFloat))objc_msgSend)(content, NSSelectorFromString(@"setTopInset:"), inset);
	CGFloat W = NSWidth(b), H = NSHeight(b) - top, bottom = 0, pw = [self paneWidth];
	if (pathShown) { pathBar.frame = NSMakeRect(0, 0, W, 24); bottom += 24; } if (statusShown) { status.frame = NSMakeRect(0, bottom, pw ? W - pw : W, 28); sizeSlider.frame = NSMakeRect(W - pw - 98, bottom + 6, 82, 16); sizeSlider.hidden = viewMode != 0;       /* the zoom slider is the icon view's only */ bottom += 28; }
	CGFloat sb = scopeBar ? 30 : 0; if (scopeBar) scopeBar.frame = NSMakeRect(0, bottom + H - bottom - 30, W - pw, 30);
	content.frame = NSMakeRect(0, bottom, W - pw, H - bottom - sb);
	if (pw) { if (!pane) { pane = [[FCPreviewPane alloc] initWithFrame: NSZeroRect gallery: viewMode == 3]; [container addSubview: pane]; [pane setPaths: [content selectedPaths]]; } CGFloat pb = viewMode == 3 ? (pathShown ? 24 : 0) : bottom; pane.frame = NSMakeRect(W - pw, pb, pw, H - pb); pane.hidden = NO; }       /* the gallery's inspector runs down to the window's bottom edge, past the status bar */
	else if (pane) { [pane removeFromSuperview]; pane = nil; }       /* removed, not hidden: see toggleStatusBar */
}
- (void)dumpNav { NSString *t = [NSString stringWithFormat: @"back %@ forward %@ subitems %lu enabled %d %d group %@\n", back, forward, (unsigned long)navGroup.subitems.count, navGroup.subitems.count > 1 ? (int)navGroup.subitems[0].enabled : -1, navGroup.subitems.count > 1 ? (int)navGroup.subitems[1].enabled : -1, navGroup]; [t writeToFile: @"/tmp/finder-nav.txt" atomically: YES encoding: NSUTF8StringEncoding error: NULL]; }
- (void)updateNav { if (navSeg) { [navSeg setEnabled: back.count > 0 forSegment: 0]; [navSeg setEnabled: forward.count > 0 forSegment: 1]; } else if (navGroup.subitems.count == 2) { for (NSToolbarItem *it in navGroup.subitems) it.autovalidates = NO; navGroup.subitems[0].enabled = back.count > 0; navGroup.subitems[1].enabled = forward.count > 0; } }
/* Back and Forward are dimmed with no history (a new window on the Mac has both disabled): the toolbar validates its items, so the answer is given here too */
- (BOOL)validateToolbarItem:(NSToolbarItem *)item { NSUInteger i = [navGroup.subitems indexOfObject: item]; if (i == 0) return back.count > 0; if (i == 1) return forward.count > 0; if (item == navGroup) return back.count > 0 || forward.count > 0; return YES; }
- (void)goBack { if (!back.count) return; NSString *p = back.lastObject; [back removeLastObject]; [forward addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goForward { if (!forward.count) return; NSString *p = forward.lastObject; [forward removeLastObject]; [back addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goEnclosing { if (FCIsVirtualPath(folder)) return; NSString *up = folder.stringByDeletingLastPathComponent; if (up.length && ![up isEqualToString: folder]) [self navigateTo: up history: YES]; }
- (void)openItem:(NSString *)path { if (FCPathIsFolderLike(path)) [self navigateTo: path history: YES]; else [[FCController shared] openPath: path]; }
- (void)updateStatus
{
	NSUInteger n = content.itemCount, sel = [content selectedPaths].count; NSDictionary *fs = [[NSFileManager defaultManager] attributesOfFileSystemForPath: folder error: NULL]; unsigned long long free = [fs[NSFileSystemFreeSize] unsignedLongLongValue];
	status.stringValue = sel ? (FCIsVirtualPath(folder) ? [NSString stringWithFormat: @"%lu of %lu selected", (unsigned long)sel, (unsigned long)n] : [NSString stringWithFormat: @"%lu of %lu selected, %@ available", (unsigned long)sel, (unsigned long)n, FCFreeString(free)]) :       /* the real Finder: "1 of 7 selected, 233.91 GB available" */ FCIsVirtualPath(folder) ? [NSString stringWithFormat: @"%lu item%@", (unsigned long)n, n == 1 ? @"" : @"s"] : [NSString stringWithFormat: @"%lu item%@, %@ available", (unsigned long)n, n == 1 ? @"" : @"s", FCFreeString(free)];
	FCDebug(@"updateStatus: '%@' status frame %@ superview %@ container %@ slider %@", status.stringValue, NSStringFromRect(status.frame), status.superview, NSStringFromRect(container.frame), NSStringFromRect(sizeSlider.frame));
}
- (void)selectionChanged { [self updateStatus]; { BOOL on = [content selectedPaths].count > 0; shareItem.enabled = on; tagsItem.enabled = on; shareButton.enabled = on; tagsButton.enabled = on; }       /* Share and Edit Tags are dimmed with nothing selected (the real Finder) */  [[FCController shared] contextChanged]; if (viewMode >= 2) { [self relayout]; [pane setPaths: [content selectedPaths]]; } }
- (void)watchFolder
{
	[events stop]; { __weak FCBrowser *w = self; events = [[FCWatch alloc] initWithFolder: folder changed: ^{ FCBrowser *s = w; if (s) { [s->content reload]; [s updateStatus]; } }]; }
	/* the vnode source stays beside FSEvents: native FreeBSD programs make no FSEvents on pearOS */
	if (watch) { dispatch_source_cancel(watch); watch = nil; } int fd = open(folder.fileSystemRepresentation, O_EVTONLY); if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME, dispatch_get_main_queue());
	__weak FCBrowser *w = self; dispatch_source_set_event_handler(watch, ^{ FCBrowser *s = w; if (s) { [s->content reload]; [s updateStatus]; } }); dispatch_source_set_cancel_handler(watch, ^{ close(fd); }); dispatch_resume(watch);
}
/* a debugging aid (/tmp/finder-debug): the layer tree of the window's content, to compare what AppKit builds on a Mac and on pearOS */
static void DumpLayer(id layer, int depth)
{
	if (!layer) return; NSMutableString *l = [NSMutableString stringWithFormat: @"layers: %*s%@", depth * 2, "", NSStringFromClass([layer class])];
	id dg = [layer valueForKey: @"delegate"]; if (dg) [l appendFormat: @" view=%@ viewFlipped=%d", NSStringFromClass([dg class]), [dg respondsToSelector: @selector(isFlipped)] ? (int)[dg isFlipped] : -1];	/* the view that owns the layer and its flip: AppKit toggles geometryFlipped so that the layer's flip accumulates down the tree to the view's */
	for (NSString *k in @[ @"frame", @"bounds", @"position", @"geometryFlipped", @"masksToBounds", @"hidden" ]) @try { [l appendFormat: @" %@=%@", k, [layer valueForKey: k]]; } @catch (id e) {}
	NSLog(@"%@", l); for (id sub in [layer valueForKey: @"sublayers"] ?: @[]) DumpLayer(sub, depth + 1);
}
- (void)dumpLayers { id v = window.contentView; NSLog(@"layers: contentView %@ frame %@ flipped %d", [v class], NSStringFromRect([v frame]), (int)[v isFlipped]); DumpLayer([v valueForKey: @"layer"], 0); NSView *sv = window.contentView; while (sv.superview) sv = sv.superview; NSLog(@"layers: theme frame %@", [sv class]); DumpLayer([sv valueForKey: @"layer"], 0); }
- (void)windowDidResize:(NSNotification *)n { [self relayout]; }
- (void)windowDidEndLiveResize:(NSNotification *)n { [self saveFolderState]; }
- (void)windowWillClose:(NSNotification *)n { [self saveFolderState]; [events stop]; events = nil; if (watch) dispatch_source_cancel(watch); watch = nil; [gBrowsers removeObject: self];
	/* a debug aid (docs/development/FINDER-PIXEL-DIFF.md, ghost): are the browser and its window freed after the close?  A window that is not freed keeps its window server window (the client sends TerminateWindow only when its CGSWindow is finalized) */
	if (access("/tmp/finder-debug", F_OK) == 0) { __weak id wb = self, ww = window; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ NSLog(@"close check: browser %s, window %s", wb ? "ALIVE" : "freed", ww ? "ALIVE" : "freed"); }); }
}
- (void)dealloc { FCDebug(@"FCBrowser dealloc"); }
- (void)windowDidBecomeKey:(NSNotification *)n { [[FCController shared] contextChanged]; FCViewOptionsRefresh(); }

/* ---- the toolbar: the items of the real Finder window, in its order (measured: back/forward, the title, the view modes, Group By, Share, Edit Tags, Action, Search; adjacent items share one glass capsule) ---- */
- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return TBOld(@"flex") ? @[ kBack, NSToolbarFlexibleSpaceItemIdentifier, kViews, kGroup, NSToolbarSpaceItemIdentifier, kShare, kTags, kAction, NSToolbarSpaceItemIdentifier, kSearch ] : @[ kBack, kViews, NSToolbarSpaceItemIdentifier, kGroup, NSToolbarSpaceItemIdentifier, kShare, kTags, kAction, NSToolbarSpaceItemIdentifier, kSearch ]; }       /* the real Finder's item list (toolbar probe): no flexible space, a space before Group By */
- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSMenu *)actionMenu
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: @"Action"]; id c = [FCController shared];
	for (NSArray *r in @[ @[ @"New Folder", @"cmdNewFolder:" ], @[ @"Get Info", @"cmdGetInfo:" ], @[ @"Compress", @"cmdCompress:" ], @[ @"Duplicate", @"cmdDuplicate:" ], @[ @"Make Alias", @"cmdMakeAlias:" ], @[ @"Quick Look", @"cmdQuickLook:" ], @[ @"Copy", @"cmdCopy:" ] ]) {
		NSMenuItem *i = [m addItemWithTitle: r[0] action: NSSelectorFromString(r[1]) keyEquivalent: @""]; i.target = c; }
	return m;
}
- (NSMenu *)groupMenu
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: @"Group By"];
	for (NSArray *r in @[ @[ @"None", @"none" ], @[ @"Name", @"name" ], @[ @"Kind", @"kind" ], @[ @"Application", @"application" ], @[ @"Date Last Opened", @"dateLastOpened" ], @[ @"Date Added", @"dateAdded" ], @[ @"Date Modified", @"dateModified" ], @[ @"Date Created", @"dateCreated" ], @[ @"Size", @"size" ], @[ @"Tags", @"label" ] ]) { NSMenuItem *i = [m addItemWithTitle: r[0] action: @selector(groupChosen:) keyEquivalent: @""]; i.target = self; i.representedObject = r[1]; }
	return m;
}
- (void)groupChosen:(NSMenuItem *)i { [self changeViewSetting: i.representedObject forKey: @"groupBy"]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)ident willBeInsertedIntoToolbar:(BOOL)flag
{
	FCSymHookInstall();
	/* The items are built the way the real Finder 26.4 builds them (probe of the live toolbar on the Mac, Solarium/docs/FINDER-GLASS.md section 5b): Back/Forward is a view item with an NSSegmentedControl (style 8, momentary,
	 * extra large), the view switcher an NSToolbarItemGroup (select one, automatic representation: AppKit collapses it to a pop-up when the window is narrow), Group By and Action pull-down NSPopUpButtons of bezel style 11
	 * whose first menu item carries the glyph (Group By: arrow position 2 = the chevron; Action: none), Share and Edit Tags NSButtons of bezel style 11 (image only, no scaling, extra large), Search an NSSearchToolbarItem with a
	 * preferred width of 240.  AppKit sizes and groups the items from those views; the old build (NSToolbarItemGroup / NSMenuToolbarItem / image items) is kept behind the words of /tmp/fc-tb. */
	if ([ident isEqualToString: kBack] && !TBOld(@"oldback")) {
		NSSegmentedControl *sc = [NSSegmentedControl segmentedControlWithImages: @[ TBSymbol(@"chevron.backward") ?: [NSImage new], TBSymbol(@"chevron.forward") ?: [NSImage new] ] trackingMode: NSSegmentSwitchTrackingMomentary target: self action: @selector(navSegClicked:)];
		((void (*)(id, SEL, NSInteger))objc_msgSend)(sc, NSSelectorFromString(@"setSegmentStyle:"), 8); sc.controlSize = (NSControlSize)4; navSeg = sc; navGroup = nil;
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.view = sc; it.label = @"Back/Forward"; it.paletteLabel = @"Back/Forward"; it.toolTip = @"See folders you viewed previously"; it.bordered = YES; [it setValue: @NO forKey: @"autovalidates"]; if (!TBOld(@"nonav")) [it setValue: @YES forKey: @"navigational"];       /* the title sits after it, as in the real Finder (its viewer is first in _layoutViews) */
		[self updateNav]; return it;
	}
	if ([ident isEqualToString: kBack]) {
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: ident images: @[ [self symbol: @"chevron.left" size: 15] ?: [NSImage new], [self symbol: @"chevron.right" size: 15] ?: [NSImage new] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Back", @"Forward" ] target: self action: @selector(navClicked:)];
		g.label = @"Back/Forward"; g.paletteLabel = @"Back/Forward"; g.navigational = YES; navGroup = g; navSeg = nil;       /* navigational items sit at the leading edge, before the title (real Finder) */ [self updateNav]; return g;
	}
	if ([ident isEqualToString: kViews]) {
		BOOL old = TBOld(@"oldswch");
		NSMutableArray *ims = [NSMutableArray array]; for (NSString *n in ViewSymbols()) [ims addObject: (old ? [self symbol: n size: 15] : TBSymbol(n)) ?: [self symbol: n size: 15] ?: [NSImage new]];
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: ident images: ims selectionMode: NSToolbarItemGroupSelectionModeSelectOne labels: ViewLabels() target: self action: @selector(viewClicked:)];
		g.label = @"View"; g.paletteLabel = @"View"; g.toolTip = @"Show items as icons, in a list, in columns, or in a gallery"; g.selectedIndex = viewMode; viewGroup = g;
		/* the real Finder (TViewSwitcherToolbarItemGroup): bordered, select one, controlRepresentation 0 (automatic); AppKit shows the pop-up with the current view's glyph and its chevrons when the window is narrow */
		[g setBordered: YES]; if (old || TBOld(@"collapsed")) g.controlRepresentation = NSToolbarItemGroupControlRepresentationCollapsed; [self updateViewSwitcher]; return g;
	}
	if ([ident isEqualToString: kGroup] && !TBOld(@"oldarng")) {
		NSMenu *m = [self groupMenu]; NSImage *gl = TBSymbol(@"square.grid.3x1.below.line.grid.1x2") ?: [self symbol: @"square.grid.3x1.below.line.grid.1x2" size: 15];
		NSMenuItem *ti = [m addItemWithTitle: @"" action: NULL keyEquivalent: @""]; [m removeItem: ti]; [m insertItem: ti atIndex: 0]; ti.image = gl; ti.hidden = YES;       /* the pull-down's title item carries the glyph */
		NSPopUpButton *p = [self toolbarPopUp: m arrow: 2];
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.view = p; it.label = @"Group"; it.paletteLabel = @"Group"; it.toolTip = @"Change the item grouping (hold down Option to change the sort)"; it.bordered = YES;
		NSMenuItem *mf = [NSMenuItem new]; mf.title = @"Group By"; mf.submenu = [self groupMenu]; [it setValue: mf forKey: @"menuFormRepresentation"]; return it;
	}
	if ([ident isEqualToString: kGroup]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: ident]; it.label = @"Group By"; it.toolTip = @"Choose how to group items"; it.image = [self symbol: @"square.grid.3x1.below.line.grid.1x2" size: 15]; it.menu = [self groupMenu]; it.showsIndicator = YES; return it; }
	if ([ident isEqualToString: kAction] && !TBOld(@"oldact")) {
		NSMenu *m = [self actionMenu]; NSMenuItem *ti = [m addItemWithTitle: @"" action: NULL keyEquivalent: @""]; [m removeItem: ti]; [m insertItem: ti atIndex: 0]; ti.image = TBSymbol(@"ellipsis") ?: [self symbol: @"ellipsis" size: 15];
		NSPopUpButton *p = [self toolbarPopUp: m arrow: 0];
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.view = p; it.label = @"Action"; it.paletteLabel = @"Action"; it.toolTip = @"Perform tasks with the selected items"; it.bordered = YES;
		NSMenuItem *mf = [NSMenuItem new]; mf.title = @"Action"; mf.submenu = [self actionMenu]; [it setValue: mf forKey: @"menuFormRepresentation"]; return it;
	}
	if ([ident isEqualToString: kAction]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: ident]; it.label = @"Action"; it.toolTip = @"Show actions for the selected items"; it.image = [self symbol: @"ellipsis" size: 15]; it.menu = [self actionMenu]; it.showsIndicator = NO; return it; }
	if (([ident isEqualToString: kShare] && !TBOld(@"oldshare")) || ([ident isEqualToString: kTags] && !TBOld(@"oldshare"))) {
		BOOL share = [ident isEqualToString: kShare];
		NSButton *b = [[NSButton alloc] initWithFrame: NSMakeRect(0, 0, 36, 36)]; TBStyle(b);
		b.image = TBSymbol(share ? @"square.and.arrow.up" : @"tag") ?: [self symbol: share ? @"square.and.arrow.up" : @"tag" size: 15]; b.target = [FCController shared]; b.action = share ? @selector(cmdShare:) : @selector(cmdTags:);
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.view = b; it.bordered = YES; BOOL on = [content selectedPaths].count > 0; b.enabled = on; [it setValue: @NO forKey: @"autovalidates"];       /* dimmed with nothing selected: the toolbar must not validate it enabled again */
		if (share) { it.label = @"Share"; it.paletteLabel = @"Share"; it.toolTip = @"Share the selected items"; shareItem = it; shareButton = b; } else { it.label = @"Add Tags"; it.paletteLabel = @"Add Tags"; it.toolTip = @"Edit Tags"; tagsItem = it; tagsButton = b; }
		return it;
	}
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident];
	if ([ident isEqualToString: kShare]) { it.label = @"Share"; it.toolTip = @"Share"; it.image = [self symbol: @"square.and.arrow.up" size: 15]; it.target = [FCController shared]; it.action = @selector(cmdShare:); shareItem = it; shareButton = nil; it.enabled = [content selectedPaths].count > 0; }
	else if ([ident isEqualToString: kTags]) { it.label = @"Edit Tags"; it.toolTip = @"Add tags to the selected items"; it.image = [self symbol: @"tag" size: 15]; it.target = [FCController shared]; it.action = @selector(cmdTags:); tagsItem = it; tagsButton = nil; it.enabled = [content selectedPaths].count > 0; }
	else if ([ident isEqualToString: kSearch]) {
		NSSearchToolbarItem *si = [[NSSearchToolbarItem alloc] initWithItemIdentifier: ident]; si.label = @"Search"; si.paletteLabel = @"Search"; searchField = si.searchField; searchField.target = self; searchField.action = @selector(searchChanged:); searchField.delegate = (id)self;
		/* the real Finder (TSearchToolbarItem, probe): preferredWidthForSearchFieldRepresentation 240 (the cancel-resign flag is on by default); the item's range is 37 to 325 and AppKit keeps the field collapsed to the magnifier until the window leaves room (about 1100 pt) */
		if (!TBOld(@"oldsearch")) { if (!TBOld(@"pref0")) si.preferredWidthForSearchField = 240; }
		return si;
	}
	return it;
}
/* the pull-down pop-up of a toolbar item (the real Finder's TArrangeByPopUp / the Action button: NSPopUpButton, pulls down, bezel 11, image only, extra large; arrow 2 = chevron beside the glyph, 0 = none) */
- (NSPopUpButton *)toolbarPopUp:(NSMenu *)m arrow:(NSInteger)arrow
{
	NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(0, 0, 36, 36) pullsDown: YES]; p.menu = m; TBStyle(p);
	((void (*)(id, SEL, NSInteger))objc_msgSend)(((id (*)(id, SEL))objc_msgSend)(p, NSSelectorFromString(@"cell")), NSSelectorFromString(@"setArrowPosition:"), arrow); return p;
}
/* the toolbar's glyphs are baked in Dark (TBSymbol): when the appearance changes they are made again for the new one (a Light window that was switched to Dark, and back) */
- (void)refreshToolbarInk
{
	if (navSeg) { for (NSInteger i = 0; i < 2; i++) ((void (*)(id, SEL, id, NSInteger))objc_msgSend)(navSeg, NSSelectorFromString(@"setImage:forSegment:"), TBSymbol(i ? @"chevron.forward" : @"chevron.backward") ?: [NSImage new], i); }
	if (viewGroup) { NSArray *vs = ViewSymbols(); for (NSUInteger i = 0; i < viewGroup.subitems.count && i < vs.count; i++) { NSImage *im = TBSymbol(vs[i]); if (im) viewGroup.subitems[i].image = im; } }
	NSImage *im = TBSymbol(@"square.and.arrow.up"); if (im) shareButton.image = im; im = TBSymbol(@"tag"); if (im) tagsButton.image = im;
	{ NSMutableArray *q = [NSMutableArray arrayWithObject: window.contentView.superview ?: window.contentView];      /* the collapsed search item's magnifier: NSSearchToolbarItem has no view of its own (view is nil), its viewer is in the titlebar's tree */
	  while (q.count) { NSView *v = q.firstObject; [q removeObjectAtIndex: 0]; if ([NSStringFromClass([v class]) isEqualToString: @"NSSearchToolbarItemView"]) { for (NSView *sv in v.subviews) if ([sv isKindOfClass: [NSButton class]]) { im = TBSymbol(@"magnifyingglass"); if (im) ((NSButton *)sv).image = im; } break; } [q addObjectsFromArray: v.subviews]; } }
	for (NSToolbarItem *it in [window.toolbar valueForKey: @"items"]) if ([it.view isKindOfClass: [NSPopUpButton class]]) { NSMenuItem *m0 = ((NSPopUpButton *)it.view).menu.itemArray.firstObject; NSString *sym = [it.itemIdentifier isEqualToString: kGroup] ? @"square.grid.3x1.below.line.grid.1x2" : [it.itemIdentifier isEqualToString: kAction] ? @"ellipsis" : nil; im = sym ? TBSymbol(sym) : nil; if (m0 && im) m0.image = im; }
}
+ (void)appearanceChanged { for (FCBrowser *b in gBrowsers) [b refreshToolbarInk]; }
- (void)navSegClicked:(NSSegmentedControl *)sc { if (sc.selectedSegment == 0) [self goBack]; else [self goForward]; }
- (void)noop:(id)s { }
- (void)navClicked:(NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self goBack]; else [self goForward]; }
- (void)viewClicked:(NSToolbarItemGroup *)g { [self setViewMode: g.selectedIndex]; }
- (void)updateViewSwitcher { if (viewGroup && viewMode >= 0 && viewMode <= 3) viewGroup.selectedIndex = viewMode; }      /* the collapsed pop-up takes the glyph of the selected sub-item itself */
/* ---- FCContext ---- */
- (NSArray<NSString *> *)selectedPaths { return [content selectedPaths]; }
- (NSString *)targetFolder { return folder; }
- (void)selectPaths:(NSArray<NSString *> *)paths { [content selectPaths: paths]; [self updateStatus]; }
- (void)reloadContents { [content reload]; [self updateStatus]; }
- (void)beginRename { [content beginRename]; }
- (void)selectAllItems { [content selectAll]; [self updateStatus]; }
- (void)deselectAllItems { [content deselectAll]; [self updateStatus]; }
- (NSRect)quickLookScreenFrameForPath:(NSString *)p { if (![content respondsToSelector: @selector(quickLookWindowRectForPath:)]) return NSZeroRect; NSRect r = [content quickLookWindowRectForPath: p]; return NSIsEmptyRect(r) ? NSZeroRect : [window convertRectToScreen: r]; }
- (NSImage *)quickLookImageForPath:(NSString *)p { return [content respondsToSelector: @selector(quickLookImageForPath:)] ? [content quickLookImageForPath: p] : nil; }
- (NSWindow *)quickLookWindow { return window; }
@end
