/* The browser window: unified toolbar (sidebar button, back/forward, Smart Search capsule, share, new tab, tab overview), the floating sidebar
 * (NSSplitViewController sidebar item: AppKit draws the glass panel), the tab bar, the page view (WKWebView) and the tab overview.
 * Measured on Safari 26.6.2 (macOS 26.7.2 Mac VM, 2026-12-17): window 1240 x 697, toolbar 52 pt, tab bar 32 pt, capsule 476 x 31.  Written for pearOS, BSD-2-Clause. */
#import "Pafari.h"
#include <objc/runtime.h>

static NSColor *PDyn(CGFloat lw, CGFloat la, CGFloat dw, CGFloat da) {
	return [NSColor colorWithName: nil dynamicProvider: ^NSColor *(NSAppearance *a) {
		BOOL dark = [a bestMatchFromAppearancesWithNames: @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] == NSAppearanceNameDarkAqua;
		return dark ? [NSColor colorWithWhite: dw alpha: da] : [NSColor colorWithWhite: lw alpha: la];
	}];
}
static NSString *const kStartTitle = @"Start Page";

#pragma mark Search
static NSString *PSearchTemplate(void) {
	NSString *id_ = [PPrefs() stringForKey: @"SearchProviderIdentifier"] ?: @"Google";
	NSDictionary *t = @{@"Google": @"https://www.google.com/search?q=%@", @"Yahoo": @"https://search.yahoo.com/search?p=%@", @"Bing": @"https://www.bing.com/search?q=%@", @"DuckDuckGo": @"https://duckduckgo.com/?q=%@", @"Ecosia": @"https://www.ecosia.org/search?q=%@"};
	return t[id_] ?: t[@"Google"];
}
/* what the Smart Search field does with the text: an address, or a search */
static NSURL *PURLFromInput(NSString *s) {
	s = [s stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (!s.length) return nil;
	if ([s containsString: @"://"] || [s hasPrefix: @"about:"] || [s hasPrefix: @"data:"] || [s hasPrefix: @"file:"] || [s hasPrefix: @"javascript:"]) { NSURL *u = [NSURL URLWithString: s]; if (u) return u; }
	if (![s containsString: @" "] && ([s containsString: @"."] || [s hasPrefix: @"localhost"]) && ![s hasPrefix: @"."] && ![s hasSuffix: @"."]) { NSURL *u = [NSURL URLWithString: [@"https://" stringByAppendingString: s]]; if (u.host.length) return u; }
	NSString *q = [s stringByAddingPercentEncodingWithAllowedCharacters: NSCharacterSet.URLQueryAllowedCharacterSet];
	return [NSURL URLWithString: [NSString stringWithFormat: PSearchTemplate(), q]];
}

/* a file: address needs a read-access grant (WKWebView refuses it in loadRequest:); everything else is an ordinary request */
static void PLoad(WKWebView *wv, NSURL *u) {
	if (u.isFileURL) [wv loadFileURL: u allowingReadAccessToURL: [u URLByDeletingLastPathComponent]]; else [wv loadRequest: [NSURLRequest requestWithURL: u]];
}

#pragma mark Tab
@implementation PTab
- (BOOL)isStart { return self.webView == nil; }
@end

#pragma mark Downloads (WKDownload: no Safari download list window yet)
@interface PDownloads : NSObject <WKDownloadDelegate>
+ (instancetype)shared;
@end
@implementation PDownloads {
	NSMutableDictionary<NSValue *, NSURL *> *_dest;
}
+ (instancetype)shared { static PDownloads *d; static dispatch_once_t o; dispatch_once(&o, ^{ d = [PDownloads new]; d->_dest = [NSMutableDictionary dictionary]; }); return d; }
- (void)download: (WKDownload *)dl decideDestinationUsingResponse: (NSURLResponse *)r suggestedFilename: (NSString *)name completionHandler: (void (^)(NSURL *))done {
	NSString *dir = [PPrefs() stringForKey: PKeyDownloadsPath].stringByExpandingTildeInPath ?: [NSHomeDirectory() stringByAppendingPathComponent: @"Downloads"];
	NSURL *u = [NSURL fileURLWithPath: [dir stringByAppendingPathComponent: name.length ? name : @"Unknown"]]; int n = 1;
	while ([NSFileManager.defaultManager fileExistsAtPath: u.path]) { u = [NSURL fileURLWithPath: [dir stringByAppendingPathComponent: [NSString stringWithFormat: @"%@ %d.%@", name.stringByDeletingPathExtension, n++, name.pathExtension]]]; }
	_dest[[NSValue valueWithNonretainedObject: dl]] = u; done(u);
}
- (void)downloadDidFinish: (WKDownload *)dl {
	NSURL *u = _dest[[NSValue valueWithNonretainedObject: dl]]; [_dest removeObjectForKey: [NSValue valueWithNonretainedObject: dl]];
	BOOL on = [PPrefs() objectForKey: PKeyAutoOpenSafeDownloads] ? [PPrefs() boolForKey: PKeyAutoOpenSafeDownloads] : YES;   /* "Open safe files after downloading": default on, as measured */
	if (on && u) { UTType *t = [UTType typeWithFilenameExtension: u.pathExtension]; if (t && ([t conformsToType: UTTypeMovie] || [t conformsToType: UTTypeImage] || [t conformsToType: UTTypeAudio] || [t conformsToType: UTTypeText] || [t conformsToType: UTTypeArchive])) [NSWorkspace.sharedWorkspace openURL: u]; }
}
- (void)download: (WKDownload *)dl didFailWithError: (NSError *)e resumeData: (NSData *)d { [_dest removeObjectForKey: [NSValue valueWithNonretainedObject: dl]]; }
@end

#pragma mark Tab bar (the separate tab bar under the toolbar)
@interface PTabBar : NSView
@property (weak) PBrowser *browser;
@end
@implementation PTabBar {
	NSInteger _hover; NSTrackingArea *_ta;
}
- (BOOL)isFlipped { return YES; }
- (void)updateTrackingAreas { [super updateTrackingAreas]; if (_ta) [self removeTrackingArea: _ta]; _ta = [[NSTrackingArea alloc] initWithRect: self.bounds options: NSTrackingMouseMoved | NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner: self userInfo: nil]; [self addTrackingArea: _ta]; }
- (NSRect)rectOfTab: (NSInteger)i { NSUInteger n = self.browser.tabs.count; CGFloat w = NSWidth(self.bounds) / MAX(n, 1); return NSMakeRect(w * i, 0, w, NSHeight(self.bounds)); }
- (NSInteger)tabAt: (NSPoint)p { NSUInteger n = self.browser.tabs.count; if (!n) return -1; NSInteger i = (NSInteger)(p.x / (NSWidth(self.bounds) / n)); return i >= 0 && i < (NSInteger)n ? i : -1; }
- (void)drawRect: (NSRect)r {
	[PDyn(.5, .14, 1, .10) setFill]; [[NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: 16 yRadius: 16] fill];
	NSArray<PTab *> *tabs = self.browser.tabs;
	for (NSUInteger i = 0; i < tabs.count; i++) {
		PTab *t = tabs[i]; NSRect tr = [self rectOfTab: i]; BOOL sel = t == self.browser.current;
		if (sel) { [PDyn(1, .82, .5, .45) setFill]; NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(tr, 0, 0) xRadius: 16 yRadius: 16]; [p fill]; [PDyn(0, .08, 1, .08) setStroke]; [p stroke]; }
		NSString *title = t.title.length ? t.title : (t.isStart ? kStartTitle : t.URL.host ?: @"");
		NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentLeft; ps.lineBreakMode = NSLineBreakByTruncatingTail;
		NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: sel ? NSColor.labelColor : NSColor.secondaryLabelColor, NSParagraphStyleAttributeName: ps};
		NSSize ts = [title sizeWithAttributes: a]; CGFloat iw = t.isStart ? 22 : 0; CGFloat tw = MIN(ts.width, NSWidth(tr) - 70);
		CGFloat x = NSMinX(tr) + (NSWidth(tr) - tw - iw) / 2;
		if (t.isStart) { NSImage *im = PSym(@"star", nil); [im drawInRect: NSMakeRect(x, (NSHeight(tr) - 15) / 2, 16, 15) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: sel ? 0.8 : 0.55 respectFlipped: YES hints: nil]; }
		[title drawInRect: NSMakeRect(x + iw, (NSHeight(tr) - ts.height) / 2, tw + 2, ts.height) withAttributes: a];
		if ((NSInteger)i == _hover) { NSImage *im = PSym(@"xmark", @"Close Tab"); [im drawInRect: NSMakeRect(NSMinX(tr) + 14, (NSHeight(tr) - 12) / 2, 12, 12) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 0.7 respectFlipped: YES hints: nil]; }
	}
}
- (void)mouseMoved: (NSEvent *)e { NSInteger h = [self tabAt: [self convertPoint: e.locationInWindow fromView: nil]]; if (h != _hover) { _hover = h; [self setNeedsDisplay: YES]; } }
- (void)mouseExited: (NSEvent *)e { _hover = -1; [self setNeedsDisplay: YES]; }
- (void)mouseDown: (NSEvent *)e {
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger i = [self tabAt: p]; if (i < 0) return; PTab *t = self.browser.tabs[i];
	if (p.x - NSMinX([self rectOfTab: i]) < 32 && i == _hover) [self.browser closeTab: t]; else [self.browser selectTab: t];
}
- (NSMenu *)menuForEvent: (NSEvent *)e {
	NSInteger i = [self tabAt: [self convertPoint: e.locationInWindow fromView: nil]]; if (i < 0) return nil; PTab *t = self.browser.tabs[i];
	NSMenu *m = [NSMenu new]; PBrowser *b = self.browser;
	void (^add)(NSString *, void (^)(void)) = ^(NSString *title, void (^act)(void)) { NSMenuItem *it = [m addItemWithTitle: title action: @selector(pfRun:) keyEquivalent: @""]; it.target = it; it.representedObject = [act copy]; };
	add(@"Close Tab", ^{ [b closeTab: t]; });
	add(@"Close Other Tabs", ^{ for (PTab *o in [b.tabs copy]) if (o != t) [b closeTab: o]; });
	[m addItem: NSMenuItem.separatorItem];
	add(@"Reload Tab", ^{ [t.webView reload]; });
	add(@"Duplicate Tab", ^{ if (t.URL) [b newTab: t.URL select: YES]; });
	return m;
}
@end
@implementation NSMenuItem (PafariRun)
- (void)pfRun: (id)s { void (^b)(void) = self.representedObject; if (b) b(); }
@end

