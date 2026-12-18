/* Automator (com.apple.Automator 2.10 / 534.1) on the Mac's AppKit.  Measured on the Mac VM (macOS 26.7.2): the "Choose a type for your document:" sheet
 * (Workflow, Application, Quick Action, Print Plugin, Folder Action, Calendar Alarm, Image Capture Plugin, Dictation Command, Open an Existing Document...,
 * Close, Choose) and the window, 1000 x 699 at (0,30): toolbar Library / Media / Record / Step / Stop / Run, the Actions | Variables tabs with the Name
 * search field, the Library tree beside the action list, the description pane, the workflow area ("Drag actions or files here to build your workflow.")
 * and the Log | Duration table.  The library is real: it is read from the .action bundles of /System/Library/Automator, /Library/Automator and
 * ~/Library/Automator (AMName, AMCategory, AMApplication, AMDescription: AMDSummary, AMDRequires, AMDInput, AMDResult, AMKeywords), so on a system with no
 * action bundles it is empty.  Double-clicking an action adds it to the workflow.
 * The workflow itself is Apple's runtime: Automator.framework (public API: AMWorkflow, AMBundleAction, AMWorkflowController, AMWorkflowView).  An action is
 * loaded from its .action bundle (AMBundleAction initWithContentsOfURL:), its parameter view is the nib of the bundle (AMWorkflowView shows it), Run / Step /
 * Stop go to AMWorkflowController (the real actions run), the Log table is fed by its delegate (willRunAction / didRunAction / didError), and a .workflow is
 * opened and saved with AMWorkflow initWithContentsOfURL: / writeToURL: (the same bundle format as Apple's: Contents/document.wflow).
 * The description texts of the eight document types were read from the original on the Mac VM.
 * Not written: the Variables list, Media browser, the header views of the document types other than Workflow, Most Used / Recently Added contents.
 * Written for pearOS (docs/development/apps/automator.md). */
#import <Cocoa/Cocoa.h>
#import <Automator/Automator.h>
#import <objc/runtime.h>
#import "../../common/SafeSymbol.h"
#import "../../common/QuickMenu.h"

@interface LibAction : NSObject @property (copy) NSString *name, *category, *app, *summary, *requires, *input, *result, *keywords; @property (strong) NSImage *icon; @property (strong) NSURL *url; @property (copy) NSString *iconName; @end
@implementation LibAction @end
@interface LibCat : NSObject @property (copy) NSString *name; @property (strong) NSMutableArray *kids; @end
@implementation LibCat @end

