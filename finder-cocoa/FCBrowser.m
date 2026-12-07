/* Finder windows.  Measured on the real Finder (Mac VM 26.7.2, window "Documents"): AXWindow 920 x 436 at 180,96 > AXSplitGroup > AXSplitGroup > AXScrollArea > AXList "icon view" (content),
 * a status bar 28 high under it with a static text "0 items, 235.49 GB available" and a slider "resize icon" (82 x 16); AXToolbar 52 high: the group "Back/Forward" (buttons "back" and "forward", 36 x 36),
 * the radio group of the four views ("icon view", "list view", "column view", "gallery view"), buttons "Share" and "Edit Tags", the group with the button "Search"; the title is a static text.
 * The window, split view, toolbar and controls are AppKit's own, so they look as the system's; the contents (icon view and the lists) are ours. */
#import "FCCommon.h"
#import "FCBrowser.h"
#import "FCSidebar.h"
#import "FCPreviewPane.h"
#import "FCEntry.h"
#import "../controlcenter-cocoa/CCSymbols.h"
#import <objc/message.h>
#include <dlfcn.h>
#include <unistd.h>
#include <fcntl.h>

static NSMutableArray *gBrowsers;
/* the identifiers of the real Finder (26.4): TToolbarController builds them as "com.apple.finder.%c%c%c%c" from four-character codes (BACK, SWCH view switcher, ARNG arrange / group by, SHAR, LABL edit tags, ACTN, SRCH; found as the immediates of the item table of the x86_64 slice) */
static NSString *const kBack = @"com.apple.finder.BACK", *const kViews = @"com.apple.finder.SWCH", *const kGroup = @"com.apple.finder.ARNG", *const kShare = @"com.apple.finder.SHAR", *const kTags = @"com.apple.finder.LABL", *const kAction = @"com.apple.finder.ACTN", *const kSearch = @"com.apple.finder.SRCH";
static NSArray *ViewSymbols(void) { return @[ @"square.grid.2x2", @"list.bullet", @"rectangle.split.3x1", @"square.grid.3x1.below.line.grid.1x2" ]; }
static NSArray *ViewLabels(void) { return @[ @"as Icons", @"as List", @"as Columns", @"as Gallery" ]; }

/* the content column of the split view: it lays its children out itself (below the toolbar, above the bars) */
@interface FCBrowserContainer : NSView
@property (weak) FCBrowser *owner;
@end
@implementation FCBrowserContainer
- (void)resizeSubviewsWithOldSize:(NSSize)o { [super resizeSubviewsWithOldSize: o]; [(id)self.owner performSelector: @selector(relayout)]; }
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; [(id)self.owner performSelector: @selector(relayout)]; }
@end

