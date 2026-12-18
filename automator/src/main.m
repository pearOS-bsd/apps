/* Automator (com.apple.Automator 2.10 / 534.1) on the Mac's AppKit.  Measured on the Mac VM (macOS 26.7.2): the "Choose a type for your document:" sheet
 * (Workflow, Application, Quick Action, Print Plugin, Folder Action, Calendar Alarm, Image Capture Plugin, Dictation Command, Open an Existing Document...,
 * Close, Choose) and the window, 1000 x 699 at (0,30): toolbar Library / Media / Record / Step / Stop / Run, the Actions | Variables tabs with the Name
 * search field, the Library tree beside the action list, the description pane, the workflow area ("Drag actions or files here to build your workflow.")
 * and the Log | Duration table.  The library is real: it is read from the .action bundles of /System/Library/Automator, /Library/Automator and
 * ~/Library/Automator (AMName, AMCategory, AMApplication, AMDescription: AMDSummary, AMDRequires, AMDInput, AMDResult, AMKeywords), so on a system with no
 * action bundles it is empty.  Double-clicking an action adds its card to the workflow.  Opening a .workflow shows the names of its actions (document.wflow).
 * Not written: running (Run, Step, Stop stay disabled), saving, the Variables list, parameters of an action, Media browser, the descriptions of the
 * document types other than Workflow (not measured), Most Used / Recently Added contents.  Written for pearOS (docs/development/apps/automator.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#import "../../common/QuickMenu.h"

@interface AMAction : NSObject @property (copy) NSString *name, *category, *app, *summary, *requires, *input, *result, *keywords; @property (strong) NSImage *icon; @end
@implementation AMAction @end
@interface AMCat : NSObject @property (copy) NSString *name; @property (strong) NSMutableArray *kids; @end
@implementation AMCat @end

static NSString *CategoryName(NSString *c) {
	if (![c isKindOfClass: NSString.class] || !c.length) return nil; NSString *s = [c hasPrefix: @"AMCategory"] ? [c substringFromIndex: 10] : c;
	NSDictionary *m = @{ @"FilesAndFolders": @"Files & Folders", @"PDFs": @"PDFs" }; if (m[s]) return m[s];
	NSMutableString *o = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar ch = [s characterAtIndex: i]; if (i && [NSCharacterSet.uppercaseLetterCharacterSet characterIsMember: ch]) [o appendString: @" "]; [o appendFormat: @"%C", ch]; } return o;
}
static NSString *Str(id v) { return [v isKindOfClass: NSString.class] ? v : nil; }
static NSArray<AMAction *> *LoadActions(void) {
	NSMutableArray *out = [NSMutableArray array]; NSFileManager *fm = NSFileManager.defaultManager;
	for (NSString *dir in @[ @"/System/Library/Automator", @"/Library/Automator", [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Automator"] ]) {
		for (NSString *f in [fm contentsOfDirectoryAtPath: dir error: nil] ?: @[]) {
			if (![f.pathExtension isEqual: @"action"]) continue; NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: [dir stringByAppendingFormat: @"/%@/Contents/Info.plist", f]]; if (!d) continue;
			AMAction *a = [AMAction new]; a.name = [d[@"AMName"] isKindOfClass: NSString.class] ? d[@"AMName"] : f.stringByDeletingPathExtension; id cat = d[@"AMCategory"]; if ([cat isKindOfClass: NSArray.class]) cat = [cat firstObject]; a.category = CategoryName(cat);
			id ap = d[@"AMApplication"]; if ([ap isKindOfClass: NSArray.class]) ap = [ap firstObject]; a.app = [ap isKindOfClass: NSString.class] ? ap : nil; NSDictionary *ds = d[@"AMDescription"]; if ([ds isKindOfClass: NSDictionary.class]) { a.summary = Str(ds[@"AMDSummary"]); a.requires = Str(ds[@"AMDRequires"]); a.input = Str(ds[@"AMDInput"]); a.result = Str(ds[@"AMDResult"]); }
			a.keywords = [d[@"AMKeywords"] isKindOfClass: NSArray.class] ? [d[@"AMKeywords"] componentsJoinedByString: @" "] : @""; [out addObject: a];
		}
	}
	[out sortUsingComparator: ^NSComparisonResult(AMAction *x, AMAction *y) { return [x.name localizedCaseInsensitiveCompare: y.name]; }]; return out;
}
static NSImage *ActionIcon(AMAction *a) {
	NSImage *i = nil; if (a.app.length) { NSString *p = [NSWorkspace.sharedWorkspace fullPathForApplication: a.app]; if (p) i = [NSWorkspace.sharedWorkspace iconForFile: p]; }
	if (!i) i = [NSImage pearSymbol: @"gearshape.fill" accessibilityDescription: nil]; return i;
}

@interface FlipView : NSView @end
@implementation FlipView - (BOOL)isFlipped { return YES; } @end

@interface AMApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSearchFieldDelegate, NSSplitViewDelegate>
@property (strong) NSWindow *win, *sheet; @property (strong) NSArray<AMAction *> *all, *shown; @property (strong) NSMutableArray<AMCat *> *cats; @property (strong) NSOutlineView *tree; @property (strong) NSTableView *list, *log; @property (strong) NSSegmentedControl *tabs;
@property (strong) NSSearchField *search; @property (strong) NSView *descr, *flow, *hint; @property (strong) NSMutableArray<NSString *> *cards; @property (strong) NSSplitView *main; @property (copy) NSString *selCat; @property (assign) NSInteger chosenType;
@property (strong) NSMutableArray<NSButton *> *typeButtons; @property (strong) NSTextField *typeTitle, *typeText; @property (strong) NSScrollView *libScroll;
@end

@implementation AMApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Automator", @[ @[ @"File", @"New|newDocument:|n", @"Open…|openDocument:|o", @"Open Recent", @"-", @"Close", @"Close All", @"Save…", @"Save As…", @"Duplicate", @"Rename…", @"Move To…", @"Convert To…", @"Export…", @"-", @"Share", @"-", @"Export Log…", @"-", @"Import Actions…", @"-", @"Page Setup…", @"Print…" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a", @"Duplicate Selection", @"-", @"Find", @"Spelling" ],
		@[ @"Format", @"Show Fonts|orderFrontFontPanel:|t", @"Show Colors|orderFrontColorPanel:|C", @"-", @"Style", @"Alignment", @"Ruler" ],
		@[ @"View", @"Show Tab Bar", @"Show All Tabs", @"-", @"Hide Toolbar", @"Customize Toolbar…", @"-", @"Hide Library", @"Arrange Actions by", @"-", @"Log", @"Variables", @"Enter Full Screen" ],
		@[ @"Workflow", @"Run|run:|r", @"Stop", @"Record", @"Step" ], @[ @"Action", @"Show Results", @"-", @"Disable", @"Ignore Input", @"Rename", @"-", @"Move Up", @"Move Down", @"-", @"Show in Library", @"Show in Finder" ] ], @"Automator Help", self);
	if (self.win) return; self.all = LoadActions(); self.cards = [NSMutableArray array]; [self buildWindow]; [self showChooser];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { if (!self.win) { self.all = LoadActions(); self.cards = [NSMutableArray array]; [self buildWindow]; } [self openWorkflow: f]; return YES; }
- (void)newDocument: (id)s { [self showChooser]; }
- (void)openDocument: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedFileTypes = @[ @"workflow" ]; if ([p runModal] == NSModalResponseOK) [self openWorkflow: p.URL.path]; }
- (void)openWorkflow: (NSString *)path {
	NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: [path stringByAppendingPathComponent: @"Contents/document.wflow"]]; [self.cards removeAllObjects];
	for (NSDictionary *a in d[@"actions"] ?: @[]) { NSString *nm = a[@"action"][@"ActionName"] ?: [a[@"action"][@"ActionBundlePath"] lastPathComponent].stringByDeletingPathExtension; if (nm) [self.cards addObject: nm]; }
	self.win.title = path.lastPathComponent.stringByDeletingPathExtension; [self.win makeKeyAndOrderFront: nil]; [self layoutCards];
}
- (NSTextField *)label: (NSString *)s font: (NSFont *)f frame: (NSRect)r in: (NSView *)v { NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = f; t.frame = r; [v addSubview: t]; return t; }
- (void)buildWindow {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1000, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Untitled"; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(700, 450); w.titleVisibility = NSWindowTitleVisible; self.win = w;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"AMToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; w.toolbar = tb;
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: w.contentView.bounds]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sp.delegate = self; self.main = sp; [w.contentView addSubview: sp];
	CGFloat H = sp.bounds.size.height; NSView *left = [[FlipView alloc] initWithFrame: NSMakeRect(0, 0, 382, H)]; left.autoresizingMask = NSViewHeightSizable;
	self.tabs = [NSSegmentedControl segmentedControlWithLabels: @[ @"Actions", @"Variables" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tab:)]; self.tabs.selectedSegment = 0; self.tabs.frame = NSMakeRect(6, 66, 138, 24); self.tabs.controlSize = NSControlSizeSmall; [left addSubview: self.tabs];
	self.search = [[NSSearchField alloc] initWithFrame: NSMakeRect(150, 66, 226, 24)]; self.search.placeholderString = @"Name"; self.search.delegate = self; [left addSubview: self.search];
	NSSplitView *lsp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 96, 382, H - 96 - 124 - 24)]; lsp.vertical = YES; lsp.dividerStyle = NSSplitViewDividerStyleThin; lsp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [left addSubview: lsp];
	self.tree = [NSOutlineView new]; NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"cat"]; [self.tree addTableColumn: tc]; self.tree.outlineTableColumn = tc; self.tree.headerView = nil; self.tree.dataSource = self; self.tree.delegate = self; self.tree.style = NSTableViewStyleSourceList; self.tree.rowSizeStyle = NSTableViewRowSizeStyleSmall;
	NSScrollView *ts = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 163, lsp.bounds.size.height)]; ts.documentView = self.tree; ts.hasVerticalScroller = YES; ts.autohidesScrollers = YES; self.libScroll = ts; [lsp addSubview: ts];
	self.list = [NSTableView new]; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"act"]; lc.width = 214; lc.resizingMask = NSTableColumnAutoresizingMask; [self.list addTableColumn: lc]; self.list.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; self.list.headerView = nil; self.list.dataSource = self; self.list.delegate = self; self.list.target = self; self.list.doubleAction = @selector(addCard:); self.list.rowSizeStyle = NSTableViewRowSizeStyleSmall;
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(164, 0, 218, lsp.bounds.size.height)]; ls.documentView = self.list; ls.hasVerticalScroller = YES; ls.autohidesScrollers = YES; [lsp addSubview: ls]; [lsp setPosition: 163 ofDividerAtIndex: 0];
	self.descr = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 124 - 24, 382, 124)]; self.descr.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [left addSubview: self.descr];
	NSView *bar = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 24, 382, 24)]; bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; NSPopUpButton *gear = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(6, 2, 42, 20) pullsDown: YES]; gear.bordered = NO; [gear addItemWithTitle: @""]; gear.itemArray[0].image = [NSImage pearSymbol: @"ellipsis.circle" accessibilityDescription: @"Actions"]; [bar addSubview: gear]; [left addSubview: bar];
	[sp addSubview: left];
	NSView *right = [[FlipView alloc] initWithFrame: NSMakeRect(383, 0, 617, H)]; right.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.flow = [[FlipView alloc] initWithFrame: NSMakeRect(0, 66, 617, H - 66 - 168)]; self.flow.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.flow.wantsLayer = YES; self.flow.layer.backgroundColor = [NSColor colorWithWhite: 0.88 alpha: 1].CGColor; [right addSubview: self.flow];
	self.log = [NSTableView new]; for (NSArray *c in @[ @[ @"log", @"Log", @(500) ], @[ @"dur", @"Duration", @(110) ] ]) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; [self.log addTableColumn: col]; } self.log.dataSource = self; self.log.usesAlternatingRowBackgroundColors = YES;
	NSScrollView *lgs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, H - 168, 617, 144)]; lgs.documentView = self.log; lgs.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; lgs.hasVerticalScroller = YES; lgs.autohidesScrollers = YES; [right addSubview: lgs];
	NSView *rbar = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 24, 617, 24)]; rbar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; NSSegmentedControl *vs = [NSSegmentedControl segmentedControlWithImages: @[ [NSImage pearSymbol: @"list.bullet" accessibilityDescription: @"Log"], [NSImage pearSymbol: @"rectangle.split.1x2" accessibilityDescription: @"Variables"] ] trackingMode: NSSegmentSwitchTrackingSelectAny target: nil action: nil]; vs.frame = NSMakeRect(6, 2, 70, 20); vs.controlSize = NSControlSizeSmall; [rbar addSubview: vs]; [right addSubview: rbar];
	[sp addSubview: right]; [sp setPosition: 382 ofDividerAtIndex: 0];
	NSMutableDictionary<NSString *, AMCat *> *byName = [NSMutableDictionary dictionary]; self.cats = [NSMutableArray array];
	for (AMAction *a in self.all) if (a.category) { AMCat *c = byName[a.category]; if (!c) { c = [AMCat new]; c.name = a.category; c.kids = [NSMutableArray array]; byName[a.category] = c; [self.cats addObject: c]; } [c.kids addObject: a]; }
	[self.cats sortUsingComparator: ^NSComparisonResult(AMCat *x, AMCat *y) { return [x.name compare: y.name]; }];
	[self.tree reloadData]; [self.tree expandItem: @"Library"]; [self.tree selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self refilter];
	NSRect sf = NSScreen.screens[0].frame; [w setFrame: NSMakeRect(0, NSMaxY(sf) - 30 - 699, 1000, 699) display: YES]; [self layoutCards];
}
- (CGFloat)splitView: (NSSplitView *)s constrainMinCoordinate: (CGFloat)p ofSubviewAt: (NSInteger)i { return s == self.main ? 300 : p; }
- (void)tab: (NSSegmentedControl *)s { self.libScroll.hidden = s.selectedSegment == 1; [self refilter]; }
- (void)controlTextDidChange: (NSNotification *)n { [self refilter]; }
- (void)refilter {
	NSMutableArray *src = [NSMutableArray array]; if (self.tabs.selectedSegment == 0) { NSInteger r = self.tree.selectedRow; id it = r >= 0 ? [self.tree itemAtRow: r] : @"Library"; if ([it isKindOfClass: AMCat.class]) [src addObjectsFromArray: ((AMCat *)it).kids]; else if ([it isEqual: @"Library"]) [src addObjectsFromArray: self.all]; }
	NSString *f = self.search.stringValue; if (f.length) { NSMutableArray *o = [NSMutableArray array]; for (AMAction *a in (self.tabs.selectedSegment == 0 && self.tree.selectedRow <= 0 ? self.all : src)) if ([a.name localizedCaseInsensitiveContainsString: f] || [a.keywords localizedCaseInsensitiveContainsString: f]) [o addObject: a]; src = o; }
	self.shown = src; [self.list reloadData]; if (src.count) [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self showDescription];
}
- (void)showDescription {
	[self.descr.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSInteger r = self.list.selectedRow; if (r < 0 || r >= (NSInteger)self.shown.count) return; AMAction *a = self.shown[r];
	NSImageView *iv = [NSImageView imageViewWithImage: ActionIcon(a)]; iv.frame = NSMakeRect(14, 14, 26, 26); [self.descr addSubview: iv];
	[self label: a.name font: [NSFont systemFontOfSize: 17] frame: NSMakeRect(54, 10, 310, 48) in: self.descr]; CGFloat y = 62; NSFont *f = [NSFont systemFontOfSize: 11];
	if (a.summary) { [self label: a.summary font: f frame: NSMakeRect(14, y, 355, 30) in: self.descr]; y += 28; }
	for (NSArray *p in @[ @[ @"Requires:", a.requires ?: @"" ], @[ @"Input:", a.input ?: @"" ], @[ @"Result:", a.result ?: @"" ] ]) if ([p[1] length]) { NSTextField *l = [NSTextField labelWithString: p[0]]; l.font = [NSFont boldSystemFontOfSize: 11]; l.frame = NSMakeRect(14, y, 60, 14); [self.descr addSubview: l]; [self label: p[1] font: f frame: NSMakeRect(76, y, 293, 30) in: self.descr]; y += 30; }
}
- (void)addCard: (id)s { NSInteger r = self.list.clickedRow; if (r < 0 || r >= (NSInteger)self.shown.count) return; [self.cards addObject: self.shown[r].name]; [self layoutCards]; }
- (void)layoutCards {
	[self.flow.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSRect b = self.flow.bounds;
	if (!self.cards.count) { NSTextField *h = [NSTextField labelWithString: @"Drag actions or files here to build your workflow."]; h.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; h.textColor = NSColor.whiteColor; h.wantsLayer = YES; h.layer.backgroundColor = [NSColor colorWithWhite: 0.6 alpha: 1].CGColor; h.layer.cornerRadius = 9; [h sizeToFit]; NSRect f = h.frame; f.size.width += 12; f.size.height += 6; f.origin = NSMakePoint((b.size.width - f.size.width) / 2, b.size.height * 0.4); h.frame = f; h.alignment = NSTextAlignmentCenter; h.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [self.flow addSubview: h]; return; }
	CGFloat y = 12; for (NSString *c in self.cards) { NSBox *card = [[NSBox alloc] initWithFrame: NSMakeRect(16, y, b.size.width - 32, 40)]; card.boxType = NSBoxCustom; card.cornerRadius = 6; card.fillColor = NSColor.windowBackgroundColor; card.borderColor = NSColor.separatorColor; card.autoresizingMask = NSViewWidthSizable; NSTextField *t = [NSTextField labelWithString: c]; t.font = [NSFont boldSystemFontOfSize: 13]; t.frame = NSMakeRect(10, 10, card.frame.size.width - 40, 18); [card.contentView addSubview: t]; [self.flow addSubview: card]; y += 48; }
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.list ? (NSInteger)self.shown.count : 0; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	AMAction *a = self.shown[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, 19)]; NSImageView *iv = [NSImageView imageViewWithImage: ActionIcon(a)]; iv.frame = NSMakeRect(2, 1, 16, 16); [v addSubview: iv];
	NSTextField *tf = [NSTextField labelWithString: a.name]; tf.font = [NSFont systemFontOfSize: 11]; tf.lineBreakMode = NSLineBreakByTruncatingMiddle; tf.frame = NSMakeRect(22, 1, 186, 15); [v addSubview: tf]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (n.object == self.list) [self showDescription]; }
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { if (!item) return 3; if ([item isEqual: @"Library"]) return self.cats.count; return 0; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { if (!item) return @[ @"Library", @"Most Used", @"Recently Added" ][i]; return self.cats[i]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return [item isEqual: @"Library"] && self.cats.count; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	NSString *n = [item isKindOfClass: AMCat.class] ? ((AMCat *)item).name : item; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 150, 19)];
	NSDictionary *sym = @{ @"Library": @"books.vertical", @"Most Used": @"folder.fill", @"Recently Added": @"folder.fill", @"Calendar": @"calendar", @"Contacts": @"person.crop.circle", @"Developer": @"hammer", @"Files & Folders": @"folder", @"Internet": @"globe", @"Mail": @"envelope", @"Movies": @"film", @"Music": @"music.note", @"PDFs": @"doc.richtext", @"Photos": @"photo", @"Presentations": @"rectangle.on.rectangle", @"Text": @"textformat", @"Utilities": @"wrench.and.screwdriver" };
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: sym[n] ?: @"folder" accessibilityDescription: n]]; iv.frame = NSMakeRect(0, 1, 16, 16); [v addSubview: iv];
	NSTextField *tf = [NSTextField labelWithString: n]; tf.font = [NSFont systemFontOfSize: 11]; tf.frame = NSMakeRect(22, 1, 130, 15); [v addSubview: tf]; return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { [self refilter]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[ @"Library", @"Media", NSToolbarFlexibleSpaceItemIdentifier, @"Record", @"Step", @"Stop", @"Run" ]; }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"Library", @"Media", NSToolbarFlexibleSpaceItemIdentifier, @"Record", @"Step", @"Stop", @"Run" ]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = i; NSDictionary *sym = @{ @"Library": @"sidebar.left", @"Media": @"photo.on.rectangle", @"Record": @"circle.fill", @"Step": @"forward.end.fill", @"Stop": @"stop.fill", @"Run": @"play.fill" };
	it.image = [NSImage pearSymbol: sym[i] accessibilityDescription: i]; it.target = self; it.action = [i isEqual: @"Library"] ? @selector(toggleLibrary:) : @selector(noop:); it.autovalidates = NO; it.enabled = [i isEqual: @"Library"] || [i isEqual: @"Media"] || [i isEqual: @"Record"]; return it;
}
- (void)toggleLibrary: (id)s { NSView *left = self.main.subviews[0]; [self.main setPosition: left.frame.size.width > 10 ? 0 : 382 ofDividerAtIndex: 0]; }
- (void)noop: (id)s { }
- (void)run: (id)s { }
- (void)showHelp: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/automator/welcome/mac"]]; }

/* the document type sheet */
- (void)showChooser {
	NSWindow *s = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 536, 481) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; self.sheet = s; NSView *c = [[FlipView alloc] initWithFrame: NSMakeRect(0, 0, 536, 481)]; s.contentView = c;
	NSTextField *h = [NSTextField labelWithString: @"Choose a type for your document:"]; h.font = [NSFont boldSystemFontOfSize: 13]; h.frame = NSMakeRect(20, 20, 400, 17); [c addSubview: h];
	NSBox *grid = [[NSBox alloc] initWithFrame: NSMakeRect(20, 44, 496, 205)]; grid.boxType = NSBoxCustom; grid.borderColor = NSColor.separatorColor; grid.borderWidth = 1; grid.fillColor = NSColor.textBackgroundColor; [c addSubview: grid];
	NSArray *types = @[ @[ @"Workflow", @"doc.text" ], @[ @"Application", @"macwindow" ], @[ @"Quick Action", @"gearshape.fill" ], @[ @"Print Plugin", @"printer.fill" ], @[ @"Folder Action", @"folder.fill" ], @[ @"Calendar Alarm", @"calendar.badge.clock" ], @[ @"Image Capture Plugin", @"camera.fill" ], @[ @"Dictation Command", @"mic.fill" ] ];
	self.typeButtons = [NSMutableArray array];
	for (int i = 0; i < 8; i++) {
		NSButton *b = [NSButton buttonWithTitle: types[i][0] target: self action: @selector(pickType:)]; b.bordered = NO; b.imagePosition = NSImageAbove; b.image = [NSImage pearSymbol: types[i][1] accessibilityDescription: types[i][0]]; b.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 40 weight: NSFontWeightRegular]; b.font = [NSFont systemFontOfSize: 12]; b.tag = i;
		b.frame = NSMakeRect(21 + 123 * (i % 4), 49 + 102 * (i / 4), 123, 100); b.wantsLayer = YES; b.layer.cornerRadius = 8; [c addSubview: b]; [self.typeButtons addObject: b];
	}
	self.chosenType = -1;
	NSBox *desc = [[NSBox alloc] initWithFrame: NSMakeRect(20, 262, 496, 144)]; desc.boxType = NSBoxCustom; desc.borderColor = NSColor.separatorColor; desc.borderWidth = 1; desc.fillColor = NSColor.textBackgroundColor; [c addSubview: desc];
	self.typeTitle = [self label: @"" font: [NSFont boldSystemFontOfSize: 17] frame: NSMakeRect(72, 276, 400, 24) in: c]; self.typeText = [self label: @"" font: [NSFont systemFontOfSize: 13] frame: NSMakeRect(36, 330, 470, 60) in: c];
	[self pickType: self.typeButtons[0]];
	NSButton *o = [NSButton buttonWithTitle: @"Open an Existing Document…" target: self action: @selector(openExisting:)]; o.frame = NSMakeRect(20, 435, 206, 28); [c addSubview: o];
	NSButton *cl = [NSButton buttonWithTitle: @"Close" target: self action: @selector(closeChooser:)]; cl.frame = NSMakeRect(342, 435, 80, 28); [c addSubview: cl]; NSButton *ch = [NSButton buttonWithTitle: @"Choose" target: self action: @selector(choose:)]; ch.frame = NSMakeRect(430, 435, 86, 28); ch.keyEquivalent = @"\r"; [c addSubview: ch];
	[self.win makeKeyAndOrderFront: nil]; [self.win beginSheet: s completionHandler: nil];
}
- (void)pickType: (NSButton *)b {
	self.chosenType = b.tag; NSArray *names = @[ @"Workflow", @"Application", @"Quick Action", @"Print Plugin", @"Folder Action", @"Calendar Alarm", @"Image Capture Plugin", @"Dictation Command" ];
	for (NSButton *x in self.typeButtons) x.layer.backgroundColor = x == b ? NSColor.selectedContentBackgroundColor.CGColor : NULL;
	self.typeTitle.stringValue = names[b.tag]; self.typeText.stringValue = b.tag == 0 ? @"Workflows can be run from within Automator." : @"";
}
- (void)choose: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; }
- (void)closeChooser: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; [self.win close]; }
- (void)openExisting: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; [self openDocument: nil]; }
@end

@interface AMNSApp : NSApplication @end
@implementation AMNSApp - (void)reportException: (NSException *)e { NSLog(@"exception %@: %@", e.name, e.reason); [super reportException: e]; } @end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { NSArray *a = LoadActions(); printf("actions: %lu\n", (unsigned long)a.count); NSMutableSet *c = [NSMutableSet set]; for (AMAction *x in a) if (x.category) [c addObject: x.category]; printf("categories: %lu\n", (unsigned long)c.count); return 0; }
		NSApplication *a = [AMNSApp sharedApplication]; AMApp *d = [AMApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