#pragma mark Tab overview
@interface PCardView : NSView
@property (weak) PTab *tab; @property (strong) NSImage *thumb; @property (copy) void (^pick)(PTab *); @property BOOL isPlus;
@end
@implementation PCardView
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)r {
	NSRect b = self.bounds; NSBezierPath *clip = [NSBezierPath bezierPathWithRoundedRect: b xRadius: 14 yRadius: 14]; [clip addClip];
	if (self.isPlus) { [PDyn(0, .12, 1, .12) setFill]; NSRectFill(b); NSImage *p = PSym(@"plus", @"New Tab"); NSImageSymbolConfiguration *c = [NSImageSymbolConfiguration configurationWithPointSize: 64 weight: NSFontWeightLight]; p = [p imageWithSymbolConfiguration: c]; [p drawInRect: NSMakeRect(NSMidX(b) - 32, NSMidY(b) - 32, 64, 64) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: .6 respectFlipped: YES hints: nil]; return; }
	[NSColor.windowBackgroundColor setFill]; NSRectFill(b);
	NSRect head = NSMakeRect(0, 0, NSWidth(b), 36); [NSColor.controlBackgroundColor setFill]; NSRectFill(head);
	NSString *title = self.tab.title.length ? self.tab.title : (self.tab.isStart ? kStartTitle : self.tab.URL.host ?: @"");
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter; ps.lineBreakMode = NSLineBreakByTruncatingTail;
	NSDictionary *a = @{NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.labelColor, NSParagraphStyleAttributeName: ps};
	[title drawInRect: NSMakeRect(40, 10, NSWidth(b) - 80, 18) withAttributes: a];
	if (self.thumb) [self.thumb drawInRect: NSMakeRect(0, 36, NSWidth(b), NSHeight(b) - 36) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
}
- (void)mouseDown: (NSEvent *)e { if (self.pick) self.pick(self.tab); }
@end

@interface PTabOverview : NSView
@property (weak) PBrowser *browser;
- (void)rebuildFor: (PBrowser *)b filter: (NSString *)f;
@end
@implementation PTabOverview {
	NSSearchField *_search; PBrowser *_b; NSMutableArray<PCardView *> *_cards; NSScrollView *_sv; NSView *_doc;
}
- (BOOL)isFlipped { return YES; }
- (instancetype)initWithFrame: (NSRect)f {
	if (!(self = [super initWithFrame: f])) return nil;
	self.wantsLayer = YES; self.layer.backgroundColor = [NSColor colorWithSRGBRed: .93 green: .93 blue: .93 alpha: 1].CGColor;   /* opaque: the page behind must not show through */
	_search = [[NSSearchField alloc] initWithFrame: NSMakeRect(NSWidth(f) - 190, 7, 180, 24)]; _search.placeholderString = @"Search Tabs"; _search.autoresizingMask = NSViewMinXMargin; _search.target = self; _search.action = @selector(filter:); [self addSubview: _search];
	_sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 38, NSWidth(f), NSHeight(f) - 38)]; _sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _sv.drawsBackground = NO; _sv.hasVerticalScroller = YES; _sv.scrollerStyle = NSScrollerStyleOverlay;
	_doc = [[NSView alloc] initWithFrame: _sv.bounds]; _sv.documentView = _doc; [self addSubview: _sv];
	return self;
}
- (void)filter: (id)s { [self rebuildFor: _b filter: _search.stringValue]; }
- (void)rebuildFor: (PBrowser *)b filter: (NSString *)f {
	_b = b; for (NSView *v in [_doc.subviews copy]) [v removeFromSuperview]; _cards = [NSMutableArray array];
	CGFloat W = NSWidth(self.bounds), cw = 467, ch = 268, gap = 82, mx = 112; NSInteger cols = MAX(1, (NSInteger)((W - 2 * mx + gap) / (cw + gap)));
	mx = (W - cols * cw - (cols - 1) * gap) / 2; NSInteger i = 0; __weak PTabOverview *ws = self;
	NSMutableArray *list = [NSMutableArray array];
	for (PTab *t in b.tabs) { if (f.length && ![(t.title ?: @"") localizedCaseInsensitiveContainsString: f] && ![t.URL.absoluteString localizedCaseInsensitiveContainsString: f]) continue; [list addObject: t]; }
	for (PTab *t in list) {
		PCardView *c = [[PCardView alloc] initWithFrame: NSMakeRect(mx + (i % cols) * (cw + gap), 31 + (i / cols) * (ch + 50), cw, ch)]; c.tab = t; c.wantsLayer = YES; c.layer.cornerRadius = 14; c.layer.masksToBounds = YES;
		c.pick = ^(PTab *p) { [ws.browser selectTab: p]; [ws.browser toggleOverview: nil]; }; [_doc addSubview: c]; [_cards addObject: c]; i++;
		if (t.webView) [t.webView takeSnapshotWithConfiguration: nil completionHandler: ^(NSImage *im, NSError *e) { c.thumb = im; [c setNeedsDisplay: YES]; }];
		else { PStartPage *sp = objc_getAssociatedObject(t, "page"); if (sp) { NSBitmapImageRep *rep = [sp bitmapImageRepForCachingDisplayInRect: sp.bounds]; [sp cacheDisplayInRect: sp.bounds toBitmapImageRep: rep]; NSImage *im = [[NSImage alloc] initWithSize: sp.bounds.size]; [im addRepresentation: rep]; c.thumb = im; } }
	}
	if (!f.length) { PCardView *p = [[PCardView alloc] initWithFrame: NSMakeRect(mx + (i % cols) * (cw + gap), 31 + (i / cols) * (ch + 50), cw, ch)]; p.isPlus = YES; p.wantsLayer = YES; p.layer.cornerRadius = 14; p.layer.masksToBounds = YES; p.pick = ^(PTab *x) { [ws.browser newTab: nil select: YES]; [ws.browser toggleOverview: nil]; }; [_doc addSubview: p]; i++; }
	_doc.frame = NSMakeRect(0, 0, W, 31 + ((i + cols - 1) / cols) * (ch + 50) + 40);
}
@end