static BOOL Pref(NSString *k, BOOL d) { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.finder"))); return v ? [v boolValue] : d; }
static void SetPref(NSString *k, BOOL on) { CFPreferencesSetAppValue((__bridge CFStringRef)k, on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); }

/* the status bar's text: a view that draws its string itself, centred in its bounds.  An NSTextField there came out drawn about its left edge (half a width too far left, under the sidebar,
 * cut) on the first window after a boot of pearOS: the text field's own layers are placed by commits that can be lost, a view with its own drawRect has one layer and one content */
@interface FCStatusLabel : NSView
@property (copy, nonatomic) NSString *stringValue;
@end
@implementation FCStatusLabel
- (void)setStringValue:(NSString *)s { if ([s isEqualToString: _stringValue]) return; _stringValue = [s copy]; [self setNeedsDisplay: YES]; }
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirty
{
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
{ NSWindow *window; NSString *folder; NSMutableArray<NSString *> *back, *forward; NSToolbarItemGroup *navGroup, *viewGroup; NSToolbarItem *shareItem, *tagsItem; NSView<FCFolderContent> *content; FCStatusLabel *status; NSSlider *sizeSlider; NSSearchField *searchField; NSView *pathBar; BOOL statusShown, pathShown; FCBrowserContainer *container; FCSidebarController *sidebarVC; NSSplitViewItem *sidebarItem; FCPreviewPane *pane; NSView *manualRoot, *manualSide; NSInteger viewMode; dispatch_source_t watch; }
@synthesize window = window, folder = folder;

/* a test aid like /tmp/finder-open: /tmp/finder-do holds one command per line for the front window: "select NAME", "info NAME" (Get Info), "settings", "statusbar", "pathbar", "sidebar", "mode N", "size N" (icon size), "frame X Y W H" (top left origin), "dark" */
extern void FCLayerDump(void); extern void FCSolProbe(NSWindow *w); extern void FCShowGetInfo(NSString *path); extern void FCShowSettings(void);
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
		else if ([cmd isEqualToString: @"settings"]) FCShowSettings(); else if ([cmd isEqualToString: @"statusbar"]) [b toggleStatusBar]; else if ([cmd isEqualToString: @"pathbar"]) [b togglePathBar]; else if ([cmd isEqualToString: @"sidebar"]) [b toggleSidebar];
		else if ([cmd isEqualToString: @"frame"]) { NSArray *a = [arg componentsSeparatedByString: @" "]; if (a.count == 4) { NSRect sf = NSScreen.mainScreen.frame; [b.window setFrame: NSMakeRect([a[0] doubleValue], sf.size.height - [a[1] doubleValue] - [a[3] doubleValue], [a[2] doubleValue], [a[3] doubleValue]) display: YES]; } }
		else if ([cmd isEqualToString: @"dark"]) { id ap = [NSClassFromString(@"NSAppearance") performSelector: NSSelectorFromString(@"appearanceNamed:") withObject: @"NSAppearanceNameDarkAqua"]; [NSApp setValue: ap forKey: @"appearance"]; FCDebug(@"dark aid: appearance %@ -> %@ (effective %@)", ap, [NSApp valueForKeyPath: @"appearance.name"], [NSApp valueForKeyPath: @"effectiveAppearance.name"]);
			}       /* the menus too: the system draws a menu with its own appearance, not the application's */
		else if ([cmd isEqualToString: @"solprobe"]) FCSolProbe(b.window);
		else if ([cmd isEqualToString: @"layerdump"]) FCLayerDump();      /* the view and layer tree of every window to /tmp/layerdump-PID.txt (FCLayerDump.m) */
		else if ([cmd isEqualToString: @"theme"]) { void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); void (*set)(int) = sl ? dlsym(sl, "SLSSetAppearanceThemeLegacy") : NULL; if (set) set([arg isEqualToString: @"dark"] ? 1 : 0); FCDebug(@"theme aid: system appearance %@ (SLSSetAppearanceThemeLegacy %p)", arg, set); }      /* the SYSTEM appearance (what Control Center's Dark Mode toggle does): menus and the bar follow it, the "dark" aid above is only this application's */
		else if ([cmd isEqualToString: @"wallpaper"]) { CFPreferencesSetAppValue(CFSTR("DesktopPicture"), (__bridge CFStringRef)arg, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.wsbsd.wallpaper.changed" object: nil userInfo: nil deliverImmediately: YES]; FCDebug(@"wallpaper aid: %@", arg); }      /* "wallpaper PATH": what Change Desktop Background... does after the panel (cmdChangeBackground), without the panel: the menu bar scenes use grey pictures */
		else if ([cmd isEqualToString: @"mode"]) [b setViewMode: arg.integerValue]; else if ([cmd isEqualToString: @"size"]) [b setIconSize: arg.doubleValue];
	}
}
+ (FCBrowser *)browserForFolder:(NSString *)path
{
	if (!gBrowsers) gBrowsers = [NSMutableArray array];
	static dispatch_once_t once; dispatch_once(&once, ^{ [NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { FCTestAid(); }]; });
	FCBrowser *b = [FCBrowser new]; [gBrowsers addObject: b]; [b buildWindow]; [b navigateTo: path history: NO]; [b restoreFolderBounds]; [b.window makeKeyAndOrderFront: nil]; [b relayout]; if (access("/tmp/finder-debug", F_OK) == 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [b dumpLayers]; }); return b;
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
	window.delegate = self; window.releasedWhenClosed = NO; window.minSize = NSMakeSize(300, 200);
	back = [NSMutableArray array]; forward = [NSMutableArray array];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FinderBrowser"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; window.toolbar = tb;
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
}

