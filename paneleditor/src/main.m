/* Panel Editor (com.apple.AssistiveControl.editor) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): at launch the original opens a collection "switchControlUserPanels1.ascconfig
 * (Switch Control Panel Collection)" in a 1100 x 700 window at (90,35) (accessibility frame; the first round wrote 699 at y 30): a floating sidebar (the list "custom panels" with one row, "New Panel",
 * selected), a graph-paper canvas in a scroll view, an inspector (290 wide) and a toolbar with labelled items Add Panel, Remove Panel, Preview
 * (dimmed), Add Button, Group, Ungroup (both dimmed), Inspector.  The inspector for a panel reads: "Panel", "Show For Applications:" (pop-up "Select Apps...",
 * "None."), "Show:" (pop-up "In Custom Panel List"), "Auto Scan Style:" (pop-up "Step"), "Gliding Lens Size:" (pop-up "5", dimmed), and the
 * ticked boxes "Show adjustments" and "Show Home button".  Menus: Panel Editor, File, Edit, Format, Window, Help (MenuSpecData.h).
 * Written: the panel list (Add Panel and Remove Panel work on the open collection), the canvas, the inspector, the sidebar and inspector toggles.
 * The document is the real package, read and written as the original does (measured on the Mac VM by saving from the original, 2026-12-18): the collection
 * lives in ~/Library/Application Support/com.apple.AssistiveControl/switchControlUserPanels1.ascconfig, a package with Contents/Info.plist (ASCConfiguration*
 * keys), Contents/Resources/PanelDefinitions.plist ("Panels": USER.<uuid> -> DisplayOrder, GlidingLensSize, Hide* flags, ID, Name, PanelObjects, ProductSupportType,
 * Rect, ScanStyle, ShowPanelLocationString, UsesPinnedResizing; "ToolbarOrdering") and Contents/Resources/AssetIndex.plist (empty dictionary).  Add Panel, Remove
 * Panel and Add Button edit it (a button: ButtonType 0, DisplayText "untitled", ID Button.<uuid>, PanelObjectType Button, Rect {{0, 0}, {100, 25}}), Cmd-S saves it.
 * Not written: the inspector of a selected button (the original shows Name, Font Size, Font Color, Position, Image, Button Color, Spoken Phrase, Sound, Action),
 * moving and resizing buttons, Preview, Group and Ungroup, Import.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface PEFlip : NSView @end
@implementation PEFlip - (BOOL)isFlipped { return YES; } @end

@interface PEPaper : PEFlip @property (strong) NSArray *objects; @end
@implementation PEPaper
- (void)drawRect: (NSRect)r {
	/* graph paper measured on the original (screenshot pixels): 2 point lines every 5 points (235,247,251), every 25 (233,236,250), every 50 (230,227,249), every 100 (237,224,246) on a white sheet */
	[[NSColor colorWithRed: 0.99 green: 0.99 blue: 0.99 alpha: 1] setFill]; NSRectFill(r);
	CGFloat x0 = floor(NSMinX(r) / 5) * 5, y0 = floor(NSMinY(r) / 5) * 5;
	for (int pass = 0; pass < 4; pass++) {
		static const CGFloat col[4][3] = { { 235, 247, 251 }, { 233, 236, 250 }, { 230, 227, 249 }, { 237, 224, 246 } }; static const int step[4] = { 5, 25, 50, 100 };
		[[NSColor colorWithRed: col[pass][0] / 255 green: col[pass][1] / 255 blue: col[pass][2] / 255 alpha: 1] setFill];
		for (CGFloat x = x0; x <= NSMaxX(r); x += 5) { int k = (int)llround(x); int lvl = k % 100 == 0 ? 3 : k % 50 == 0 ? 2 : k % 25 == 0 ? 1 : 0; if (lvl == pass) NSRectFill(NSMakeRect(x, NSMinY(r), 2, NSHeight(r))); }
		for (CGFloat y = y0; y <= NSMaxY(r); y += 5) { int k = (int)llround(y); int lvl = k % 100 == 0 ? 3 : k % 50 == 0 ? 2 : k % 25 == 0 ? 1 : 0; if (lvl == pass) NSRectFill(NSMakeRect(NSMinX(r), y, NSWidth(r), 2)); }
	}
	/* the buttons of the selected panel: dark rounded rectangles with the text in white, first at the place the original puts it (218, 270 on the canvas) */
	for (NSDictionary *o in self.objects) { if (![o[@"PanelObjectType"] isEqual: @"Button"]) continue; NSRect b = NSRectFromString(o[@"Rect"] ?: @"{{0, 0}, {100, 25}}"); b.origin.x += 218; b.origin.y += 270;
		[[NSColor colorWithWhite: 0.14 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: b xRadius: 4 yRadius: 4] fill];
		NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: [o[@"FontSize"] doubleValue] ?: 12], NSForegroundColorAttributeName: NSColor.whiteColor }; NSString *t = o[@"DisplayText"] ?: @""; NSSize ts = [t sizeWithAttributes: at]; [t drawAtPoint: NSMakePoint(NSMidX(b) - ts.width / 2, NSMidY(b) - ts.height / 2) withAttributes: at]; }
}
@end