static NSString *CategoryName(NSString *c) {
	if (![c isKindOfClass: NSString.class] || !c.length) return nil; NSString *s = [c hasPrefix: @"AMCategory"] ? [c substringFromIndex: 10] : c;
	NSDictionary *m = @{ @"FilesAndFolders": @"Files & Folders", @"PDFs": @"PDFs" }; if (m[s]) return m[s];
	NSMutableString *o = [NSMutableString string]; for (NSUInteger i = 0; i < s.length; i++) { unichar ch = [s characterAtIndex: i]; if (i && [NSCharacterSet.uppercaseLetterCharacterSet characterIsMember: ch]) [o appendString: @" "]; [o appendFormat: @"%C", ch]; } return o;
}
static NSString *Str(id v) { return [v isKindOfClass: NSString.class] ? v : nil; }
static NSArray<LibAction *> *LoadActions(void) {
	NSMutableArray *out = [NSMutableArray array]; NSFileManager *fm = NSFileManager.defaultManager;
	for (NSString *dir in @[ @"/System/Library/Automator", @"/Library/Automator", [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Automator"] ]) {
		for (NSString *f in [fm contentsOfDirectoryAtPath: dir error: nil] ?: @[]) {
			if (![f.pathExtension isEqual: @"action"]) continue; NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: [dir stringByAppendingFormat: @"/%@/Contents/Info.plist", f]]; if (!d) continue;
			LibAction *a = [LibAction new]; a.url = [NSURL fileURLWithPath: [dir stringByAppendingPathComponent: f]]; a.name = [d[@"AMName"] isKindOfClass: NSString.class] ? d[@"AMName"] : f.stringByDeletingPathExtension; id cat = d[@"AMCategory"]; if ([cat isKindOfClass: NSArray.class]) cat = [cat firstObject]; a.category = CategoryName(cat);
			id ap = d[@"AMApplication"]; if ([ap isKindOfClass: NSArray.class]) ap = [ap firstObject]; a.app = [ap isKindOfClass: NSString.class] ? ap : nil; NSDictionary *ds = d[@"AMDescription"]; if ([ds isKindOfClass: NSDictionary.class]) { a.summary = Str(ds[@"AMDSummary"]); a.requires = Str(ds[@"AMDRequires"]); a.input = Str(ds[@"AMDInput"]); a.result = Str(ds[@"AMDResult"]); }
			a.iconName = Str(d[@"AMIconName"]); a.keywords = [d[@"AMKeywords"] isKindOfClass: NSArray.class] ? [d[@"AMKeywords"] componentsJoinedByString: @" "] : @""; [out addObject: a];
		}
	}
	[out sortUsingComparator: ^NSComparisonResult(LibAction *x, LibAction *y) { return [x.name localizedCaseInsensitiveCompare: y.name]; }]; return out;
}
static NSImage *ActionIcon(LibAction *a) {
	NSImage *i = nil; NSString *an = a.iconName.length ? a.iconName : a.app; if (an.length) { NSString *p = [NSWorkspace.sharedWorkspace fullPathForApplication: an]; if (p) i = [NSWorkspace.sharedWorkspace iconForFile: p]; }
	if (!i) i = [NSImage pearSymbol: @"gearshape.fill" accessibilityDescription: nil]; return i;
}

@interface FlipView : NSView @end
@implementation FlipView - (BOOL)isFlipped { return YES; } @end

@interface AMApp : NSObject <AMWorkflowControllerDelegate, NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSearchFieldDelegate, NSSplitViewDelegate>
@property (strong) NSWindow *win, *sheet; @property (strong) NSArray<LibAction *> *all, *shown; @property (strong) NSMutableArray<LibCat *> *cats; @property (strong) NSOutlineView *tree; @property (strong) NSTableView *list, *log; @property (strong) NSSegmentedControl *tabs;
@property (strong) NSSearchField *search; @property (strong) NSView *descr, *flow, *hint; @property (strong) NSMutableArray<NSString *> *cards; @property (strong) NSSplitView *main; @property (copy) NSString *selCat; @property (assign) NSInteger chosenType;
@property (strong) NSMutableArray<NSButton *> *typeButtons; @property (strong) NSTextField *typeTitle, *typeText; @property (strong) NSScrollView *libScroll;
@property (strong) AMWorkflow *wf; @property (strong) AMWorkflowController *ctl; @property (strong) AMWorkflowView *wfView; @property (strong) NSURL *docURL;
@property (strong) NSMutableArray<NSDictionary *> *logRows; @property (strong) NSDate *runStart, *actionStart; @property (strong) NSTextField *status; @property (strong) NSImageView *statusIcon;
@property (strong) NSScrollView *wfScroll; @property (strong) NSToolbarItem *runItem, *stepItem, *stopItem; @property (assign) BOOL edited, savedOnce;
@end

@implementation AMApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Automator", @[ @[ @"File", @"New|newDocument:|n", @"Open…|openDocument:|o", @"Open Recent", @"-", @"Close|performClose:|w", @"Close All", @"Save…|saveDocument:|s", @"Save As…|saveDocumentAs:|S", @"Duplicate", @"Rename…", @"Move To…", @"Convert To…", @"Export…", @"-", @"Share", @"-", @"Export Log…", @"-", @"Import Actions…", @"-", @"Page Setup…", @"Print…" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a", @"Duplicate Selection", @"-", @"Find", @"Spelling" ],
		@[ @"Format", @"Show Fonts|orderFrontFontPanel:|t", @"Show Colors|orderFrontColorPanel:|C", @"-", @"Style", @"Alignment", @"Ruler" ],
		@[ @"View", @"Show Tab Bar", @"Show All Tabs", @"-", @"Hide Toolbar", @"Customize Toolbar…", @"-", @"Hide Library", @"Arrange Actions by", @"-", @"Log", @"Variables", @"Enter Full Screen" ],
		@[ @"Workflow", @"Run|run:|r", @"Stop|stop:|.", @"Record", @"Step|step:|" ], @[ @"Action", @"Show Results", @"-", @"Disable", @"Ignore Input", @"Rename", @"-", @"Move Up", @"Move Down", @"-", @"Show in Library", @"Show in Finder" ] ], @"Automator Help", self);
	if (self.win) return; [self setup]; [self showChooser];
}
- (void)setup { self.all = LoadActions(); self.cards = [NSMutableArray array]; self.logRows = [NSMutableArray array]; [self buildWindow]; [self newWorkflow]; }
/* a new empty workflow: AMWorkflow + AMWorkflowController, the AMWorkflowView is the workflow area */
- (void)newWorkflow {
	self.wf = [AMWorkflow new]; self.docURL = nil; self.edited = NO; [self.logRows removeAllObjects]; [self.log reloadData]; self.status.stringValue = @""; self.statusIcon.image = nil;
	[self attachView]; self.win.title = @"Untitled"; self.win.subtitle = @""; [self layoutCards]; [self updateToolbar];
}
- (void)updateToolbar {
	BOOL has = self.wf.actions.count > 0, run = self.ctl.running;
	self.runItem.enabled = has && !run; self.stepItem.enabled = has && !run; self.stopItem.enabled = run; self.win.documentEdited = self.edited; self.win.subtitle = self.edited ? @"Edited" : @"";
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { if (!self.win) [self setup]; [self openWorkflow: f]; return YES; }
- (void)newDocument: (id)s { [self showChooser]; }
- (void)openDocument: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedFileTypes = @[ @"workflow" ]; if ([p runModal] == NSModalResponseOK) [self openWorkflow: p.URL.path]; }
- (void)openWorkflow: (NSString *)path {
	NSError *e = nil; AMWorkflow *w = [[AMWorkflow alloc] initWithContentsOfURL: [NSURL fileURLWithPath: path] error: &e];
	if (!w) { [NSApp presentError: e ?: [NSError errorWithDomain: NSCocoaErrorDomain code: NSFileReadCorruptFileError userInfo: nil]]; return; }
	self.wf = w; self.docURL = [NSURL fileURLWithPath: path]; self.edited = NO; [self.logRows removeAllObjects]; [self.log reloadData]; self.status.stringValue = @""; self.statusIcon.image = nil;
	[self attachView]; [self relayoutSoon]; [self debugLayout: @"opened"]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self debugLayout: @"opened+1s"]; }); self.win.title = path.lastPathComponent.stringByDeletingPathExtension; [self.win makeKeyAndOrderFront: nil]; [self layoutCards]; [self updateToolbar];
}
/* Save: AMWorkflow writeToURL:error: writes the .workflow bundle; the panel is Apple's own (Save As, Tags, File Format popup, Where) */
- (void)saveDocument: (id)s { NSLog(@"saveDocument"); if (self.docURL) [self writeTo: self.docURL]; else [self saveDocumentAs: s]; }
- (void)saveDocumentAs: (id)s {
	NSSavePanel *p = [NSSavePanel savePanel]; p.allowedFileTypes = @[ @"workflow" ]; p.nameFieldStringValue = self.docURL ? self.docURL.lastPathComponent.stringByDeletingPathExtension : @"Untitled"; p.showsTagField = YES; p.canCreateDirectories = YES;
	p.directoryURL = self.docURL ? self.docURL.URLByDeletingLastPathComponent : [NSURL fileURLWithPath: [NSHomeDirectory() stringByAppendingPathComponent: @"Documents"]];
	NSView *acc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 360, 34)]; NSTextField *l = [NSTextField labelWithString: @"File Format:"]; l.frame = NSMakeRect(0, 8, 90, 17); l.alignment = NSTextAlignmentRight; [acc addSubview: l];
	NSPopUpButton *pb = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(98, 4, 230, 25) pullsDown: NO]; [pb addItemWithTitle: @"Workflow"]; [acc addSubview: pb]; p.accessoryView = acc;
	if ([p runModal] == NSModalResponseOK) { NSURL *u = p.URL; if (![u.pathExtension isEqual: @"workflow"]) u = [u URLByAppendingPathExtension: @"workflow"]; [self writeTo: u]; }
}
- (void)writeTo: (NSURL *)u {
	NSLog(@"save to %@", u.path); NSError *e = nil; if (![self.wf writeToURL: u error: &e]) { [NSApp presentError: e ?: [NSError errorWithDomain: NSCocoaErrorDomain code: NSFileWriteUnknownError userInfo: nil]]; return; }
	/* as the original's save: Info.plist names the bundle (CFBundleName) and Contents/QuickLook/Thumbnail.png is the picture of the workflow area (measured: 618 x 189 for one action) */
	NSString *ip = [u.path stringByAppendingPathComponent: @"Contents/Info.plist"]; NSMutableDictionary *info = [NSMutableDictionary dictionaryWithContentsOfFile: ip] ?: [NSMutableDictionary dictionary]; info[@"CFBundleName"] = u.lastPathComponent.stringByDeletingPathExtension; [info writeToFile: ip atomically: YES];
	NSRect r = self.wfView.bounds; if (r.size.width > 1 && r.size.height > 1) { NSBitmapImageRep *rep = [self.wfView bitmapImageRepForCachingDisplayInRect: r]; [self.wfView cacheDisplayInRect: r toBitmapImageRep: rep];
		NSString *qd = [u.path stringByAppendingPathComponent: @"Contents/QuickLook"]; [NSFileManager.defaultManager createDirectoryAtPath: qd withIntermediateDirectories: YES attributes: nil error: nil]; [[rep representationUsingType: NSBitmapImageFileTypePNG properties: @{}] writeToFile: [qd stringByAppendingPathComponent: @"Thumbnail.png"] atomically: YES]; }
	self.docURL = u; self.edited = NO; self.win.title = u.lastPathComponent.stringByDeletingPathExtension; [self updateToolbar];
}
/* Run / Step / Stop go to the framework's controller; its delegate gives the Log rows */
- (void)run: (id)s { [self.logRows removeAllObjects]; [self.log reloadData]; [self.ctl run: s]; }
- (void)step: (id)s { [self.ctl step: s]; }
- (void)stop: (id)s { [self.ctl stop: s]; }
- (void)addLog: (NSString *)t ok: (BOOL)ok dur: (NSTimeInterval)d { [self.logRows addObject: @{ @"t": t, @"ok": @(ok), @"d": d >= 0 ? [NSString stringWithFormat: @"%.3f seconds", d] : @"" }]; [self.log reloadData]; [self.log scrollRowToVisible: self.logRows.count - 1]; }
- (void)workflowControllerWillRun: (AMWorkflowController *)c { self.runStart = [NSDate date]; self.status.stringValue = @"Running"; self.statusIcon.image = nil; [self updateToolbar]; }
- (void)workflowController: (AMWorkflowController *)c willRunAction: (AMAction *)a { self.actionStart = [NSDate date]; }
- (void)workflowController: (AMWorkflowController *)c didRunAction: (AMAction *)a { [self addLog: [a.name stringByAppendingString: @" completed"] ok: YES dur: -[self.actionStart timeIntervalSinceNow]]; }
- (void)workflowController: (AMWorkflowController *)c didError: (NSError *)e { [self addLog: e.localizedDescription ?: @"Error" ok: NO dur: -1]; self.status.stringValue = @"Workflow failed"; self.statusIcon.image = [NSImage pearSymbol: @"xmark.circle.fill" accessibilityDescription: nil]; }
- (void)workflowControllerDidRun: (AMWorkflowController *)c { [self addLog: @"Workflow completed" ok: YES dur: -[self.runStart timeIntervalSinceNow]]; self.status.stringValue = @"Workflow completed"; self.statusIcon.image = [NSImage pearSymbol: @"checkmark.circle.fill" accessibilityDescription: nil]; [self updateToolbar]; }
- (void)workflowControllerDidStop: (AMWorkflowController *)c { [self addLog: @"Workflow stopped" ok: NO dur: -1]; self.status.stringValue = @"Workflow stopped"; [self updateToolbar]; }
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
	self.tree = [NSOutlineView new]; NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: @"cat"]; [self.tree addTableColumn: tc]; self.tree.outlineTableColumn = tc; self.tree.headerView = nil; self.tree.dataSource = self; self.tree.delegate = self; self.tree.style = NSTableViewStyleSourceList; self.tree.rowSizeStyle = NSTableViewRowSizeStyleCustom; self.tree.rowHeight = 19; self.tree.intercellSpacing = NSMakeSize(3, 0);
	NSScrollView *ts = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 163, lsp.bounds.size.height)]; ts.documentView = self.tree; ts.hasVerticalScroller = YES; ts.autohidesScrollers = YES; self.libScroll = ts; [lsp addSubview: ts];
	self.list = [NSTableView new]; NSTableColumn *lc = [[NSTableColumn alloc] initWithIdentifier: @"act"]; lc.width = 214; lc.resizingMask = NSTableColumnAutoresizingMask; [self.list addTableColumn: lc]; self.list.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; self.list.headerView = nil; self.list.dataSource = self; self.list.delegate = self; self.list.target = self; self.list.doubleAction = @selector(addCard:); self.list.rowSizeStyle = NSTableViewRowSizeStyleCustom; self.list.rowHeight = 19; self.list.intercellSpacing = NSMakeSize(3, 0);
	NSScrollView *ls = [[NSScrollView alloc] initWithFrame: NSMakeRect(164, 0, 218, lsp.bounds.size.height)]; ls.documentView = self.list; ls.hasVerticalScroller = YES; ls.autohidesScrollers = YES; [lsp addSubview: ls]; [lsp setPosition: 163 ofDividerAtIndex: 0];
	self.descr = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 124 - 24, 382, 124)]; self.descr.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; [left addSubview: self.descr];
	NSView *bar = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 24, 382, 24)]; bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; NSPopUpButton *gear = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(6, 2, 42, 20) pullsDown: YES]; gear.bordered = NO; [gear addItemWithTitle: @""]; gear.itemArray[0].image = [NSImage pearSymbol: @"ellipsis.circle" accessibilityDescription: @"Actions"]; [bar addSubview: gear]; [left addSubview: bar];
	[sp addSubview: left];
	NSView *right = [[FlipView alloc] initWithFrame: NSMakeRect(383, 0, 617, H)]; right.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.flow = [[FlipView alloc] initWithFrame: NSMakeRect(0, 66, 617, H - 66 - 168)]; self.flow.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.flow.wantsLayer = YES; self.flow.layer.backgroundColor = [NSColor colorWithWhite: 0.88 alpha: 1].CGColor; [right addSubview: self.flow];
	NSScrollView *ws = [[NSScrollView alloc] initWithFrame: self.flow.bounds]; ws.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; ws.hasVerticalScroller = YES; ws.autohidesScrollers = YES; ws.drawsBackground = NO;  ws.documentView = nil; [self.flow addSubview: ws]; self.wfScroll = ws; ws.contentView.postsFrameChangedNotifications = YES; [NSNotificationCenter.defaultCenter addObserver: self selector: @selector(flowResized:) name: NSViewFrameDidChangeNotification object: ws.contentView]; [self flowResized: nil];
	[self attachView];
	self.log = [NSTableView new]; for (NSArray *c in @[ @[ @"log", @"Log", @(500) ], @[ @"dur", @"Duration", @(110) ] ]) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; [self.log addTableColumn: col]; } self.log.dataSource = self; self.log.delegate = self; self.log.usesAlternatingRowBackgroundColors = YES; self.log.rowHeight = 19;
	NSScrollView *lgs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, H - 168, 617, 144)]; lgs.documentView = self.log; lgs.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; lgs.hasVerticalScroller = YES; lgs.autohidesScrollers = YES; [right addSubview: lgs];
	NSView *rbar = [[FlipView alloc] initWithFrame: NSMakeRect(0, H - 24, 617, 24)]; rbar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; NSSegmentedControl *vs = [NSSegmentedControl segmentedControlWithImages: @[ [NSImage pearSymbol: @"list.bullet" accessibilityDescription: @"Log"], [NSImage pearSymbol: @"rectangle.split.1x2" accessibilityDescription: @"Variables"] ] trackingMode: NSSegmentSwitchTrackingSelectAny target: nil action: nil]; vs.frame = NSMakeRect(6, 2, 70, 20); vs.controlSize = NSControlSizeSmall; [rbar addSubview: vs];
	self.statusIcon = [NSImageView new]; self.statusIcon.frame = NSMakeRect(80, 4, 16, 16); [rbar addSubview: self.statusIcon]; self.status = [NSTextField labelWithString: @""]; self.status.font = [NSFont systemFontOfSize: 11]; self.status.frame = NSMakeRect(100, 4, 300, 16); [rbar addSubview: self.status]; [right addSubview: rbar];
	[sp addSubview: right]; [sp setPosition: 382 ofDividerAtIndex: 0];
	NSMutableDictionary<NSString *, LibCat *> *byName = [NSMutableDictionary dictionary]; self.cats = [NSMutableArray array];
	for (LibAction *a in self.all) if (a.category) { LibCat *c = byName[a.category]; if (!c) { c = [LibCat new]; c.name = a.category; c.kids = [NSMutableArray array]; byName[a.category] = c; [self.cats addObject: c]; } [c.kids addObject: a]; }
	[self.cats sortUsingComparator: ^NSComparisonResult(LibCat *x, LibCat *y) { return [x.name compare: y.name]; }];
	[self.tree reloadData]; [self.tree expandItem: @"Library"]; [self.tree selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self refilter];
	NSRect sf = NSScreen.screens[0].frame; [w setFrame: NSMakeRect(0, NSMaxY(sf) - 30 - 699, 1000, 699) display: YES]; [self layoutCards];
}
- (CGFloat)splitView: (NSSplitView *)s constrainMinCoordinate: (CGFloat)p ofSubviewAt: (NSInteger)i { return s == self.main ? 300 : p; }
- (void)tab: (NSSegmentedControl *)s { self.libScroll.hidden = s.selectedSegment == 1; [self refilter]; }
- (void)controlTextDidChange: (NSNotification *)n { [self refilter]; }
- (void)refilter {
	NSMutableArray *src = [NSMutableArray array]; if (self.tabs.selectedSegment == 0) { NSInteger r = self.tree.selectedRow; id it = r >= 0 ? [self.tree itemAtRow: r] : @"Library"; if ([it isKindOfClass: LibCat.class]) [src addObjectsFromArray: ((LibCat *)it).kids]; else if ([it isEqual: @"Library"]) [src addObjectsFromArray: self.all]; }
	NSString *f = self.search.stringValue; if (f.length) { NSMutableArray *o = [NSMutableArray array]; for (LibAction *a in (self.tabs.selectedSegment == 0 && self.tree.selectedRow <= 0 ? self.all : src)) if ([a.name localizedCaseInsensitiveContainsString: f] || [a.keywords localizedCaseInsensitiveContainsString: f]) [o addObject: a]; src = o; }
	self.shown = src; [self.list reloadData]; if (src.count) [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self showDescription];
}
- (void)showDescription {
	[self.descr.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSInteger r = self.list.selectedRow; if (r < 0 || r >= (NSInteger)self.shown.count) return; LibAction *a = self.shown[r];
	NSImageView *iv = [NSImageView imageViewWithImage: ActionIcon(a)]; iv.frame = NSMakeRect(14, 14, 26, 26); [self.descr addSubview: iv];
	[self label: a.name font: [NSFont systemFontOfSize: 17] frame: NSMakeRect(54, 10, 310, 48) in: self.descr]; CGFloat y = 62; NSFont *f = [NSFont systemFontOfSize: 11];
	if (a.summary) { [self label: a.summary font: f frame: NSMakeRect(14, y, 355, 30) in: self.descr]; y += 28; }
	for (NSArray *p in @[ @[ @"Requires:", a.requires ?: @"" ], @[ @"Input:", a.input ?: @"" ], @[ @"Result:", a.result ?: @"" ] ]) if ([p[1] length]) { NSTextField *l = [NSTextField labelWithString: p[0]]; l.font = [NSFont boldSystemFontOfSize: 11]; l.frame = NSMakeRect(14, y, 60, 14); [self.descr addSubview: l]; [self label: p[1] font: f frame: NSMakeRect(76, y, 293, 30) in: self.descr]; y += 30; }
}
/* a fresh AMWorkflowController + AMWorkflowView pair for the current workflow (the framework lays the cards out when the workflow is attached) */
- (void)attachView {
	self.wfView = [[AMWorkflowView alloc] initWithFrame: NSMakeRect(0, 0, self.wfScroll.contentSize.width, MAX(100, self.wfScroll.contentSize.height))]; self.wfView.autoresizingMask = NSViewWidthSizable; self.wfScroll.documentView = self.wfView;
	self.ctl = [AMWorkflowController new]; self.ctl.workflowView = self.wfView; self.ctl.delegate = self; if (self.wf) self.ctl.workflow = self.wf;
}
- (void)debugLayout: (NSString *)why { if (!getenv("AM_DEBUG")) return; NSLog(@"layout %@: wf actions %lu view %@ scroll content %@", why, (unsigned long)self.wf.actions.count, NSStringFromRect(self.wfView.frame), NSStringFromSize(self.wfScroll.contentSize)); for (NSView *v in self.wfView.subviews) { NSLog(@"  sub %@ %@ autoresize %lu", v.class, NSStringFromRect(v.frame), (unsigned long)v.autoresizingMask); for (NSView *w in v.subviews) NSLog(@"    sub %@ %@", w.class, NSStringFromRect(w.frame)); } }
/* The cards: AMWorkflowView keeps no action view controllers here (actionViewControllers is nil, measured with AM_DEBUG on the Mac VM) and creates no layout constraints,
 * so every AMActionView stays at its nib size (209 wide) at the origin.  The cards are laid out here: full width of the area with a 7 point margin, the height the card
 * needs at that width (its own constraints), one under the other. */
- (void)relayoutCards {
	/* the card sizes itself from its own constraints (it has translatesAutoresizingMaskIntoConstraints NO), so a frame does not hold: pin it with constraints to the workflow view */
	static NSMutableArray *pins; if (!pins) pins = [NSMutableArray array]; [NSLayoutConstraint deactivateConstraints: pins]; [pins removeAllObjects];
	NSSize cs = self.wfScroll.contentSize; NSView *prev = nil; CGFloat y = 7;
	NSRect wf = self.wfView.frame; wf.size.width = cs.width; self.wfView.frame = wf;
	for (NSView *c in [self.wfView.subviews copy]) { if (![NSStringFromClass(c.class) hasSuffix: @"ActionView"]) continue;
		[pins addObjectsFromArray: @[ [c.leadingAnchor constraintEqualToAnchor: self.wfView.leadingAnchor constant: 7], [c.trailingAnchor constraintEqualToAnchor: self.wfView.trailingAnchor constant: -7],
			prev ? [c.topAnchor constraintEqualToAnchor: prev.bottomAnchor constant: 7] : [c.topAnchor constraintEqualToAnchor: self.wfView.topAnchor constant: 7] ]];
		prev = c; }
	[NSLayoutConstraint activateConstraints: pins]; [self.wfView layoutSubtreeIfNeeded];
	for (NSView *c in self.wfView.subviews) if ([NSStringFromClass(c.class) hasSuffix: @"ActionView"]) y = MAX(y, NSMaxY(c.frame) + 7);
	wf = self.wfView.frame; wf.size.height = MAX(cs.height, y); self.wfView.frame = wf;
}
- (void)relayoutSoon { [self relayoutCards]; for (NSNumber *d in @[ @0.3, @1.0, @2.0 ]) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(d.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self relayoutCards]; }); }
- (void)flowResized: (NSNotification *)n { [self relayoutCards]; }
- (void)addCard: (id)s {
	NSInteger r = self.list.clickedRow; if (r < 0 || r >= (NSInteger)self.shown.count) return; LibAction *la = self.shown[r];
	NSError *e = nil; AMBundleAction *ba = [[AMBundleAction alloc] initWithContentsOfURL: la.url error: &e];
	if (!ba) { NSLog(@"cannot load action %@: %@", la.url.path, e); return; }
	[self.wf addAction: ba]; self.edited = YES; [self relayoutSoon]; [self layoutCards]; [self updateToolbar]; [self debugLayout: @"added"]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self debugLayout: @"added+1s"]; });
}
/* the hint of the empty workflow area; the cards themselves are drawn by AMWorkflowView */
- (void)layoutCards {
	for (NSView *v in [self.flow.subviews copy]) if ([v isKindOfClass: NSTextField.class]) [v removeFromSuperview]; NSRect b = self.flow.bounds;
	if (self.wf.actions.count) return;
	NSTextField *h = [NSTextField labelWithString: @"Drag actions or files here to build your workflow."]; h.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; h.textColor = NSColor.whiteColor; h.wantsLayer = YES; h.layer.backgroundColor = [NSColor colorWithWhite: 0.6 alpha: 1].CGColor; h.layer.cornerRadius = 9; [h sizeToFit]; NSRect f = h.frame; f.size.width += 12; f.size.height += 6; f.origin = NSMakePoint((b.size.width - f.size.width) / 2, (b.size.height - f.size.height) / 2); h.frame = f; h.alignment = NSTextAlignmentCenter; h.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [self.flow addSubview: h];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.list ? (NSInteger)self.shown.count : t == self.log ? (NSInteger)self.logRows.count : 0; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if (t == self.log) {
		NSDictionary *row = self.logRows[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 400, 19)]; BOOL first = [c.identifier isEqual: @"log"];
		if (first) { NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: [row[@"ok"] boolValue] ? @"checkmark.circle.fill" : @"xmark.circle.fill" accessibilityDescription: nil]]; iv.contentTintColor = [row[@"ok"] boolValue] ? NSColor.systemGreenColor : NSColor.systemRedColor; iv.frame = NSMakeRect(4, 1, 16, 16); [v addSubview: iv]; }
		NSTextField *tf = [NSTextField labelWithString: row[first ? @"t" : @"d"]]; tf.font = [NSFont systemFontOfSize: 11]; tf.frame = NSMakeRect(first ? 24 : 4, 2, 360, 15); [v addSubview: tf]; return v;
	}
	LibAction *a = self.shown[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 200, 19)]; NSImageView *iv = [NSImageView imageViewWithImage: ActionIcon(a)]; iv.frame = NSMakeRect(2, 1, 16, 16); [v addSubview: iv];
	NSTextField *tf = [NSTextField labelWithString: a.name]; tf.font = [NSFont systemFontOfSize: 11]; tf.lineBreakMode = NSLineBreakByTruncatingMiddle; tf.frame = NSMakeRect(22, 1, 186, 15); [v addSubview: tf]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (n.object == self.list) [self showDescription]; }
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { if (!item) return 3; if ([item isEqual: @"Library"]) return self.cats.count; return 0; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { if (!item) return @[ @"Library", @"Most Used", @"Recently Added" ][i]; return self.cats[i]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return [item isEqual: @"Library"] && self.cats.count; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	NSString *n = [item isKindOfClass: LibCat.class] ? ((LibCat *)item).name : item; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 150, 19)];
	NSDictionary *sym = @{ @"Library": @"books.vertical", @"Most Used": @"folder.fill", @"Recently Added": @"folder.fill", @"Calendar": @"calendar", @"Contacts": @"person.crop.circle", @"Developer": @"hammer", @"Files & Folders": @"folder", @"Internet": @"globe", @"Mail": @"envelope", @"Movies": @"film", @"Music": @"music.note", @"PDFs": @"doc.richtext", @"Photos": @"photo", @"Presentations": @"rectangle.on.rectangle", @"Text": @"textformat", @"Utilities": @"wrench.and.screwdriver" };
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: sym[n] ?: @"folder" accessibilityDescription: n]]; iv.frame = NSMakeRect(0, 1, 16, 16); [v addSubview: iv];
	NSTextField *tf = [NSTextField labelWithString: n]; tf.font = [NSFont systemFontOfSize: 11]; tf.frame = NSMakeRect(22, 1, 130, 15); [v addSubview: tf]; return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { [self refilter]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[ @"Library", @"Media", NSToolbarFlexibleSpaceItemIdentifier, @"Record", @"Step", @"Stop", @"Run" ]; }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"Library", @"Media", NSToolbarFlexibleSpaceItemIdentifier, @"Record", @"Step", @"Stop", @"Run" ]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = i; NSDictionary *sym = @{ @"Library": @"sidebar.left", @"Media": @"photo.on.rectangle", @"Record": @"circle.fill", @"Step": @"forward.end.fill", @"Stop": @"stop.fill", @"Run": @"play.fill" };
	it.image = [NSImage pearSymbol: sym[i] accessibilityDescription: i]; it.target = self; NSDictionary *act = @{ @"Library": @"toggleLibrary:", @"Run": @"run:", @"Step": @"step:", @"Stop": @"stop:" }; it.action = NSSelectorFromString(act[i] ?: @"noop:"); it.autovalidates = NO; it.enabled = [i isEqual: @"Library"] || [i isEqual: @"Media"] || [i isEqual: @"Record"];
	if ([i isEqual: @"Run"]) { it.toolTip = @"Begin execution of the workflow"; self.runItem = it; } if ([i isEqual: @"Step"]) self.stepItem = it; if ([i isEqual: @"Stop"]) self.stopItem = it; return it;
}
- (void)toggleLibrary: (id)s { NSView *left = self.main.subviews[0]; [self.main setPosition: left.frame.size.width > 10 ? 0 : 382 ofDividerAtIndex: 0]; }
- (void)noop: (id)s { }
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
	NSButton *cl = [NSButton buttonWithTitle: @"Close" target: self action: @selector(closeChooser:)]; cl.frame = NSMakeRect(362, 435, 76, 28); [c addSubview: cl]; NSButton *ch = [NSButton buttonWithTitle: @"Choose" target: self action: @selector(choose:)]; ch.frame = NSMakeRect(445, 435, 72, 28); ch.keyEquivalent = @"\r"; [c addSubview: ch];
	[self.win makeKeyAndOrderFront: nil]; [self.win beginSheet: s completionHandler: nil];
}
- (void)pickType: (NSButton *)b {
	self.chosenType = b.tag; NSArray *names = @[ @"Workflow", @"Application", @"Quick Action", @"Print Plugin", @"Folder Action", @"Calendar Alarm", @"Image Capture Plugin", @"Dictation Command" ];
	for (NSButton *x in self.typeButtons) x.layer.backgroundColor = x == b ? NSColor.selectedContentBackgroundColor.CGColor : NULL;
	NSArray *texts = @[ @"Workflows can be run from within Automator.", @"Applications are self-running workflows. Any files or folders dropped onto an Application will be used as input to the workflow.", @"Quick Actions are workflows that may be added to Finder, Touch Bar, and the Services menu. You can manage Quick Actions in System Settings.", @"Print plugins are workflows that are available in the print dialog. They accept PDF versions of the document being printed.", @"Folder Actions are workflows that are attached to a folder in the Finder.\n\nItems added to the folder cause the workflow to run and are used as input to the workflow.", @"Calendar Alarms are workflows that are run when triggered by an event in Calendar. They receive no input.", @"Image Capture plugins are workflows that are available in Image Capture. They receive image files as input.", @"Dictation Commands are workflows that are run when triggered by Dictation. They receive no input." ];
	self.typeTitle.stringValue = names[b.tag]; self.typeText.stringValue = texts[b.tag];
}
- (void)choose: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; [self newWorkflow]; }
- (void)closeChooser: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; [self.win close]; }
- (void)openExisting: (id)s { [self.win endSheet: self.sheet]; [self.sheet orderOut: nil]; [self openDocument: nil]; }
@end