#pragma mark Sidebar
@interface PSideRow : NSObject
@property (copy) NSString *title, *symbol, *url; @property (weak) PTab *tab; @property BOOL header, group; @property NSInteger kind;  /* kind: 1 bookmarks, 2 reading list, 3 shared */
@property (strong) NSMutableArray<PSideRow *> *kids;
@end
@implementation PSideRow
@end

#pragma mark Browser
static NSMutableArray<PBrowser *> *sAll;

@interface PFlipHost : NSView @end
@implementation PFlipHost
- (BOOL)isFlipped { return YES; }
@end

@interface PMainView : NSView
@property (weak) PBrowser *browser; @property (nonatomic) BOOL startBackground;
@end
@implementation PMainView
- (BOOL)isFlipped { return YES; }
- (BOOL)wantsUpdateLayer { return NO; }
/* behind a Start Page the whole pane (toolbar included) shows the Start Page background: soft pastel light, our own gradient */
- (void)drawRect: (NSRect)r {
	if (!self.startBackground) return;
	BOOL dark = [self.effectiveAppearance bestMatchFromAppearancesWithNames: @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] == NSAppearanceNameDarkAqua;
	NSGradient *g = dark ? [[NSGradient alloc] initWithColorsAndLocations: [NSColor colorWithSRGBRed: .12 green: .15 blue: .20 alpha: 1], 0.0, [NSColor colorWithSRGBRed: .16 green: .16 blue: .18 alpha: 1], 0.55, [NSColor colorWithSRGBRed: .22 green: .17 blue: .17 alpha: 1], 1.0, nil]
	  : [[NSGradient alloc] initWithColorsAndLocations: [NSColor colorWithSRGBRed: .80 green: .87 blue: .91 alpha: 1], 0.0, [NSColor colorWithSRGBRed: .90 green: .91 blue: .91 alpha: 1], 0.55, [NSColor colorWithSRGBRed: .96 green: .89 blue: .85 alpha: 1], 1.0, nil];
	[g drawInRect: self.bounds angle: 300];
}
- (void)setStartBackground: (BOOL)b { if (_startBackground != b) { _startBackground = b; [self setNeedsDisplay: YES]; } }
- (void)layout { [super layout]; [self.browser relayout]; }
@end

