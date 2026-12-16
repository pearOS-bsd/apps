/* Tips (com.apple.tips) as a program on the Mac's AppKit: a window with the sidebar of collections and the cards of tips, each with a
 * title, a text and a picture area.  Written for pearOS (docs/development/DEFAULT-APPS.md).  Apple's tips are downloaded from an
 * online service and carry Apple's own artwork: neither is available, so the collections and texts here are our own, about the
 * features of pearOS, and the picture area shows a symbol. */
#import <Cocoa/Cocoa.h>

static NSArray<NSDictionary *> *Collections(void) {
	return @[
		@{@"title": @"What's New", @"symbol": @"sparkles", @"tips": @[
			@{@"t": @"Find files with Spotlight", @"b": @"Press Command-Space and start typing.  Spotlight finds applications, documents, folders and messages, and can do quick calculations.", @"s": @"magnifyingglass"},
			@{@"t": @"Use the Dock", @"b": @"Click an icon to open an application.  Drag icons to rearrange them; drag a folder to the right side to keep it at hand.", @"s": @"dock.rectangle"}]},
		@{@"title": @"Windows", @"symbol": @"macwindow", @"tips": @[
			@{@"t": @"Snap windows to the edges", @"b": @"Drag a window to the left or right edge of the screen to fill half of it, or to the top to fill all of it.", @"s": @"rectangle.split.2x1"},
			@{@"t": @"Switch between applications", @"b": @"Hold Command and press Tab to move between open applications.  Press the Grave key to move between the windows of one application.", @"s": @"command"}]},
		@{@"title": @"Files", @"symbol": @"folder", @"tips": @[
			@{@"t": @"Preview with Space", @"b": @"Select a file in Finder and press the Space bar to see a Quick Look of it without opening an application.", @"s": @"eye"},
			@{@"t": @"Tag your files", @"b": @"Use File > Tags to colour-code documents, then find them in the sidebar of Finder.", @"s": @"tag"}]},
		@{@"title": @"Keyboard", @"symbol": @"keyboard", @"tips": @[
			@{@"t": @"Take a screenshot", @"b": @"Press Shift-Command-3 for the whole screen, Shift-Command-4 to select an area, Shift-Command-5 for the options.", @"s": @"camera.viewfinder"},
			@{@"t": @"Type special characters", @"b": @"Hold a letter key to see accented variations, then press the number under the one you want.", @"s": @"character.cursor.ibeam"}]}];
}

@interface TPCard : NSView
- (instancetype)initWithTip: (NSDictionary *)d width: (CGFloat)w;
@end
@implementation TPCard
- (instancetype)initWithTip: (NSDictionary *)d width: (CGFloat)w {
	if (!(self = [super initWithFrame: NSMakeRect(0, 0, w, 150)])) return nil; self.wantsLayer = YES; self.layer.cornerRadius = 14; self.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent: 0.06].CGColor;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: d[@"s"] accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 48 weight: NSFontWeightLight]; iv.contentTintColor = NSColor.controlAccentColor; iv.frame = NSMakeRect(16, 35, 110, 80); [self addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: d[@"t"]]; t.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; t.frame = NSMakeRect(140, 104, w - 156, 24); [self addSubview: t];
	NSTextField *b = [NSTextField wrappingLabelWithString: d[@"b"]]; b.font = [NSFont systemFontOfSize: 13]; b.textColor = NSColor.secondaryLabelColor; b.frame = NSMakeRect(140, 14, w - 156, 84); [self addSubview: b];
	return self;
}
@end

