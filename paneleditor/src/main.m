/* Panel Editor (com.apple.AssistiveControl.editor) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): at launch the original opens a collection "switchControlUserPanels1.ascconfig
 * (Switch Control Panel Collection)" in a 1100 x 699 window at (90,30): a floating sidebar (the list "custom panels" with one row, "New Panel",
 * selected), a graph-paper canvas in a scroll view, an inspector (290 wide) and a toolbar with labelled items Add Panel, Remove Panel, Preview
 * (dimmed), Add Button, Group, Ungroup (both dimmed), Inspector.  The inspector for a panel reads: "Panel", "Show For Applications:" (pop-up "Select Apps...",
 * "None."), "Show:" (pop-up "In Custom Panel List"), "Auto Scan Style:" (pop-up "Step"), "Gliding Lens Size:" (pop-up "5", dimmed), and the
 * ticked boxes "Show adjustments" and "Show Home button".  Menus: Panel Editor, File, Edit, Format, Window, Help (MenuSpecData.h).
 * Written: the panel list (Add Panel and Remove Panel work on the open collection), the canvas, the inspector, the sidebar and inspector toggles.
 * Not written: opening and saving the .ascconfig package (its format is not measured), buttons on a panel, Preview, Group and Ungroup, Import;
 * those items are disabled.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface PEFlip : NSView @end
@implementation PEFlip - (BOOL)isFlipped { return YES; } @end

@interface PEPaper : PEFlip @end
@implementation PEPaper
- (void)drawRect: (NSRect)r {
	[[NSColor colorWithRed: 0.97 green: 0.98 blue: 1 alpha: 1] setFill]; NSRectFill(r);
	NSBezierPath *minor = [NSBezierPath bezierPath], *major = [NSBezierPath bezierPath]; minor.lineWidth = 0.5; major.lineWidth = 0.7;
	for (CGFloat x = floor(NSMinX(r) / 10) * 10; x <= NSMaxX(r); x += 10) { NSBezierPath *p = fmod(x, 100) == 0 ? major : minor; [p moveToPoint: NSMakePoint(x, NSMinY(r))]; [p lineToPoint: NSMakePoint(x, NSMaxY(r))]; }
	for (CGFloat y = floor(NSMinY(r) / 10) * 10; y <= NSMaxY(r); y += 10) { NSBezierPath *p = fmod(y, 100) == 0 ? major : minor; [p moveToPoint: NSMakePoint(NSMinX(r), y)]; [p lineToPoint: NSMakePoint(NSMaxX(r), y)]; }
	[[NSColor colorWithRed: 0.80 green: 0.88 blue: 0.96 alpha: 1] setStroke]; [minor stroke];
	[[NSColor colorWithRed: 0.95 green: 0.76 blue: 0.86 alpha: 1] setStroke]; [major stroke];
}
@end

@interface PEApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSMutableArray<NSString *> *panels; @property (strong) NSTableView *list;
@end
@implementation PEApp { NSWindow *_win; NSSplitViewController *_split; NSSplitViewItem *_insp; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _panels.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [NSTableCellView new]; NSTextField *l = [NSTextField labelWithString: _panels[r]]; l.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]; l.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: l]; v.textField = l;
	[NSLayoutConstraint activateConstraints: @[[l.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 4], [l.centerYAnchor constraintEqualToAnchor: v.centerYAnchor]]]; return v;
}
- (void)addPanel: (id)s { [_panels addObject: @"New Panel"]; [_list reloadData]; [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: _panels.count - 1] byExtendingSelection: NO]; }
- (void)removePanel: (id)s { NSInteger r = _list.selectedRow; if (r < 0) return; [_panels removeObjectAtIndex: r]; [_list reloadData]; if (_panels.count) [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: MIN(r, (NSInteger)_panels.count - 1)] byExtendingSelection: NO]; }
static NSTextField *Lbl(NSString *s, NSRect f, BOOL dim) { NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: 13]; t.textColor = dim ? NSColor.disabledControlTextColor : NSColor.labelColor; t.frame = f; return t; }
static NSPopUpButton *Pop(NSString *title, NSRect f, BOOL pulldown, BOOL on) { NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: f pullsDown: pulldown]; [p addItemWithTitle: title]; p.enabled = on; return p; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_panels = [NSMutableArray arrayWithObject: @"New Panel"];
	_list = [NSTableView new]; _list.headerView = nil; _list.style = NSTableViewStyleInset; _list.dataSource = self; _list.delegate = self; _list.rowHeight = 32;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; col.resizingMask = NSTableColumnAutoresizingMask; [_list addTableColumn: col]; [_list selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
	[_list setAccessibilityLabel: @"custom panels"];
	NSScrollView *ls = [NSScrollView new]; ls.documentView = _list; ls.hasVerticalScroller = YES; ls.drawsBackground = NO; ls.automaticallyAdjustsContentInsets = YES;
	NSViewController *sv = [NSViewController new]; sv.view = ls;
	PEPaper *paper = [[PEPaper alloc] initWithFrame: NSMakeRect(0, 0, 1400, 1000)];
	NSScrollView *cs = [NSScrollView new]; cs.documentView = paper; cs.hasVerticalScroller = YES; cs.hasHorizontalScroller = YES; cs.drawsBackground = NO; NSViewController *cv = [NSViewController new]; cv.view = cs;
	NSView *iv = [PEFlip new]; iv.frame = NSMakeRect(0, 0, 290, 600);
	[iv addSubview: Lbl(@"Panel", NSMakeRect(16, 10, 200, 22), NO)]; ((NSTextField *)iv.subviews.firstObject).font = [NSFont systemFontOfSize: 17];
	[iv addSubview: Lbl(@"Show For Applications:", NSMakeRect(16, 52, 250, 18), NO)];
	[iv addSubview: Pop(@"Select Apps…", NSMakeRect(16, 74, 258, 26), YES, YES)];
	[iv addSubview: Lbl(@"None.", NSMakeRect(18, 106, 200, 16), YES)];
	[iv addSubview: Lbl(@"Show:", NSMakeRect(16, 130, 200, 18), NO)];
	[iv addSubview: Pop(@"In Custom Panel List", NSMakeRect(16, 152, 258, 26), NO, YES)];
	[iv addSubview: Lbl(@"Auto Scan Style:", NSMakeRect(16, 186, 200, 18), NO)];
	[iv addSubview: Pop(@"Step", NSMakeRect(16, 208, 258, 26), NO, YES)];
	[iv addSubview: Lbl(@"Gliding Lens Size:", NSMakeRect(16, 242, 200, 18), YES)];
	[iv addSubview: Pop(@"5", NSMakeRect(16, 264, 258, 26), NO, NO)];
	for (int k = 0; k < 2; k++) { NSButton *c = [NSButton checkboxWithTitle: k ? @"Show Home button" : @"Show adjustments" target: nil action: NULL]; c.state = NSControlStateValueOn; c.frame = NSMakeRect(16, 302 + 22 * k, 240, 18); [iv addSubview: c]; }
	for (NSView *x in iv.subviews) { NSRect f = x.frame; f.origin.y += 66; x.frame = f; }
	NSViewController *iw = [NSViewController new]; iw.view = iv;
	_split = [NSSplitViewController new];
	NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController: sv]; side.minimumThickness = 240; side.maximumThickness = 320; side.canCollapse = YES;
	_insp = [NSSplitViewItem inspectorWithViewController: iw]; _insp.minimumThickness = 260; _insp.maximumThickness = 340; _insp.canCollapse = YES;
	[_split addSplitViewItem: side]; [_split addSplitViewItem: [NSSplitViewItem contentListWithViewController: cv]]; [_split addSplitViewItem: _insp];
	_win = [NSWindow windowWithContentViewController: _split];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.title = @"switchControlUserPanels1.ascconfig (Switch Control Panel Collection)";
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PanelEditorToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(1100, 699)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(90, NSMaxY(sf) - 30)];
	[_split.splitView setPosition: 278 ofDividerAtIndex: 0];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Panel Editor", @{@"Add Panel": @"addPanel:"}, self, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv2 = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv2; NSApp.servicesMenu = sv2; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Panel Editor: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarFlexibleSpaceItemIdentifier, @"PEAddPanel", @"PERemovePanel", @"PEPreview", NSToolbarSpaceItemIdentifier, @"PEAddButton", @"PEGroup", @"PEUngroup", NSToolbarSpaceItemIdentifier, NSToolbarToggleInspectorItemIdentifier]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	NSDictionary *d = @{@"PEAddPanel": @[@"Add Panel", @"plus", @"addPanel:"], @"PERemovePanel": @[@"Remove Panel", @"minus", @"removePanel:"], @"PEPreview": @[@"Preview", @"play.rectangle", @""], @"PEAddButton": @[@"Add Button", @"plus.square", @""], @"PEGroup": @[@"Group", @"rectangle.dashed", @""], @"PEUngroup": @[@"Ungroup", @"rectangle.dashed", @""]};
	NSArray *a = d[i]; if (!a) return nil;
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = a[0]; it.image = [NSImage pearSymbol: a[1] accessibilityDescription: a[0]]; it.bordered = YES;
	if ([a[2] length]) { it.target = self; it.action = NSSelectorFromString(a[2]); } else it.enabled = NO;
	return it;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PEApp *d = [PEApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