@interface PBrowser () <NSOutlineViewDataSource, NSOutlineViewDelegate, NSSharingServicePickerToolbarItemDelegate, NSSearchFieldDelegate>
@end

@implementation PBrowser {
	NSWindow *_win; BOOL _priv; NSMutableArray<PTab *> *_tabs; WKWebViewConfiguration *_cfg;
	NSSplitViewController *_split; NSSplitViewItem *_sideItem; PMainView *_main; PTabBar *_tabBar; NSView *_page; PTabOverview *_overview;
	NSSearchField *_addr; NSView *_addrHost; NSProgressIndicator *_prog; NSOutlineView *_outline; NSMutableArray<PSideRow *> *_rows; NSInteger _sbMode;
	NSToolbarItemGroup *_navItem; NSToolbarItem *_sidebarItem; NSArray *_tabObservers;
}
@synthesize window = _win, priv = _priv, tabs = _tabs;
+ (NSMutableArray<PBrowser *> *)all { if (!sAll) sAll = [NSMutableArray array]; return sAll; }
+ (PBrowser *)active { for (PBrowser *b in sAll) if (b.window == NSApp.keyWindow) return b; for (PBrowser *b in sAll) if (b.window.isMainWindow) return b; return sAll.lastObject; }

- (instancetype)initPrivate: (BOOL)priv {
	if (!(self = [super init])) return nil;
	_priv = priv; _tabs = [NSMutableArray array]; [[PBrowser all] addObject: self];
	_cfg = [WKWebViewConfiguration new]; _cfg.applicationNameForUserAgent = @"Version/26.6.2 Safari/605.1.15";
	if (priv) _cfg.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
	_cfg.preferences.javaScriptCanOpenWindowsAutomatically = YES; _cfg.preferences.fraudulentWebsiteWarningEnabled = [PPrefs() objectForKey: @"WarnAboutFraudulentWebsites"] ? [PPrefs() boolForKey: @"WarnAboutFraudulentWebsites"] : YES;
	if ([PPrefs() objectForKey: @"WebKitJavaScriptEnabled"] && ![PPrefs() boolForKey: @"WebKitJavaScriptEnabled"]) _cfg.defaultWebpagePreferences.allowsContentJavaScript = NO;
	[self buildWindow];
	return self;
}

- (void)buildWindow {
	NSRect vis = NSScreen.mainScreen.visibleFrame; CGFloat W = MIN(1240, vis.size.width - 40), H = MIN(697, vis.size.height);
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, W, H) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(500, 300); _win.delegate = self; _win.title = kStartTitle;
	if (_priv) _win.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua];
	[_win setFrame: NSMakeRect(NSMinX(vis) + 20, NSMaxY(vis) - H, W, H) display: NO];
	if (!_priv) { if (![_win setFrameUsingName: @"BrowserWindowFrame"]) {}; [_win setFrameAutosaveName: @"BrowserWindowFrame"]; }
	if (PBrowser.all.count > 1) { NSRect f = _win.frame; f.origin.x += 22 * (PBrowser.all.count - 1); f.origin.y -= 22 * (PBrowser.all.count - 1); [_win setFrame: f display: NO]; }

	_main = [[PMainView alloc] initWithFrame: NSMakeRect(0, 0, W - 240, H)]; _main.browser = self;
	_tabBar = [[PTabBar alloc] initWithFrame: NSMakeRect(8, 0, 200, 32)]; _tabBar.browser = self; _tabBar.autoresizingMask = NSViewNotSizable; [_main addSubview: _tabBar];
	_page = [[PFlipHost alloc] initWithFrame: NSMakeRect(0, 0, 100, 100)]; [_main addSubview: _page];
	NSViewController *mainVC = [NSViewController new]; mainVC.view = _main;

	NSView *side = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 240, H)];
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 8, 240, H - 8 - 56)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.drawsBackground = NO; sv.hasVerticalScroller = NO; sv.automaticallyAdjustsContentInsets = NO; sv.contentInsets = NSEdgeInsetsZero; [side addSubview: sv];
	_outline = [[NSOutlineView alloc] initWithFrame: sv.bounds]; _outline.style = NSTableViewStyleSourceList; _outline.headerView = nil; _outline.backgroundColor = NSColor.clearColor; _outline.floatsGroupRows = NO; _outline.indentationPerLevel = 0;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [_outline addTableColumn: col]; _outline.outlineTableColumn = nil; _outline.dataSource = self; _outline.delegate = self; sv.documentView = _outline;
	NSViewController *sideVC = [NSViewController new]; sideVC.view = side;
	_split = [NSSplitViewController new]; _sideItem = [NSSplitViewItem sidebarWithViewController: sideVC]; _sideItem.minimumThickness = 200; _sideItem.maximumThickness = 320; _sideItem.preferredThicknessFraction = 240.0 / W;
	_sideItem.canCollapse = YES; [_split addSplitViewItem: _sideItem]; [_split addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"BrowserStandaloneTabBarToolbarIdentifier-v3.1"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.allowsUserCustomization = NO;
	_win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	NSRect keep = _win.frame; _win.contentViewController = _split; [_win setFrame: keep display: NO];
	_sideItem.collapsed = ![PPrefs() objectForKey: PKeyShowSidebarInNewWindows] ? NO : ![PPrefs() boolForKey: PKeyShowSidebarInNewWindows]; _sideItem.collapsed = YES;   /* a new window starts without the sidebar (View > Show Sidebar), the private one too (measured) */
	[self rebuildRows];
}

