/* Font Book (com.apple.FontBook) as a program on the Mac's AppKit: the font library window with the source list
 * (Fonts, Languages, Collections, Smart Collections), the grid of typefaces, the search field and the toolbar.
 * Written for pearOS (docs/development/DEFAULT-APPS.md).  Fonts come from NSFontManager. */
#import <Cocoa/Cocoa.h>

#pragma mark Model

@interface FBSource : NSObject
@property (copy) NSString *title, *symbol; @property BOOL header; @property (copy) NSArray<NSString *> *families; @property BOOL fixed; @property BOOL all;
@property (strong) NSMutableArray<FBSource *> *children;
+ (instancetype)header: (NSString *)t;
+ (instancetype)item: (NSString *)t symbol: (NSString *)s families: (NSArray *)f;
@end
@implementation FBSource
+ (instancetype)header: (NSString *)t { FBSource *s = [FBSource new]; s.title = t; s.header = YES; s.children = [NSMutableArray array]; return s; }
+ (instancetype)item: (NSString *)t symbol: (NSString *)sym families: (NSArray *)f { FBSource *s = [FBSource new]; s.title = t; s.symbol = sym; s.families = f; return s; }
@end

@interface FBFamily : NSObject
@property (copy) NSString *name; @property NSUInteger styles; @property BOOL fixed;
@end
@implementation FBFamily @end

static NSArray<FBFamily *> *AllFamilies(void) {
	static NSArray *a; if (a) return a;
	NSFontManager *fm = NSFontManager.sharedFontManager; NSMutableArray *r = [NSMutableArray array];
	for (NSString *n in [fm.availableFontFamilies sortedArrayUsingSelector: @selector(localizedCaseInsensitiveCompare:)]) {
		if ([n hasPrefix: @"."]) continue;
		FBFamily *f = [FBFamily new]; f.name = n; NSArray *m = [fm availableMembersOfFontFamily: n]; f.styles = m.count;
		NSFont *font = [NSFont fontWithName: m.firstObject ? m.firstObject[0] : n size: 12]; f.fixed = font.isFixedPitch; [r addObject: f];
	}
	return a = r;
}

#pragma mark Tile

@interface FBTile : NSCollectionViewItem
@end
@implementation FBTile {
	NSTextField *_sample, *_styles, *_name; NSView *_box;
}
- (void)loadView {
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 117, 143)];
	_box = [[NSView alloc] initWithFrame: NSMakeRect(0, 26, 117, 117)]; _box.wantsLayer = YES; _box.layer.cornerRadius = 14; _box.layer.borderWidth = 0.5; _box.layer.borderColor = [NSColor.separatorColor CGColor]; _box.layer.backgroundColor = NSColor.textBackgroundColor.CGColor; [v addSubview: _box];
	_sample = [NSTextField labelWithString: @"Aa"]; _sample.alignment = NSTextAlignmentCenter; _sample.frame = NSMakeRect(0, 40, 117, 56); [_box addSubview: _sample];
	_styles = [NSTextField labelWithString: @""]; _styles.alignment = NSTextAlignmentCenter; _styles.font = [NSFont systemFontOfSize: 10]; _styles.textColor = NSColor.secondaryLabelColor; _styles.frame = NSMakeRect(0, 8, 117, 14); [_box addSubview: _styles];
	_name = [NSTextField wrappingLabelWithString: @""]; _name.alignment = NSTextAlignmentCenter; _name.font = [NSFont systemFontOfSize: 11]; _name.frame = NSMakeRect(0, 0, 117, 26); _name.maximumNumberOfLines = 2; [v addSubview: _name];
	self.view = v;
}
- (void)setRepresentedObject: (FBFamily *)f {
	[super setRepresentedObject: f]; if (!f) return; [self view];
	NSFont *font = [NSFont fontWithName: f.name size: 44] ?: [NSFontManager.sharedFontManager fontWithFamily: f.name traits: 0 weight: 5 size: 44];
	_sample.font = font ?: [NSFont systemFontOfSize: 38]; _sample.textColor = font ? NSColor.labelColor : NSColor.tertiaryLabelColor;
	_styles.stringValue = f.styles == 1 ? @"1 style" : [NSString stringWithFormat: @"%lu styles", (unsigned long)f.styles]; _name.stringValue = f.name;
}
- (void)setSelected: (BOOL)s { [super setSelected: s]; _box.layer.borderColor = (s ? NSColor.controlAccentColor : NSColor.separatorColor).CGColor; _box.layer.borderWidth = s ? 2 : 0.5; }
@end