@interface PEApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSMutableDictionary *defs; @property (strong) NSMutableDictionary *info; @property (strong) NSURL *docURL; @property (assign) BOOL edited; @property (strong) NSTableView *list; @property (strong) PEPaper *paper;
@end
@implementation PEApp { NSWindow *_win; NSSplitViewController *_split; NSSplitViewItem *_insp; }
static NSString *PEDefaultDoc(void) { return [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Application Support/com.apple.AssistiveControl/switchControlUserPanels1.ascconfig"]; }
static NSMutableDictionary *PENewPanel(NSInteger order) {
	NSString *uid = [@"USER." stringByAppendingString: NSUUID.UUID.UUIDString];
	return [@{ @"DisplayOrder": @(order), @"GlidingLensSize": @5, @"HasTransientPosition": @NO, @"HideHome": @NO, @"HideMinimize": @NO, @"HidePanelAdjustments": @NO, @"HideSwitchDock": @NO, @"HideSwitchDockContextualButtons": @NO, @"HideTitlebar": @NO, @"ID": uid, @"Name": @"New Panel", @"PanelObjects": [NSMutableArray array], @"ProductSupportType": @"All", @"Rect": @"{{323, 146}, {100, 25}}", @"ScanStyle": @0, @"ShowPanelLocationString": @"CustomPanelList", @"UsesPinnedResizing": @NO } mutableCopy];
}
static NSMutableDictionary *PERead(NSString *path, NSString *rel) { NSData *d = [NSData dataWithContentsOfFile: [path stringByAppendingPathComponent: rel]]; if (!d) return nil; id o = [NSPropertyListSerialization propertyListWithData: d options: NSPropertyListMutableContainersAndLeaves format: NULL error: NULL]; return [o isKindOfClass: NSMutableDictionary.class] ? o : nil; }
- (NSMutableDictionary *)panelDict { return self.defs[@"Panels"]; }
- (NSArray<NSMutableDictionary *> *)panels { return [[self.panelDict allValues] sortedArrayUsingComparator: ^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"DisplayOrder"] compare: b[@"DisplayOrder"]]; }]; }
- (NSMutableDictionary *)selectedPanel { NSInteger r = _list.selectedRow; NSArray *p = [self panels]; return r >= 0 && r < (NSInteger)p.count ? p[r] : nil; }
- (void)loadDocument {
	NSString *path = getenv("PE_DOC") ? @(getenv("PE_DOC")) : PEDefaultDoc(); self.docURL = [NSURL fileURLWithPath: path]; self.defs = PERead(path, @"Contents/Resources/PanelDefinitions.plist"); self.info = PERead(path, @"Contents/Info.plist");
	if (!self.defs[@"Panels"]) { NSMutableDictionary *pn = PENewPanel(1); self.defs = [@{ @"Panels": [@{ pn[@"ID"]: pn } mutableCopy], @"ToolbarOrdering": @{ @"ToolbarIdentifiersAfterBasePanel": @[], @"ToolbarIdentifiersPriorToBasePanel": @[ @"ACSH.systemPanel.dynamic.hoverText", @"ACSH.systemPanel.dynamic.bestSuggestions", @"ACSH.systemPanel.dynamic.bestFunctionKeys" ] } } mutableCopy]; self.edited = YES; }
	if (!self.info) self.info = [@{ @"ASCConfigurationDisplayName": @"Default Panels", @"ASCConfigurationIdentifier": NSUUID.UUID.UUIDString, @"ASCConfigurationProductSupportType": @"Switch", @"ASCConfigurationVersion": @"7.1", @"CFBundleDevelopmentRegion": @"en", @"CFBundleIdentifier": @"com.apple.AssistiveControl.panel.newDoc.defs", @"CFBundleName": @"Assistive Control Panels", @"CFBundleShortVersionString": @"2.0", @"CFBundleVersion": @"383", @"NSHumanReadableCopyright": @"Copyright © 2016-2025 Apple Inc. All Rights Reserved." } mutableCopy];
}
/* Cmd-S: the package as the original writes it */
- (void)saveDocument: (id)s {
	NSString *base = self.docURL.path, *res = [base stringByAppendingPathComponent: @"Contents/Resources"]; NSError *e = nil;
	if (![NSFileManager.defaultManager createDirectoryAtPath: res withIntermediateDirectories: YES attributes: nil error: &e]) { [NSApp presentError: e]; return; }
	for (NSArray *w in @[ @[ self.defs, @"Contents/Resources/PanelDefinitions.plist" ], @[ self.info, @"Contents/Info.plist" ], @[ @{}, @"Contents/Resources/AssetIndex.plist" ] ]) {
		NSData *d = [NSPropertyListSerialization dataWithPropertyList: w[0] format: NSPropertyListXMLFormat_v1_0 options: 0 error: &e]; if (!d || ![d writeToFile: [base stringByAppendingPathComponent: w[1]] options: NSDataWritingAtomic error: &e]) { [NSApp presentError: e]; return; } }
	self.edited = NO; [self refresh];
}
- (void)refresh { _win.subtitle = self.edited ? @"Edited" : @""; _win.documentEdited = self.edited; self.paper.objects = self.selectedPanel[@"PanelObjects"]; [self.paper setNeedsDisplay: YES]; }
- (void)tableViewSelectionDidChange: (NSNotification *)n { [self refresh]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return [self panels].count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [NSTableCellView new]; NSTextField *l = [NSTextField labelWithString: [self panels][r][@"Name"] ?: @""]; l.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; l.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: l]; v.textField = l;
	[NSLayoutConstraint activateConstraints: @[[l.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 4], [l.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; return v;
}
- (void)addPanel: (id)s { NSInteger next = 1; for (NSDictionary *q in [self panels]) next = MAX(next, [q[@"DisplayOrder"] integerValue] + 1); NSMutableDictionary *pn = PENewPanel(next); self.panelDict[pn[@"ID"]] = pn; self.edited = YES; [_list reloadData]; [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: [self panels].count - 1] byExtendingSelection: NO]; [self refresh]; }
- (void)removePanel: (id)s { NSInteger r = _list.selectedRow; NSMutableDictionary *p = [self selectedPanel]; if (!p) return; [self.panelDict removeObjectForKey: p[@"ID"]]; NSInteger k = 1; for (NSMutableDictionary *q in [self panels]) q[@"DisplayOrder"] = @(k++); self.edited = YES; [_list reloadData]; NSInteger n = [self panels].count; if (n) [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: MIN(r, n - 1)] byExtendingSelection: NO]; [self refresh]; }
- (void)addButton: (id)s { NSMutableDictionary *p = [self selectedPanel]; if (!p) return; [p[@"PanelObjects"] addObject: [@{ @"ButtonType": @0, @"DisplayImageResourceIsTemplate": @NO, @"DisplayImageWeight": @"FontWeightRegular", @"DisplayText": @"untitled", @"ID": [@"Button." stringByAppendingString: NSUUID.UUID.UUIDString], @"PanelObjectType": @"Button", @"Rect": @"{{0, 0}, {100, 25}}" } mutableCopy]]; self.edited = YES; [self refresh]; }
static NSTextField *Lbl(NSString *s, NSRect f, BOOL dim) { NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: 13]; t.textColor = dim ? NSColor.disabledControlTextColor : NSColor.labelColor; t.frame = f; return t; }
static NSPopUpButton *Pop(NSString *title, NSRect f, BOOL pulldown, BOOL on) { NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: f pullsDown: pulldown]; [p addItemWithTitle: title]; p.enabled = on; return p; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self loadDocument];
	_list = [NSTableView new]; _list.headerView = nil; _list.style = NSTableViewStyleSourceList; _list.dataSource = self; _list.delegate = self; _list.rowHeight = 32;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [_list addTableColumn: col]; [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
	[_list setAccessibilityLabel: @"custom panels"];
	NSScrollView *ls = [NSScrollView new]; ls.documentView = _list; ls.hasVerticalScroller = YES; ls.autohidesScrollers = YES; ls.drawsBackground = NO; ls.automaticallyAdjustsContentInsets = YES;
	NSViewController *sv = [NSViewController new]; sv.view = ls;
	PEPaper *paper = [[PEPaper alloc] initWithFrame: NSMakeRect(0, 0, 1400, 1000)]; self.paper = paper;
	NSScrollView *cs = [NSScrollView new]; cs.documentView = paper; cs.hasVerticalScroller = YES; cs.hasHorizontalScroller = YES; cs.autohidesScrollers = YES; cs.drawsBackground = NO; NSViewController *cv = [NSViewController new]; cv.view = cs;
	NSView *iv = [PEFlip new]; iv.frame = NSMakeRect(0, 0, 299, 600);
	/* frames from the original's accessibility tree and picture: title at +21 from the inspector's left edge, labels and controls at +41, controls 218 wide; centres (window top = 0): Panel 94, labels 135 215 271 327, pop-ups 163 243 299 355, "None." 191, check boxes 383 405 */
	[iv addSubview: Lbl(@"Panel", NSMakeRect(18, 83, 200, 22), NO)]; ((NSTextField *)iv.subviews.firstObject).font = [NSFont systemFontOfSize: 17];
	[iv addSubview: Lbl(@"Show For Applications:", NSMakeRect(38, 126, 250, 18), NO)];
	[iv addSubview: Pop(@"Select Apps…", NSMakeRect(40, 150, 218, 26), YES, YES)];
	[iv addSubview: Lbl(@"None.", NSMakeRect(40, 183, 200, 16), YES)];
	[iv addSubview: Lbl(@"Show:", NSMakeRect(38, 206, 200, 18), NO)];
	[iv addSubview: Pop(@"In Custom Panel List", NSMakeRect(40, 230, 218, 26), NO, YES)];
	[iv addSubview: Lbl(@"Auto Scan Style:", NSMakeRect(38, 262, 200, 18), NO)];
	[iv addSubview: Pop(@"Step", NSMakeRect(40, 286, 218, 26), NO, YES)];
	[iv addSubview: Lbl(@"Gliding Lens Size:", NSMakeRect(38, 318, 200, 18), YES)];
	[iv addSubview: Pop(@"5", NSMakeRect(40, 342, 218, 26), NO, NO)];
	for (int k = 0; k < 2; k++) { NSButton *c = [NSButton checkboxWithTitle: k ? @"Show Home button" : @"Show adjustments" target: nil action: NULL]; c.state = NSControlStateValueOn; c.frame = NSMakeRect(39, 374 + 22 * k, 240, 18); [iv addSubview: c]; }
	NSViewController *iw = [NSViewController new]; iw.view = iv;
	_split = [NSSplitViewController new];
	NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController: sv]; side.minimumThickness = 240; side.maximumThickness = 320; side.canCollapse = YES;
	_insp = [NSSplitViewItem inspectorWithViewController: iw]; _insp.minimumThickness = 260; _insp.preferredThicknessFraction = 0; _insp.maximumThickness = 340; _insp.canCollapse = YES;
	[_split addSplitViewItem: side]; [_split addSplitViewItem: [NSSplitViewItem contentListWithViewController: cv]]; [_split addSplitViewItem: _insp];
	_win = [NSWindow windowWithContentViewController: _split];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.title = @"switchControlUserPanels1.ascconfig (Switch Control Panel Collection)";
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PanelEditorToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; _win.toolbar = tb;
	[self refresh]; NSRect sf = NSScreen.mainScreen.frame; [_win setFrame: NSMakeRect(90, NSMaxY(sf) - 35 - 700, 1100, 700) display: YES];
	[_split.splitView setPosition: 278 ofDividerAtIndex: 0]; [_split.splitView setPosition: 1100 - 299 ofDividerAtIndex: 1];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSLog(@"PE frame after show %@", NSStringFromRect(_win.frame));
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ NSRect sf2 = NSScreen.mainScreen.frame; [self->_win setFrame: NSMakeRect(90, NSMaxY(sf2) - 35 - 700, 1100, 700) display: YES]; NSLog(@"PE frame after reset %@", NSStringFromRect(self->_win.frame)); });
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Panel Editor", @{@"Add Panel": @"addPanel:", @"Save": @"saveDocument:"}, self, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv2 = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv2; NSApp.servicesMenu = sv2; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Panel Editor: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, @"PEAddPanel", @"PERemovePanel", @"PEPreview", NSToolbarSpaceItemIdentifier, @"PEAddButton", @"PEGroup", @"PEUngroup", NSToolbarSpaceItemIdentifier, @"PEInspector"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	NSDictionary *d = @{@"PEAddPanel": @[@"Add Panel", @"plus", @"addPanel:"], @"PERemovePanel": @[@"Remove Panel", @"minus", @"removePanel:"], @"PEPreview": @[@"Preview", @"play.square", @""], @"PEInspector": @[@"Inspector", @"info.circle", @"toggleInspector:"], @"PEAddButton": @[@"Add Button", @"plus.square", @"addButton:"], @"PEGroup": @[@"Group", @"square.on.square.squareshape.controlhandles", @""], @"PEUngroup": @[@"Ungroup", @"squareshape.controlhandles.on.squareshape.controlhandles", @""]};
	NSArray *a = d[i]; if (!a) return nil;
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = a[0]; it.image = [NSImage pearSymbol: a[1] accessibilityDescription: a[0]]; it.bordered = YES;
	if ([a[2] length]) { it.target = self; it.action = NSSelectorFromString(a[2]); } else it.enabled = NO;
	return it;
}
- (void)toggleInspector: (id)s { _insp.animator.collapsed = !_insp.collapsed; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PEApp *d = [PEApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