#pragma mark Toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[@"pf.sidebar", NSToolbarSidebarTrackingSeparatorItemIdentifier, @"pf.nav", NSToolbarFlexibleSpaceItemIdentifier, @"pf.address", NSToolbarFlexibleSpaceItemIdentifier, NSToolbarSpaceItemIdentifier, NSToolbarSpaceItemIdentifier, NSToolbarSpaceItemIdentifier, NSToolbarSpaceItemIdentifier, @"pf.share", @"pf.newtab", @"pf.overview"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)ident willBeInsertedIntoToolbar: (BOOL)flag {
	if ([ident isEqual: @"pf.sidebar"]) {
		NSMenuToolbarItem *m = [[NSMenuToolbarItem alloc] initWithItemIdentifier: ident]; m.image = PSym(@"sidebar.left", @"Show Sidebar"); m.target = self; m.action = @selector(toggleSidebarAction:); m.toolTip = @"Show sidebar"; m.label = @"Sidebar"; m.showsIndicator = YES;
		NSMenu *menu = [NSMenu new]; [menu addItemWithTitle: @"New Empty Tab Group" action: NULL keyEquivalent: @""]; [menu addItemWithTitle: @"New Tab Group with This Tab" action: NULL keyEquivalent: @""]; m.menu = menu;
		_sidebarItem = m; return m;
	}
	if ([ident isEqual: @"pf.nav"]) {
		NSToolbarItem *b = [[NSToolbarItem alloc] initWithItemIdentifier: @"pf.back"]; b.image = PSym(@"chevron.left", @"Go back"); b.toolTip = @"Show the previous page"; b.target = self; b.action = @selector(goBack:); b.label = @"Back";
		NSToolbarItem *f = [[NSToolbarItem alloc] initWithItemIdentifier: @"pf.fwd"]; f.image = PSym(@"chevron.right", @"Go forward"); f.toolTip = @"Show the next page"; f.target = self; f.action = @selector(goForward:); f.label = @"Forward";
		NSToolbarItemGroup *g = [[NSToolbarItemGroup alloc] initWithItemIdentifier: ident]; g.subitems = @[b, f]; g.controlRepresentation = NSToolbarItemGroupControlRepresentationExpanded; g.selectionMode = NSToolbarItemGroupSelectionModeMomentary; g.label = @"Back/Forward"; _navItem = g; return g;
	}
	if ([ident isEqual: @"pf.address"]) {
		NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; _addr = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 476, 31)];
		_addr.placeholderString = @"Search or enter website name"; _addr.alignment = NSTextAlignmentCenter; _addr.delegate = self; _addr.target = self; _addr.action = @selector(addressEntered:); _addr.sendsSearchStringImmediately = NO; _addr.sendsWholeSearchString = YES;
		_addr.cell.scrollable = YES; _addr.controlSize = NSControlSizeLarge; _addr.font = [NSFont systemFontOfSize: 13]; _addr.accessibilityLabel = @"smart search field";
		_addrHost = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 476, 31)]; _addr.frame = _addrHost.bounds; _addr.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [_addrHost addSubview: _addr];
		_prog = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(16, 0, 444, 3)]; _prog.style = NSProgressIndicatorStyleBar; _prog.indeterminate = NO; _prog.minValue = 0; _prog.maxValue = 1; _prog.hidden = YES; _prog.autoresizingMask = NSViewWidthSizable; [_addrHost addSubview: _prog];
		_addrHost.translatesAutoresizingMaskIntoConstraints = NO; [_addrHost.widthAnchor constraintGreaterThanOrEqualToConstant: 300].active = YES; [_addrHost.widthAnchor constraintLessThanOrEqualToConstant: 500].active = YES; [_addrHost.heightAnchor constraintEqualToConstant: 31].active = YES;
		it.view = _addrHost; it.label = @"Smart Search field"; if ([it respondsToSelector: @selector(setHidesSharedBackground:)]) [it setValue: @YES forKey: @"hidesSharedBackground"];
		return it;
	}
	if ([ident isEqual: @"pf.pad"]) { /* the capsule of the original is centered on the window, the groups on its two sides are not equally wide: this blank item evens them */
		NSToolbarItem *p = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 132, 10)]; v.translatesAutoresizingMaskIntoConstraints = NO; [v.widthAnchor constraintEqualToConstant: 132].active = YES; [v.heightAnchor constraintEqualToConstant: 10].active = YES; p.view = v; p.label = @""; p.visibilityPriority = NSToolbarItemVisibilityPriorityLow; if ([p respondsToSelector: @selector(setHidesSharedBackground:)]) [p setValue: @YES forKey: @"hidesSharedBackground"]; return p; }
	if ([ident isEqual: @"pf.share"]) { NSSharingServicePickerToolbarItem *s = [[NSSharingServicePickerToolbarItem alloc] initWithItemIdentifier: ident]; s.delegate = self; s.toolTip = @"Share this page"; s.label = @"Share"; return s; }
	if ([ident isEqual: @"pf.newtab"]) { NSToolbarItem *n = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; n.image = PSym(@"plus", @"New Tab"); n.target = self; n.action = @selector(newTabAction:); n.toolTip = @"Open a new tab"; n.label = @"New Tab"; return n; }
	if ([ident isEqual: @"pf.overview"]) { NSToolbarItem *n = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; n.image = PSym(@"square.on.square", @"Tab Overview"); n.target = self; n.action = @selector(toggleOverview:); n.toolTip = @"Show tab overview"; n.label = @"Tab Overview"; return n; }
	return nil;
}
- (NSArray *)itemsForSharingServicePickerToolbarItem: (NSSharingServicePickerToolbarItem *)item { return _current.URL ? @[_current.URL] : @[]; }