#pragma mark Controller

@interface FBController : NSObject <NSOutlineViewDataSource, NSOutlineViewDelegate, NSCollectionViewDataSource, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSToolbarDelegate, NSApplicationDelegate>
@property (strong) NSWindow *window; @property (strong) NSOutlineView *outline; @property (strong) NSCollectionView *grid; @property (strong) NSSplitView *split;
@property (strong) NSArray<FBSource *> *sources; @property (strong) NSArray<FBFamily *> *shown; @property (copy) NSString *query; @property (strong) FBSource *current;
@property (strong) NSScrollView *gridScroll; @property (strong) NSTableView *rows; @property (strong) NSTextField *title_, *subtitle; @property (strong) NSSlider *slider; @property (strong) NSSegmentedControl *mode;
@end

static NSString *const kTile = @"tile";

@implementation FBController
- (instancetype)init {
	self = [super init];
	FBSource *fonts = [FBSource header: @"Fonts"], *langs = [FBSource header: @"Languages"], *cols = [FBSource header: @"Collections"], *smart = [FBSource header: @"Smart Collections"];
	FBSource *all = [FBSource item: @"All Fonts" symbol: @"square.grid.2x2" families: nil]; all.all = YES;
	[fonts.children addObjectsFromArray: @[ all, [FBSource item: @"My Fonts" symbol: @"person.crop.circle" families: @[]] ]];
	[langs.children addObject: [FBSource item: @"English" symbol: @"textformat" families: nil]]; langs.children[0].all = YES;
	NSDictionary *c = @{ @"Fun": @[ @"Chalkboard", @"Chalkduster", @"Comic Sans MS", @"Marker Felt", @"Papyrus", @"Party LET", @"Bradley Hand", @"Noteworthy", @"Snell Roundhand", @"Zapfino" ],
		@"Modern": @[ @"Avenir", @"Avenir Next", @"Futura", @"Helvetica Neue", @"Menlo", @"Optima", @"Gill Sans", @"Arial" ],
		@"PDF": @[ @"Courier", @"Helvetica", @"Times", @"Symbol", @"Zapf Dingbats", @"Arial", @"Times New Roman", @"Courier New" ],
		@"Traditional": @[ @"Baskerville", @"Didot", @"Garamond", @"Georgia", @"Hoefler Text", @"Palatino", @"Times New Roman", @"Times" ],
		@"Web": @[ @"Arial", @"Courier New", @"Georgia", @"Times New Roman", @"Trebuchet MS", @"Verdana", @"Andale Mono", @"Impact", @"Comic Sans MS", @"Webdings" ] };
	for (NSString *k in @[ @"Fun", @"Modern", @"PDF", @"Traditional", @"Web" ]) [cols.children addObject: [FBSource item: k symbol: @"square.on.square" families: c[k]]];
	FBSource *fw = [FBSource item: @"Fixed Width" symbol: @"gearshape" families: nil]; fw.fixed = YES; [smart.children addObject: fw];
	self.sources = @[ fonts, langs, cols, smart ]; self.current = all; self.query = @""; return self;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSRect f = NSMakeRect(140, 96, 1000, 650);
	NSWindow *w = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.minSize = NSMakeSize(480, 300); w.releasedWhenClosed = NO; w.titleVisibility = NSWindowTitleHidden; w.titlebarAppearsTransparent = YES; [w setFrameAutosaveName: @"Font Book Window"]; self.window = w;
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 158, 650)]; side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow;
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 158, 600)]; ss.drawsBackground = NO; ss.hasVerticalScroller = YES; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSOutlineView *o = [[NSOutlineView alloc] initWithFrame: ss.bounds]; o.style = NSTableViewStyleSourceList; o.headerView = nil; o.backgroundColor = NSColor.clearColor; o.rowSizeStyle = NSTableViewRowSizeStyleDefault;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [o addTableColumn: col]; o.outlineTableColumn = col; o.dataSource = self; o.delegate = self; ss.documentView = o; self.outline = o;
	[side addSubview: ss]; ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; ss.frame = NSMakeRect(0, 0, 158, 590);
	NSCollectionView *g = [[NSCollectionView alloc] initWithFrame: NSMakeRect(0, 0, 780, 650)]; NSCollectionViewFlowLayout *lay = [NSCollectionViewFlowLayout new]; lay.itemSize = NSMakeSize(117, 143); lay.minimumInteritemSpacing = 8; lay.minimumLineSpacing = 24; lay.sectionInset = NSEdgeInsetsMake(27, 27, 14, 27); g.collectionViewLayout = lay; g.dataSource = self; g.selectable = YES; g.backgroundColors = @[ NSColor.textBackgroundColor ]; [g registerClass: FBTile.class forItemWithIdentifier: kTile]; self.grid = g;
	NSScrollView *gs = [[NSScrollView alloc] initWithFrame: NSMakeRect(158, 0, 842, 650)]; gs.documentView = g; gs.hasVerticalScroller = YES; gs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.gridScroll = gs; gs.automaticallyAdjustsContentInsets = NO; gs.contentInsets = NSEdgeInsetsMake(52, 0, 0, 0); NSTableView *tv = [[NSTableView alloc] initWithFrame: NSMakeRect(0, 0, 842, 650)]; tv.headerView = nil; tv.dataSource = self; tv.delegate = self; tv.style = NSTableViewStyleInset; tv.usesAlternatingRowBackgroundColors = NO;
	NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"row"]; tc.resizingMask = NSTableColumnAutoresizingMask; tc.width = 820; [tv addTableColumn: tc]; tv.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle; self.rows = tv;
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, 1000, 650)]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; [sp addSubview: side]; [sp addSubview: gs]; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sp setPosition: 158 ofDividerAtIndex: 0]; self.split = sp; w.contentView = sp;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FBToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStyleUnified;
	for (FBSource *h in self.sources) [o expandItem: h];
	[o selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO];
	[self reload]; [w makeKeyAndOrderFront: nil];
}
- (void)reload {
	NSArray *all = AllFamilies(); NSMutableArray *r = [NSMutableArray array]; FBSource *s = self.current;
	for (FBFamily *f in all) {
		if (s.fixed && !f.fixed) continue; if (!s.all && !s.fixed && ![s.families containsObject: f.name]) continue;
		if (self.query.length && [f.name rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue;
		[r addObject: f];
	}
	self.shown = r; [self.grid reloadData]; [self.rows reloadData];
	self.title_.stringValue = s.title; self.subtitle.stringValue = [NSString stringWithFormat: @"%lu typefaces", (unsigned long)[self typefaceCount]];
}
- (NSUInteger)typefaceCount { NSUInteger n = 0; for (FBFamily *f in self.shown) n += f.styles; return n; }
#pragma mark outline
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (FBSource *)i { return i ? (i.header ? i.children.count : 0) : self.sources.count; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)k ofItem: (FBSource *)i { return i ? i.children[k] : self.sources[k]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (FBSource *)i { return i.header; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (FBSource *)i { return i.header; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (FBSource *)i { return !i.header; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (FBSource *)i {
	NSTableCellView *v = [o makeViewWithIdentifier: i.header ? @"h" : @"i" owner: self];
	if (!v) { v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)]; v.identifier = i.header ? @"h" : @"i"; NSTextField *t = [NSTextField labelWithString: @""]; t.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: t]; v.textField = t;
		if (!i.header) { NSImageView *im = [NSImageView new]; im.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: im]; v.imageView = im; [NSLayoutConstraint activateConstraints: @[ [im.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [im.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [im.widthAnchor constraintEqualToConstant: 18], [t.leadingAnchor constraintEqualToAnchor: im.trailingAnchor constant: 6], [t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; }
		else [NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; }
	v.textField.stringValue = i.title; if (i.header) { v.textField.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; v.textField.textColor = NSColor.secondaryLabelColor; }
	else v.imageView.image = [NSImage imageWithSystemSymbolName: i.symbol accessibilityDescription: nil];
	return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { FBSource *s = [self.outline itemAtRow: self.outline.selectedRow]; if (s && !s.header) { self.current = s; [self reload]; } }
#pragma mark grid
- (NSInteger)collectionView: (NSCollectionView *)c numberOfItemsInSection: (NSInteger)s { return self.shown.count; }
- (NSCollectionViewItem *)collectionView: (NSCollectionView *)c itemForRepresentedObjectAtIndexPath: (NSIndexPath *)p { NSCollectionViewItem *it = [c makeItemWithIdentifier: kTile forIndexPath: p]; it.representedObject = self.shown[p.item]; return it; }
#pragma mark rows (Sample and List)
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.shown.count; }
- (CGFloat)tableView: (NSTableView *)t heightOfRow: (NSInteger)r { return self.mode.selectedSegment == 1 ? 64 : 24; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	FBFamily *f = self.shown[r]; BOOL sample = self.mode.selectedSegment == 1; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 800, sample ? 64 : 24)];
	NSTextField *n = [NSTextField labelWithString: f.name]; n.font = [NSFont systemFontOfSize: 13]; n.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: n];
	NSTextField *k = [NSTextField labelWithString: f.styles == 1 ? @"1 style" : [NSString stringWithFormat: @"%lu styles", (unsigned long)f.styles]]; k.font = [NSFont systemFontOfSize: 11]; k.textColor = NSColor.secondaryLabelColor; k.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: k];
	if (sample) {
		NSFont *font = [NSFont fontWithName: f.name size: 28] ?: [NSFont systemFontOfSize: 28]; NSTextField *x = [NSTextField labelWithString: @"The quick brown fox jumps over the lazy dog"]; x.font = font; x.translatesAutoresizingMaskIntoConstraints = NO; x.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: x];
		[NSLayoutConstraint activateConstraints: @[ [n.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 12], [n.topAnchor constraintEqualToAnchor: v.topAnchor constant: 4], [k.leadingAnchor constraintEqualToAnchor: n.trailingAnchor constant: 8], [k.lastBaselineAnchor constraintEqualToAnchor: n.lastBaselineAnchor], [x.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 12], [x.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -12], [x.bottomAnchor constraintEqualToAnchor: v.bottomAnchor constant: -4] ]];
	} else [NSLayoutConstraint activateConstraints: @[ [n.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 12], [n.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [k.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -12], [k.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]];
	return v;
}
- (void)modeChanged: (NSSegmentedControl *)m { self.gridScroll.documentView = m.selectedSegment == 0 ? (NSView *)self.grid : (NSView *)self.rows; [self.rows reloadData]; [self.rows sizeLastColumnToFit]; [self.gridScroll.contentView scrollToPoint: NSMakePoint(0, -52)]; [self.gridScroll reflectScrolledClipView: self.gridScroll.contentView]; self.slider.enabled = m.selectedSegment == 0; }
#pragma mark search, toolbar
- (void)controlTextDidChange: (NSNotification *)n { self.query = [n.object stringValue]; [self reload]; }
- (void)toggleSidebar: (id)s { [self.split setPosition: [self.split isSubviewCollapsed: self.split.subviews[0]] ? 158 : 0 ofDividerAtIndex: 0]; }
- (void)sizeChanged: (NSSlider *)s { NSCollectionViewFlowLayout *l = (id)self.grid.collectionViewLayout; CGFloat k = s.doubleValue; l.itemSize = NSMakeSize(117 * k, 143 * k); [self.grid reloadData]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"sidebar", NSToolbarSidebarTrackingSeparatorItemIdentifier, @"title", NSToolbarFlexibleSpaceItemIdentifier, @"filter", @"mode", @"size", @"info", @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"sidebar"]) { it.image = [NSImage imageWithSystemSymbolName: @"sidebar.leading" accessibilityDescription: @"Sidebar"]; it.target = self; it.action = @selector(toggleSidebar:); it.label = @"Sidebar"; }
	else if ([i isEqual: @"title"]) {
		self.title_ = [NSTextField labelWithString: @"All Fonts"]; self.title_.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; self.subtitle = [NSTextField labelWithString: @""]; self.subtitle.font = [NSFont systemFontOfSize: 11]; self.subtitle.textColor = NSColor.secondaryLabelColor;
		NSStackView *st = [NSStackView stackViewWithViews: @[ self.title_, self.subtitle ]]; st.orientation = NSUserInterfaceLayoutOrientationVertical; st.alignment = NSLayoutAttributeLeading; st.spacing = 0; it.view = st; }
	else if ([i isEqual: @"mode"]) { NSSegmentedControl *m = [NSSegmentedControl segmentedControlWithImages: @[ [NSImage imageWithSystemSymbolName: @"square.grid.2x2" accessibilityDescription: @"Grid"], [NSImage imageWithSystemSymbolName: @"rectangle.grid.1x2" accessibilityDescription: @"Sample"], [NSImage imageWithSystemSymbolName: @"list.bullet" accessibilityDescription: @"List"] ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(modeChanged:)]; m.selectedSegment = 0; self.mode = m; it.view = m; it.label = @"View"; }
	else if ([i isEqual: @"size"]) { NSSlider *s = [NSSlider sliderWithValue: 1 minValue: 0.6 maxValue: 2 target: self action: @selector(sizeChanged:)]; s.controlSize = NSControlSizeSmall; [s.widthAnchor constraintEqualToConstant: 110].active = YES; self.slider = s; NSTextField *sm = [NSTextField labelWithString: @"A"], *lg = [NSTextField labelWithString: @"A"]; sm.font = [NSFont systemFontOfSize: 9]; lg.font = [NSFont systemFontOfSize: 13]; NSStackView *st = [NSStackView stackViewWithViews: @[ sm, s, lg ]]; st.spacing = 6; st.alignment = NSLayoutAttributeCenterY; it.view = st; it.label = @"Size"; }
	else if ([i isEqual: @"filter"]) { it.image = [NSImage imageWithSystemSymbolName: @"line.3.horizontal.decrease.circle" accessibilityDescription: @"Filter"]; it.label = @"Filter"; }
	else if ([i isEqual: @"info"]) { it.image = [NSImage imageWithSystemSymbolName: @"info.circle" accessibilityDescription: @"Info"]; it.label = @"Info"; }
	else if ([i isEqual: @"search"]) { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 200, 28)]; sf.placeholderString = @"Search"; sf.delegate = self; [sf.widthAnchor constraintEqualToConstant: 200].active = YES; it.view = sf; it.label = @"Search"; }
	return it;
}
@end

#pragma mark main

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; FBController *c = [FBController new]; app.delegate = c; [app setActivationPolicy: NSApplicationActivationPolicyRegular];
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Font Book");
		Add(a, @"About Font Book", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Font Book", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Font Book", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"New Collection", nil, @"n", 0); Add(f, @"New Smart Collection", nil, @"n", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(f, @"New Library", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Add Fonts to Current User…", nil, @"o", 0); Add(f, @"Add Fonts…", nil, @"", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Close", @selector(performClose:), @"w", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *v = Top(bar, @"View"); Add(v, @"Show Sidebar", @selector(toggleSidebar:), @"s", NSEventModifierFlagCommand | NSEventModifierFlagControl); Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Font Book Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