/* ---- navigation ---- */
static NSArray *ViewCodes(void) { return @[ @"icnv", @"Nlsv", @"clmv", @"glyv" ]; }
- (NSInteger)savedViewMode { id v = [[FCDSStore storeForFolder: folder] valueForName: @"." sid: @"vstl"]; NSUInteger i = [v isKindOfClass: [NSString class]] ? [ViewCodes() indexOfObject: v] : NSNotFound; return i == NSNotFound ? 0 : (NSInteger)i; }
/* the window opens where the folder's .DS_Store (record bwsp, key WindowBounds "{{x, y}, {w, h}}", y from the top of the screen) says it was, as the real Finder does; before the window is ordered in:
 * a frame set on a window that is already on the screen (the test aid "frame") leaves the layers of the sidebar and the toolbar at their old places on pearOS (WindowServer layer positions of a resized window) */
- (void)restoreFolderBounds
{
	NSString *tf = [NSString stringWithContentsOfFile: @"/tmp/finder-frame" encoding: NSUTF8StringEncoding error: NULL];      /* a test aid: "X Y W H" (top left origin) for the next window; read once */
	if (tf.length) { [[NSFileManager defaultManager] removeItemAtPath: @"/tmp/finder-frame" error: NULL]; NSArray *a = [[tf stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsSeparatedByString: @" "];
		if (a.count == 4) { NSRect sf = NSScreen.mainScreen.frame; [window setFrame: NSMakeRect([a[0] doubleValue], sf.size.height - [a[1] doubleValue] - [a[3] doubleValue], [a[2] doubleValue], [a[3] doubleValue]) display: NO]; return; } }
	if (!folder.length || [folder isEqualToString: @"/"]) return; NSDictionary *bw = [[FCDSStore storeForFolder: folder] plistForName: @"." sid: @"bwsp"]; NSString *s = [bw[@"WindowBounds"] isKindOfClass: [NSString class]] ? bw[@"WindowBounds"] : nil; int x, y, w, h;
	if (!s || sscanf(s.UTF8String, "{{%d, %d}, {%d, %d}}", &x, &y, &w, &h) != 4 || w < 300 || h < 200) return;
	NSRect sf = NSScreen.mainScreen.frame; [window setFrame: NSMakeRect(x, sf.size.height - y - h, w, h) display: NO];
}
- (void)saveFolderState
{
	if (!folder.length || [folder isEqualToString: @"/"]) return; FCDSStore *ds = [FCDSStore storeForFolder: folder]; [ds setValue: ViewCodes()[viewMode] type: @"type" forName: @"." sid: @"vstl"];
	NSRect f = window.frame; NSRect sf = NSScreen.mainScreen.frame; NSMutableDictionary *bw = [ds plistForName: @"." sid: @"bwsp"] ?: [NSMutableDictionary dictionary];
	bw[@"WindowBounds"] = [NSString stringWithFormat: @"{{%d, %d}, {%d, %d}}", (int)f.origin.x, (int)(sf.size.height - NSMaxY(f)), (int)f.size.width, (int)f.size.height]; bw[@"ShowSidebar"] = @([self sidebarIsShown]); bw[@"ShowStatusBar"] = @(statusShown); bw[@"ShowPathbar"] = @(pathShown); bw[@"ShowToolbar"] = @YES; [ds setPlist: bw forName: @"." sid: @"bwsp"]; [ds write];
}
- (void)navigateTo:(NSString *)path history:(BOOL)push
{
	if (push && folder && ![folder isEqualToString: path]) { [back addObject: folder]; [forward removeAllObjects]; }
	folder = [path copy]; { NSInteger m = [self savedViewMode]; if (m != viewMode) [self setViewMode: m]; } window.title = [folder isEqualToString: [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"]] ? @"Trash" : folder.lastPathComponent.length ? folder.lastPathComponent : @"Macintosh HD"; window.representedFilename = folder;
	[content setFolder: folder]; [sidebarVC setCurrent: folder]; if (pathShown) [(FCPathBar *)pathBar setFolder: folder owner: self]; [self updateStatus]; [self watchFolder]; [self updateNav];
}
- (NSView<FCFolderContent> *)makeContent:(NSInteger)mode
{
	NSView<FCFolderContent> *v = mode == 1 ? [[FCListContent alloc] initWithFrame: NSZeroRect] : mode == 2 ? [[FCColumnContent alloc] initWithFrame: NSZeroRect] : mode == 3 ? [[FCGalleryContent alloc] initWithFrame: NSZeroRect] : [[FCIconContent alloc] initWithFrame: NSZeroRect];
	v.owner = self; return v;
}
- (void)setViewMode:(NSInteger)m
{
	if (m == viewMode && content) return; BOOL fresh = folder != nil; viewMode = m; if (viewGroup) [self updateViewSwitcher]; NSArray *sel = [content selectedPaths]; NSRect fr = content.frame; NSUInteger mask = content.autoresizingMask; [content removeFromSuperview];
	if (pane) { [pane removeFromSuperview]; pane = nil; } content = [self makeContent: m]; content.frame = fr; content.autoresizingMask = mask; [container addSubview: content]; [content setFolder: folder]; [content selectPaths: sel]; [self updateStatus]; [self relayout]; [window makeFirstResponder: content]; if (fresh) [self saveFolderState];
}
- (void)sliderMoved:(NSSlider *)s { [self setIconSize: s.doubleValue]; }
- (void)setIconSize:(CGFloat)s { if ([content respondsToSelector: @selector(setIconSize:)]) [content setIconSize: s]; }
- (void)setSearch:(NSString *)t { if ([content respondsToSelector: @selector(setFilter:)]) [content setFilter: t]; [self updateStatus]; }
- (void)setSortKey:(NSString *)k { if ([content respondsToSelector: @selector(setSortKey:)]) [content setSortKey: k]; }
- (void)focusSearch { if (searchField) [window makeFirstResponder: searchField]; }
- (void)searchChanged:(NSSearchField *)f { [self setSearch: f.stringValue]; }
- (NSInteger)viewMode { return viewMode; }
/* new views every time the bar is shown: a status bar or slider that was removed and added again stayed blank on pearOS (a view that was not drawn at its first commit is not drawn later) */
- (void)makeStatusViews
{
	double v = sizeSlider ? sizeSlider.doubleValue : 64; NSString *t = status.stringValue;
	status = [[FCStatusLabel alloc] initWithFrame: NSMakeRect(0, 5, 720, 18)]; status.autoresizingMask = NSViewWidthSizable;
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
	if (viewMode == 3) return 240;
	if (viewMode == 2) { NSArray *s = [content selectedPaths]; if (s.count == 1 && !FCPathIsFolderLike(s[0])) return 240; }
	return 0;
}
- (void)relayout
{
	if (!container.window) return; NSRect b = container.bounds; CGFloat top = 0, cw = NSHeight(window.contentView.bounds);
	if (cw > 0) { top = cw - NSMaxY(window.contentLayoutRect); if (top < 0 || top > 120) top = 0; }       /* the toolbar and title bar: the content starts under them */
	CGFloat W = NSWidth(b), H = NSHeight(b) - top, bottom = 0, pw = [self paneWidth];
	if (pathShown) { pathBar.frame = NSMakeRect(0, 0, W, 24); bottom += 24; } if (statusShown) { status.frame = NSMakeRect(0, bottom + 5, pw ? W - pw : W, 18); sizeSlider.frame = NSMakeRect(W - pw - 98, bottom + 6, 82, 16); bottom += 28; }
	content.frame = NSMakeRect(0, bottom, W - pw, H - bottom);
	if (pw) { if (!pane) { pane = [[FCPreviewPane alloc] initWithFrame: NSZeroRect gallery: viewMode == 3]; [container addSubview: pane]; [pane setPaths: [content selectedPaths]]; } pane.frame = NSMakeRect(W - pw, bottom, pw, H - bottom); pane.hidden = NO; }
	else if (pane) { [pane removeFromSuperview]; pane = nil; }       /* removed, not hidden: see toggleStatusBar */
}
- (void)updateNav { if (navGroup.subitems.count == 2) { navGroup.subitems[0].enabled = back.count > 0; navGroup.subitems[1].enabled = forward.count > 0; } }
- (void)goBack { if (!back.count) return; NSString *p = back.lastObject; [back removeLastObject]; [forward addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goForward { if (!forward.count) return; NSString *p = forward.lastObject; [forward removeLastObject]; [back addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goEnclosing { NSString *up = folder.stringByDeletingLastPathComponent; if (up.length && ![up isEqualToString: folder]) [self navigateTo: up history: YES]; }
- (void)openItem:(NSString *)path { if (FCPathIsFolderLike(path)) [self navigateTo: path history: YES]; else [[FCController shared] openPath: path]; }
- (void)updateStatus
{
	NSUInteger n = content.itemCount, sel = [content selectedPaths].count; NSDictionary *fs = [[NSFileManager defaultManager] attributesOfFileSystemForPath: folder error: NULL]; unsigned long long free = [fs[NSFileSystemFreeSize] unsignedLongLongValue];
	status.stringValue = sel ? [NSString stringWithFormat: @"%lu of %lu selected", (unsigned long)sel, (unsigned long)n] : [NSString stringWithFormat: @"%lu item%@, %@ available", (unsigned long)n, n == 1 ? @"" : @"s", FCSizeString(free)];
	FCDebug(@"updateStatus: '%@' status frame %@ superview %@ container %@ slider %@", status.stringValue, NSStringFromRect(status.frame), status.superview, NSStringFromRect(container.frame), NSStringFromRect(sizeSlider.frame));
}
- (void)selectionChanged { [self updateStatus]; { BOOL on = [content selectedPaths].count > 0; shareItem.enabled = on; tagsItem.enabled = on; }       /* Share and Edit Tags are dimmed with nothing selected (the real Finder) */  [[FCController shared] contextChanged]; if (viewMode >= 2) { [self relayout]; [pane setPaths: [content selectedPaths]]; } }
- (void)watchFolder
{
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
- (void)windowWillClose:(NSNotification *)n { [self saveFolderState]; if (watch) dispatch_source_cancel(watch); watch = nil; [gBrowsers removeObject: self]; }
- (void)windowDidBecomeKey:(NSNotification *)n { [[FCController shared] contextChanged]; }

/* ---- the toolbar: the items of the real Finder window, in its order (measured: back/forward, the title, the view modes, Group By, Share, Edit Tags, Action, Search; adjacent items share one glass capsule) ---- */
- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return @[ kBack, NSToolbarFlexibleSpaceItemIdentifier, kViews, kGroup, NSToolbarSpaceItemIdentifier, kShare, kTags, kAction, NSToolbarSpaceItemIdentifier, kSearch ]; }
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
	for (NSArray *r in @[ @[ @"None", @"none" ], @[ @"Name", @"name" ], @[ @"Kind", @"kind" ], @[ @"Date Modified", @"modified" ], @[ @"Date Created", @"created" ], @[ @"Size", @"size" ] ]) { NSMenuItem *i = [m addItemWithTitle: r[0] action: @selector(groupChosen:) keyEquivalent: @""]; i.target = self; i.representedObject = r[1]; }
	return m;
}
- (void)groupChosen:(NSMenuItem *)i { [self setSortKey: i.representedObject]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)ident willBeInsertedIntoToolbar:(BOOL)flag
{
	if ([ident isEqualToString: kBack]) {
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: ident images: @[ [self symbol: @"chevron.left" size: 15] ?: [NSImage new], [self symbol: @"chevron.right" size: 15] ?: [NSImage new] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Back", @"Forward" ] target: self action: @selector(navClicked:)];
		g.label = @"Back/Forward"; g.paletteLabel = @"Back/Forward"; g.navigational = YES; navGroup = g;       /* navigational items sit at the leading edge, before the title (real Finder) */ [self updateNav]; return g;
	}
	if ([ident isEqualToString: kViews]) {
		NSMutableArray *ims = [NSMutableArray array]; for (NSString *n in ViewSymbols()) [ims addObject: [self symbol: n size: 15] ?: [NSImage new]];
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: ident images: ims selectionMode: NSToolbarItemGroupSelectionModeSelectOne labels: ViewLabels() target: self action: @selector(viewClicked:)];
		g.label = @"View"; g.paletteLabel = @"View"; g.toolTip = @"Choose how to view items"; g.selectedIndex = viewMode; viewGroup = g;
		/* the real Finder (TViewSwitcherToolbarItemGroup initWithItemIdentifier:...): setBordered:YES, setSelectionMode: SelectOne, setControlRepresentation:, setMenuFormRepresentation:, and it shows ONE pop-up button with the current view's glyph and its up/down chevrons (AX: AXPopUpButton "icon view" in a group) */
		[g setBordered: YES]; g.controlRepresentation = NSToolbarItemGroupControlRepresentationCollapsed; [self updateViewSwitcher]; return g;
	}
	if ([ident isEqualToString: kGroup]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: ident]; it.label = @"Group By"; it.toolTip = @"Choose how to group items"; it.image = [self symbol: @"square.grid.3x1.below.line.grid.1x2" size: 15]; it.menu = [self groupMenu]; it.showsIndicator = YES; return it; }
	if ([ident isEqualToString: kAction]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: ident]; it.label = @"Action"; it.toolTip = @"Show actions for the selected items"; it.image = [self symbol: @"ellipsis" size: 15]; it.menu = [self actionMenu]; it.showsIndicator = NO; return it; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident];
	if ([ident isEqualToString: kShare]) { it.label = @"Share"; it.toolTip = @"Share"; it.image = [self symbol: @"square.and.arrow.up" size: 15]; it.target = self; it.action = @selector(noop:); shareItem = it; it.enabled = [content selectedPaths].count > 0; }
	else if ([ident isEqualToString: kTags]) { it.label = @"Edit Tags"; it.toolTip = @"Add tags to the selected items"; it.image = [self symbol: @"tag" size: 15]; it.target = self; it.action = @selector(noop:); tagsItem = it; it.enabled = [content selectedPaths].count > 0; }
	else if ([ident isEqualToString: kSearch]) {
		NSSearchToolbarItem *si = [[NSSearchToolbarItem alloc] initWithItemIdentifier: ident]; si.label = @"Search"; searchField = si.searchField; searchField.target = self; searchField.action = @selector(searchChanged:); si.preferredWidthForSearchField = 160; return si;
	}
	return it;
}
- (void)noop:(id)s { }
- (void)navClicked:(NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self goBack]; else [self goForward]; }
- (void)viewClicked:(NSToolbarItemGroup *)g { [self setViewMode: g.selectedIndex]; }
/* the collapsed pop-up shows the glyph and the name of the current view (setCollapsedRepresentationImage: / Label: are what the real Finder calls) */
- (void)updateViewSwitcher
{
	if (!viewGroup || viewMode < 0 || viewMode > 3) return; viewGroup.selectedIndex = viewMode;
	SEL si = NSSelectorFromString(@"setCollapsedRepresentationImage:"), sl = NSSelectorFromString(@"setCollapsedRepresentationLabel:");
	if ([viewGroup respondsToSelector: si]) ((void (*)(id, SEL, id))objc_msgSend)(viewGroup, si, [self symbol: ViewSymbols()[viewMode] size: 15]);
	if ([viewGroup respondsToSelector: sl]) ((void (*)(id, SEL, id))objc_msgSend)(viewGroup, sl, @[ @"icon view", @"list view", @"column view", @"gallery view" ][viewMode]);
}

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