@interface AMNSApp : NSApplication @end
@implementation AMNSApp - (void)reportException: (NSException *)e { NSLog(@"exception %@: %@", e.name, e.reason); [super reportException: e]; } @end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { NSArray *a = LoadActions(); printf("actions: %lu\n", (unsigned long)a.count); NSMutableSet *c = [NSMutableSet set]; for (LibAction *x in a) if (x.category) [c addObject: x.category]; printf("categories: %lu\n", (unsigned long)c.count); return 0; }
		/* --selftest-save PATH ACTION-NAME: build a workflow with that library action, save it, load it back, run it with the framework */
		if (argc > 3 && !strcmp(argv[1], "--selftest-save")) {
			LibAction *la = nil; for (LibAction *x in LoadActions()) if ([x.name isEqual: @(argv[3])]) { la = x; break; } if (!la) { printf("no such action\n"); return 2; }
			NSError *e = nil; AMBundleAction *ba = [[AMBundleAction alloc] initWithContentsOfURL: la.url error: &e]; AMWorkflow *w = [AMWorkflow new]; [w addAction: ba];
			NSURL *u = [NSURL fileURLWithPath: @(argv[2])]; printf("write: %d\n", [w writeToURL: u error: &e]); AMWorkflow *r = [[AMWorkflow alloc] initWithContentsOfURL: u error: &e];
			printf("reload: %lu actions, first: %s\n", (unsigned long)r.actions.count, r.actions.firstObject.name.UTF8String); id out = [AMWorkflow runWorkflowAtURL: u withInput: nil error: &e]; printf("run: %s error: %s\n", [[out description] UTF8String], [[e description] UTF8String]); return 0;
		}
		NSApplication *a = [AMNSApp sharedApplication]; AMApp *d = [AMApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