#pragma mark Tabs
- (PTab *)newTab: (NSURL *)url select: (BOOL)select {
	PTab *t = [PTab new]; t.browser = self; t.title = @"";
	if (url) [self attachWebView: t]; else { t.title = kStartTitle; PStartPage *sp = [[PStartPage alloc] initWithFrame: _page.bounds priv: _priv]; __weak PBrowser *ws = self; sp.openURL = ^(NSURL *u, BOOL nt) { if (nt) [ws newTab: u select: NO]; else [ws loadInCurrent: u]; }; objc_setAssociatedObject(t, "page", sp, OBJC_ASSOCIATION_RETAIN); }
	NSUInteger at = _current ? [_tabs indexOfObject: _current] + 1 : _tabs.count; if (at > _tabs.count) at = _tabs.count; [_tabs insertObject: t atIndex: at];
	if (url) PLoad(t.webView, url);
	if (select || !_current) [self selectTab: t]; else [self refreshChrome];
	return t;
}
- (void)attachWebView: (PTab *)t {
	WKWebView *wv = [[WKWebView alloc] initWithFrame: _page.bounds configuration: _cfg]; wv.navigationDelegate = self; wv.UIDelegate = self; wv.allowsBackForwardNavigationGestures = YES; wv.allowsMagnification = YES; wv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	t.webView = wv; objc_setAssociatedObject(wv, "tab", t, OBJC_ASSOCIATION_ASSIGN);
	for (NSString *k in @[@"title", @"URL", @"loading", @"estimatedProgress", @"canGoBack", @"canGoForward"]) [wv addObserver: self forKeyPath: k options: 0 context: (__bridge void *)t];
}
- (void)observeValueForKeyPath: (NSString *)kp ofObject: (id)o change: (NSDictionary *)c context: (void *)ctx {
	PTab *t = (__bridge PTab *)ctx; WKWebView *wv = o; if (wv != t.webView) return;
	if ([kp isEqual: @"title"]) { t.title = wv.title; [PHistory.shared updateTitle: wv.title forURL: wv.URL]; }
	if ([kp isEqual: @"URL"]) t.URL = wv.URL;
	if ([kp isEqual: @"loading"]) t.loading = wv.loading;
	[self refreshChrome];
}
- (void)selectTab: (PTab *)t {
	if (!t) return; if (_overview && _current != t) [self toggleOverview: nil];
	_current = t; for (NSView *v in [_page.subviews copy]) [v removeFromSuperview];
	NSView *v = t.webView ?: objc_getAssociatedObject(t, "page"); v.frame = _page.bounds; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [_page addSubview: v];
	_main.startBackground = t.isStart; [self refreshChrome]; if (!t.isStart) [_win makeFirstResponder: t.webView];
}
- (void)closeTab: (PTab *)t {
	NSUInteger i = [_tabs indexOfObject: t]; if (i == NSNotFound) return;
	if (t.webView) { for (NSString *k in @[@"title", @"URL", @"loading", @"estimatedProgress", @"canGoBack", @"canGoForward"]) [t.webView removeObserver: self forKeyPath: k context: (__bridge void *)t]; [t.webView stopLoading]; t.webView.navigationDelegate = nil; t.webView.UIDelegate = nil; }
	[_tabs removeObject: t];
	if (!_tabs.count) { [_win close]; return; }
	if (_current == t) [self selectTab: _tabs[MIN(i, _tabs.count - 1)]]; else [self refreshChrome];
}
- (void)loadInCurrent: (NSURL *)url {
	if (!url || !_current) return;
	if (_current.isStart) { PStartPage *sp = objc_getAssociatedObject(_current, "page"); [self attachWebView: _current]; objc_setAssociatedObject(_current, "page", nil, OBJC_ASSOCIATION_RETAIN); (void)sp; PLoad(_current.webView, url); [self selectTab: _current]; }
	else PLoad(_current.webView, url);
}
- (void)goStartPage {
	PTab *t = _current; if (!t || t.isStart) return;
	for (NSString *k in @[@"title", @"URL", @"loading", @"estimatedProgress", @"canGoBack", @"canGoForward"]) [t.webView removeObserver: self forKeyPath: k context: (__bridge void *)t];
	t.webView = nil; t.URL = nil; t.title = kStartTitle; PStartPage *sp = [[PStartPage alloc] initWithFrame: _page.bounds priv: _priv]; __weak PBrowser *ws = self; sp.openURL = ^(NSURL *u, BOOL nt) { if (nt) [ws newTab: u select: NO]; else [ws loadInCurrent: u]; }; objc_setAssociatedObject(t, "page", sp, OBJC_ASSOCIATION_RETAIN); [self selectTab: t];
}

#pragma mark Chrome (title, capsule, tab bar, sidebar)
- (BOOL)tabBarShown { return _tabs.count > 1 || [PPrefs() boolForKey: @"AlwaysShowTabBar"]; }
- (void)relayout {
	CGFloat top = _main.safeAreaInsets.top; if (top < 1) top = 52; BOOL tb = [self tabBarShown]; _tabBar.hidden = !tb;
	_tabBar.frame = NSMakeRect(8, top + 0, NSWidth(_main.bounds) - 16, 32); CGFloat y = top + (tb ? 38 : 0);
	NSRect f = NSMakeRect(0, y, NSWidth(_main.bounds), NSHeight(_main.bounds) - y); _page.frame = f; _overview.frame = NSMakeRect(0, top, NSWidth(_main.bounds), NSHeight(_main.bounds) - top);
}
- (NSString *)displayFor: (PTab *)t {
	if (!t.URL) return @""; if ([PPrefs() boolForKey: PKeyShowFullURL]) return t.URL.absoluteString;
	NSString *h = t.URL.host ?: t.URL.absoluteString; if ([h hasPrefix: @"www."]) h = [h substringFromIndex: 4]; return h;
}
- (void)refreshChrome {
	PTab *t = _current; _win.title = t.title.length ? t.title : (t.isStart ? kStartTitle : (t.URL.host ?: @""));
	if (_addr.currentEditor == nil) { _addr.stringValue = t.isStart ? @"" : [self displayFor: t]; _addr.alignment = NSTextAlignmentCenter; }
	NSImage *lock = (t.URL && [t.URL.scheme isEqual: @"https"]) ? PSym(@"lock.fill", @"Secure") : nil; NSSearchFieldCell *c = _addr.cell; c.searchButtonCell.image = lock ?: PSym(@"magnifyingglass", @"Search");
	_prog.hidden = !(t.loading && t.webView); if (t.webView) _prog.doubleValue = t.webView.estimatedProgress;
	((NSToolbarItem *)_navItem.subitems[0]).enabled = t.webView.canGoBack; ((NSToolbarItem *)_navItem.subitems[1]).enabled = t.webView.canGoForward;
	[_tabBar setNeedsDisplay: YES]; [_main setNeedsLayout: YES]; [self relayout]; [self rebuildRows]; [_outline reloadData]; [_outline expandItem: nil expandChildren: YES]; [_outline sizeLastColumnToFit];
}
- (void)addressEntered: (NSSearchField *)f {
	NSURL *u = PURLFromInput(f.stringValue); if (!u) return;
	[_win makeFirstResponder: nil]; [self loadInCurrent: u];
}
- (void)controlTextDidBeginEditing: (NSNotification *)n { _addr.alignment = NSTextAlignmentLeft; }
- (void)controlTextDidEndEditing: (NSNotification *)n { _addr.alignment = NSTextAlignmentCenter; [self refreshChrome]; }
- (void)focusAddress { [_win makeFirstResponder: _addr]; _addr.stringValue = _current.URL.absoluteString ?: @""; [_addr selectText: nil]; }