@interface TPApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation TPApp {
	NSWindow *_win; NSTableView *_table; NSScrollView *_content; NSArray *_cols;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_cols = Collections(); [self buildMenu]; [self buildWindow]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildMenu {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	void (^add)(NSString *, NSArray *) = ^(NSString *t, NSArray *items) {
		NSMenuItem *mi = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; mi.submenu = m;
		for (NSArray *i in items) { if (!i.count) { [m addItem: NSMenuItem.separatorItem]; continue; }
			NSMenuItem *x = [m addItemWithTitle: i[0] action: NSSelectorFromString(i[1]) keyEquivalent: i[2]]; if (i.count > 3) x.keyEquivalentModifierMask = [i[3] unsignedIntegerValue]; }
	};
	add(@"Tips", @[@[@"About Tips", @"orderFrontStandardAboutPanel:", @""], @[], @[@"Hide Tips", @"hide:", @"h"], @[@"Hide Others", @"hideOtherApplications:", @"h", @(NSEventModifierFlagOption | NSEventModifierFlagCommand)], @[@"Show All", @"unhideAllApplications:", @""], @[], @[@"Quit Tips", @"terminate:", @"q"]]);
	add(@"File", @[@[@"Close Window", @"performClose:", @"w"]]);
	add(@"Edit", @[@[@"Copy", @"copy:", @"c"], @[@"Select All", @"selectAll:", @"a"]]);
	add(@"View", @[@[@"Toggle Sidebar", @"toggleSidebar:", @"s", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)], @[@"Enter Full Screen", @"toggleFullScreen:", @"f", @(NSEventModifierFlagControl | NSEventModifierFlagCommand)]]);
	add(@"Window", @[@[@"Minimize", @"performMiniaturize:", @"m"], @[@"Zoom", @"performZoom:", @""]]);
	add(@"Help", @[]);
}
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 760, 560) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Tips"; _win.minSize = NSMakeSize(520, 360); _win.releasedWhenClosed = NO; _win.restorable = NO;
	NSSplitViewController *sc = [NSSplitViewController new];
	NSViewController *sv = [NSViewController new]; NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 220, 560)];
	_table = [[NSTableView alloc] initWithFrame: ss.bounds]; _table.headerView = nil; _table.rowHeight = 32; _table.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: c]; _table.dataSource = self; _table.delegate = self; ss.documentView = _table; ss.drawsBackground = NO; sv.view = ss;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sv]; si.minimumThickness = 180; si.maximumThickness = 300; [sc addSplitViewItem: si];
	NSViewController *dc = [NSViewController new]; _content = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 540, 560)]; _content.hasVerticalScroller = YES; _content.drawsBackground = NO; dc.view = _content;
	NSSplitViewItem *di = [NSSplitViewItem splitViewItemWithViewController: dc]; di.minimumThickness = 320; [sc addSplitViewItem: di];
	_win.contentViewController = sc; [_win setContentSize: NSMakeSize(760, 560)]; [_win center];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.delegate = (id)self; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	[_table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
}
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _cols.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 220, 32)]; NSDictionary *d = _cols[r];
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: d[@"symbol"] accessibilityDescription: nil]]; iv.contentTintColor = NSColor.controlAccentColor; iv.frame = NSMakeRect(8, 6, 20, 20);
	NSTextField *t2 = [NSTextField labelWithString: d[@"title"]]; t2.frame = NSMakeRect(36, 7, 170, 17); [v addSubview: iv]; [v addSubview: t2]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	NSInteger r = _table.selectedRow; if (r < 0) return; NSArray *tips = _cols[r][@"tips"]; CGFloat w = MAX(300, NSWidth(_content.frame) - 48), y = 20;
	NSView *doc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, NSWidth(_content.frame), 20 + tips.count * 166 + 56)]; doc.autoresizingMask = NSViewWidthSizable;
	NSTextField *h = [NSTextField labelWithString: _cols[r][@"title"]]; h.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightBold]; h.frame = NSMakeRect(24, NSHeight(doc.frame) - 80, w, 34); [doc addSubview: h];
	for (NSDictionary *d in tips.reverseObjectEnumerator) { TPCard *c = [[TPCard alloc] initWithTip: d width: w]; c.frame = NSMakeRect(24, y, w, 150); c.autoresizingMask = NSViewWidthSizable; [doc addSubview: c]; y += 166; }
	h.frame = NSMakeRect(24, y + 6, w, 34); doc.frame = NSMakeRect(0, 0, NSWidth(_content.frame), y + 60); _content.documentView = doc; [doc scrollPoint: NSMakePoint(0, NSHeight(doc.frame))];
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("collections: %lu\n", (unsigned long)Collections().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; TPApp *d = [TPApp new]; a.delegate = d; [a run];
	}
	return 0;
}