#pragma mark Actions
- (void)showSidebarMode: (NSInteger)m { _sbMode = m; if (_sideItem.collapsed) [_split toggleSidebar: nil]; [self refreshChrome]; }
- (void)goBack: (id)s { [_current.webView goBack]; }
- (void)goForward: (id)s { [_current.webView goForward]; }
- (void)newTabAction: (id)s { [self newTab: nil select: YES]; [self focusAddress]; }
- (void)toggleSidebarAction: (id)s { [_split toggleSidebar: s]; }
- (void)toggleOverview: (id)s {
	if (_overview) { [_overview removeFromSuperview]; _overview = nil; [self relayout]; return; }
	_overview = [[PTabOverview alloc] initWithFrame: _main.bounds]; _overview.browser = self; _overview.autoresizingMask = NSViewNotSizable; [_main addSubview: _overview]; [self relayout]; [_overview rebuildFor: self filter: nil];
}

#pragma mark WKNavigationDelegate / WKUIDelegate
- (void)webView: (WKWebView *)w didCommitNavigation: (WKNavigation *)n { if (!_priv) [PHistory.shared recordVisit: w.URL title: w.title]; }
- (void)webView: (WKWebView *)w decidePolicyForNavigationAction: (WKNavigationAction *)a decisionHandler: (void (^)(WKNavigationActionPolicy))h {
	if (a.shouldPerformDownload) { h(WKNavigationActionPolicyDownload); return; }
	BOOL cmdTabs = [PPrefs() objectForKey: @"CommandClickMakesTabs"] ? [PPrefs() boolForKey: @"CommandClickMakesTabs"] : YES;    /* Settings > Tabs: "Command-click opens a link in a new tab", on by default */
	if (a.navigationType == WKNavigationTypeLinkActivated && (a.modifierFlags & NSEventModifierFlagCommand) && cmdTabs) {
		BOOL front = (a.modifierFlags & NSEventModifierFlagShift) != 0; if ([PPrefs() boolForKey: @"OpenNewTabsInFront"]) front = !front;
		if (a.modifierFlags & NSEventModifierFlagOption) { PBrowser *nb = [[PBrowser alloc] initPrivate: _priv]; [nb newTab: a.request.URL select: YES]; [nb.window makeKeyAndOrderFront: nil]; }
		else [self newTab: a.request.URL select: front];
		h(WKNavigationActionPolicyCancel); return;
	}
	h(WKNavigationActionPolicyAllow);
}
- (void)webView: (WKWebView *)w decidePolicyForNavigationResponse: (WKNavigationResponse *)r decisionHandler: (void (^)(WKNavigationResponsePolicy))h { h(r.canShowMIMEType ? WKNavigationResponsePolicyAllow : WKNavigationResponsePolicyDownload); }
- (void)webView: (WKWebView *)w navigationAction: (WKNavigationAction *)a didBecomeDownload: (WKDownload *)d { d.delegate = PDownloads.shared; }
- (void)webView: (WKWebView *)w navigationResponse: (WKNavigationResponse *)r didBecomeDownload: (WKDownload *)d { d.delegate = PDownloads.shared; }
- (WKWebView *)webView: (WKWebView *)w createWebViewWithConfiguration: (WKWebViewConfiguration *)c forNavigationAction: (WKNavigationAction *)a windowFeatures: (WKWindowFeatures *)f {
	PTab *t = [self newTab: nil select: YES]; (void)t; PTab *nt = _current; nt.title = @""; PStartPage *sp = objc_getAssociatedObject(nt, "page"); (void)sp; objc_setAssociatedObject(nt, "page", nil, OBJC_ASSOCIATION_RETAIN);
	WKWebView *wv = [[WKWebView alloc] initWithFrame: _page.bounds configuration: c]; wv.navigationDelegate = self; wv.UIDelegate = self; wv.allowsBackForwardNavigationGestures = YES; wv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	nt.webView = wv; for (NSString *k in @[@"title", @"URL", @"loading", @"estimatedProgress", @"canGoBack", @"canGoForward"]) [wv addObserver: self forKeyPath: k options: 0 context: (__bridge void *)nt];
	[self selectTab: nt]; return wv;
}
- (void)webViewDidClose: (WKWebView *)w { PTab *t = objc_getAssociatedObject(w, "tab"); if (t) [self closeTab: t]; }
- (void)webView: (WKWebView *)w runJavaScriptAlertPanelWithMessage: (NSString *)m initiatedByFrame: (WKFrameInfo *)f completionHandler: (void (^)(void))h {
	NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: @"JavaScript from the page “%@”", f.request.URL.host ?: @""]; a.informativeText = m; [a runModal]; h();
}
- (void)webView: (WKWebView *)w runJavaScriptConfirmPanelWithMessage: (NSString *)m initiatedByFrame: (WKFrameInfo *)f completionHandler: (void (^)(BOOL))h {
	NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: @"JavaScript from the page “%@”", f.request.URL.host ?: @""]; a.informativeText = m; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; h([a runModal] == NSAlertFirstButtonReturn);
}
- (void)webView: (WKWebView *)w runOpenPanelWithParameters: (WKOpenPanelParameters *)p initiatedByFrame: (WKFrameInfo *)f completionHandler: (void (^)(NSArray<NSURL *> *))h {
	NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowsMultipleSelection = p.allowsMultipleSelection; o.canChooseDirectories = p.allowsDirectories; [o beginSheetModalForWindow: _win completionHandler: ^(NSModalResponse r) { h(r == NSModalResponseOK ? o.URLs : nil); }];
}
- (void)webView: (WKWebView *)w didFailProvisionalNavigation: (WKNavigation *)n withError: (NSError *)e {
	if (e.code == NSURLErrorCancelled) return;
	NSString *html = [NSString stringWithFormat: @"<html><head><meta name=color-scheme content='light dark'><style>body{font:13px -apple-system;text-align:center;margin-top:20vh;color:gray}h1{font-size:20px;color:CanvasText}</style></head><body><h1>Safari Can’t Open the Page</h1><p>%@</p></body></html>", [e.localizedDescription stringByReplacingOccurrencesOfString: @"<" withString: @"&lt;"]];
	[w loadHTMLString: [html stringByReplacingOccurrencesOfString: @"Safari" withString: @"Pafari"] baseURL: [e.userInfo[NSURLErrorFailingURLErrorKey] isKindOfClass: NSURL.class] ? e.userInfo[NSURLErrorFailingURLErrorKey] : nil];
}

#pragma mark Window
- (void)windowWillClose: (NSNotification *)n { for (PTab *t in [_tabs copy]) { if (t.webView) { for (NSString *k in @[@"title", @"URL", @"loading", @"estimatedProgress", @"canGoBack", @"canGoForward"]) [t.webView removeObserver: self forKeyPath: k context: (__bridge void *)t]; } } [_tabs removeAllObjects]; [[PBrowser all] removeObject: self]; }

#pragma mark Sidebar source list
- (void)rebuildRows {
	_rows = [NSMutableArray array];
	if (_sbMode == 1 || _sbMode == 2) {     /* Bookmarks / Reading List in the sidebar: the layout of these two lists was not measured (the click did not register in the capture); a back row and the items */
		PSideRow *back = [PSideRow new]; back.title = @"Tabs"; back.symbol = @"chevron.left"; back.kind = 10; back.kids = nil; [_rows addObject: back];
		PSideRow *h = [PSideRow new]; h.header = YES; h.title = _sbMode == 1 ? @"Bookmarks" : @"Reading List"; h.kids = [NSMutableArray array];
		NSArray *items = _sbMode == 1 ? [PBookmarks.shared.favorites arrayByAddingObjectsFromArray: [PBookmarks.shared folderTitled: @"BookmarksMenu"][@"Children"]] : PBookmarks.shared.readingList;
		for (NSDictionary *it in items) { if (![it[@"URLString"] length]) continue; PSideRow *r = [PSideRow new]; r.title = [PBookmarks titleOf: it]; r.symbol = @"book"; r.kind = 11; r.url = it[@"URLString"]; [h.kids addObject: r]; }
		[_rows addObject: h]; return;
	}
	PSideRow *g = [PSideRow new]; g.group = YES; g.title = _tabs.count == 1 ? @"1 Tab" : [NSString stringWithFormat: @"%lu Tabs", (unsigned long)_tabs.count]; g.symbol = @"macwindow"; g.kids = [NSMutableArray array];
	for (PTab *t in _tabs) { PSideRow *r = [PSideRow new]; r.tab = t; r.title = t.title.length ? t.title : (t.isStart ? kStartTitle : t.URL.host ?: @""); r.symbol = t.isStart ? @"star" : nil; [g.kids addObject: r]; }
	[_rows addObject: g];
	PSideRow *h = [PSideRow new]; h.header = YES; h.title = @"Saved"; h.kids = [NSMutableArray array];
	NSArray *def = @[@[@"Bookmarks", @"book", @1], @[@"Reading List", @"eyeglasses", @2], @[@"Shared with You", @"person.2.fill", @3]];
	for (NSArray *d in def) { PSideRow *r = [PSideRow new]; r.title = d[0]; r.symbol = d[1]; r.kind = [d[2] integerValue]; [h.kids addObject: r]; }
	[_rows addObject: h];
}
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { return item ? (NSInteger)[(PSideRow *)item kids].count : (NSInteger)_rows.count; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { return item ? [(PSideRow *)item kids][i] : _rows[i]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return [(PSideRow *)item kids] != nil; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (id)item { return [(PSideRow *)item header]; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)item { PSideRow *r = item; return !r.header && !r.group; }
- (CGFloat)outlineView: (NSOutlineView *)o heightOfRowByItem: (id)item { return [(PSideRow *)item header] ? 40 : 32; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	PSideRow *r = item; NSTableCellView *v = [NSTableCellView new]; NSTextField *f = [NSTextField labelWithString: r.title ?: @""]; f.lineBreakMode = NSLineBreakByTruncatingTail; f.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: f]; v.textField = f;
	if (r.header) { f.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; f.textColor = NSColor.secondaryLabelColor; [NSLayoutConstraint activateConstraints: @[[f.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor constant: 7]]]; return v; }
	NSImageView *iv = [NSImageView imageViewWithImage: r.symbol ? PSym(r.symbol, nil) : [NSImage imageWithSize: NSMakeSize(16, 16) flipped: NO drawingHandler: ^BOOL(NSRect q) { return YES; }]]; iv.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: iv]; v.imageView = iv;
	iv.contentTintColor = r.group ? NSColor.controlAccentColor : NSColor.secondaryLabelColor; if (r.group) f.textColor = NSColor.controlAccentColor;
	[NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: r.group ? 4 : 26], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [iv.widthAnchor constraintEqualToConstant: 20], [f.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 7], [f.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -4], [f.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]];
	return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n {
	PSideRow *r = [_outline itemAtRow: _outline.selectedRow]; if (!r) return;
	if (r.tab) [self selectTab: r.tab];
	else if (r.kind == 1 || r.kind == 2) { _sbMode = r.kind; [self refreshChrome]; }
	else if (r.kind == 10) { _sbMode = 0; [self refreshChrome]; }
	else if (r.kind == 11 && r.url) [self loadInCurrent: [NSURL URLWithString: r.url]];
}
@end
