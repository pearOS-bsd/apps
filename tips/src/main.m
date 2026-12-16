/* Tips (the original's bundle is com.apple.helpviewer) as a program on the Mac's AppKit: a window of 908 x 698 with the toolbar
 * (Show Sidebar, Previous / Next, Home), the home page ("Need help? Find answers here.", the search field, the user guide card,
 * three featured topics, the tip collections, the categories), collection and tip pages, the sidebar.  Written for pearOS
 * (docs/development/DEFAULT-APPS.md).  Apple's tips and user guides are downloaded from an online service and carry Apple's
 * artwork: neither is available, so the collections and texts are our own, about pearOS, and the pictures are symbols. */
#import "menu.h"
#import <objc/runtime.h>

static NSArray<NSDictionary *> *Collections(void) {
	return @[
		@{@"title": @"What's New", @"sub": @"in pearOS", @"symbol": @"sparkles", @"tips": @[
			@{@"t": @"Find files with Spotlight", @"b": @"Press Command-Space and start typing.  Spotlight finds applications, documents, folders and messages, and does quick calculations.", @"s": @"magnifyingglass"},
			@{@"t": @"Use the Dock", @"b": @"Click an icon to open an application.  Drag icons to rearrange them; drag a folder to the right side to keep it at hand.", @"s": @"dock.rectangle"},
			@{@"t": @"Open the Control Center", @"b": @"Click the switches icon in the menu bar for Wi-Fi, Bluetooth, brightness, volume and more.", @"s": @"switch.2"}]},
		@{@"title": @"Welcome", @"sub": @"Get to know your computer", @"symbol": @"hand.wave", @"tips": @[
			@{@"t": @"Snap windows to the edges", @"b": @"Drag a window to the left or right edge of the screen to fill half of it, or to the top to fill all of it.", @"s": @"rectangle.split.2x1"},
			@{@"t": @"Switch between applications", @"b": @"Hold Command and press Tab to move between open applications.  Press the Grave key to move between the windows of one application.", @"s": @"command"},
			@{@"t": @"Change the wallpaper", @"b": @"Open System Settings and choose Wallpaper to pick a picture or a colour for your desktop.", @"s": @"photo"}]},
		@{@"title": @"Essentials", @"sub": @"Must-know features you'll love", @"symbol": @"star", @"tips": @[
			@{@"t": @"Preview with Space", @"b": @"Select a file in Finder and press the Space bar to see a Quick Look of it without opening an application.", @"s": @"eye"},
			@{@"t": @"Tag your files", @"b": @"Use File > Tags to colour-code documents, then find them in the sidebar of Finder.", @"s": @"tag"},
			@{@"t": @"Take a screenshot", @"b": @"Press Shift-Command-3 for the whole screen, Shift-Command-4 to select an area, Shift-Command-5 for the options.", @"s": @"camera.viewfinder"},
			@{@"t": @"Type special characters", @"b": @"Hold a letter key to see accented variations, then press the number under the one you want.", @"s": @"character.cursor.ibeam"}]}];
}
static NSArray *Featured(void) {
	return @[@[@"list.star", @"New features in pearOS", @"Discover what's new in pearOS.", @0], @[@"magnifyingglass", @"Find anything with Spotlight", @"Open applications, files and answers without lifting your hands off the keyboard.", @0], @[@"person.crop.circle.badge.checkmark", @"Add a personal touch", @"Change your wallpaper, add widgets to your desktop, and more.", @2]];
}

#pragma mark Views

@interface TPFlip : NSView @end
@implementation TPFlip - (BOOL)isFlipped { return YES; } @end

@interface TPCard : NSButton @end
@implementation TPCard
- (void)drawRect: (NSRect)r { [super drawRect: r]; }
@end

@interface TPApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate>
@end
@implementation TPApp {
	NSWindow *_win; NSScrollView *_scroll; NSSplitViewController *_split; NSMutableArray *_hist; NSInteger _pos; NSSegmentedControl *_nav; NSTableView *_table; NSArray *_rows;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	PMenuBuild(@"Tips\n  About Tips\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Tips\n  Hide Others\n  Show All\n  ---\n  Quit Tips\n  Quit and Keep Windows\n"
		"File\n  Print…\n  ---\n  Close\n  Close All\n"
		"Edit\n  Undo\n  Redo\n  ---\n  Cut\n  Copy\n  Paste\n  Delete\n  Select All\n  ---\n  Find\n    Help Search\n    ---\n    Find…\n    Find Next\n    Find Previous\n    ---\n    Use Selection for Find\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
		"View\n  Show Sidebar\n  Enter Full Screen\n"
		"Window\n  Minimize\n  Minimize All\n  Zoom\n  Zoom All\n  ---\n  Bring All to Front\n  Arrange in Front\n"
		"Help\n  User Guide\n  What's New in pearOS\n", self, @{});
	_hist = [NSMutableArray arrayWithObject: @{@"k": @"home"}]; _pos = 0; _rows = [@[@{@"k": @"home", @"title": @"Home", @"sym": @"house"}] arrayByAddingObjectsFromArray: [self collectionRows]];
	[self buildWindow]; [self show]; [_win makeKeyAndOrderFront: nil]; [_win makeFirstResponder: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (NSArray *)collectionRows { NSMutableArray *r = [NSMutableArray array]; NSArray *c = Collections(); for (NSUInteger i = 0; i < c.count; i++) [r addObject: @{@"k": @"collection", @"i": @(i), @"title": c[i][@"title"], @"sym": c[i][@"symbol"]}]; return r; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)buildWindow {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(210, 71, 908, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Tips"; _win.titleVisibility = NSWindowTitleHidden; _win.minSize = NSMakeSize(540, 400); _win.releasedWhenClosed = NO; _win.restorable = NO; _win.frameAutosaveName = @"";
	_split = [NSSplitViewController new];
	NSViewController *sv = [NSViewController new]; NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 220, 600)];
	_table = [[NSTableView alloc] initWithFrame: ss.bounds]; _table.headerView = nil; _table.rowHeight = 32; _table.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [_table addTableColumn: c]; _table.dataSource = self; _table.delegate = self; ss.documentView = _table; ss.drawsBackground = NO; sv.view = ss;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sv]; si.minimumThickness = 180; si.maximumThickness = 300; si.collapsed = YES; [_split addSplitViewItem: si];
	NSViewController *dc = [NSViewController new]; _scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 908, 698)]; _scroll.hasVerticalScroller = YES; _scroll.drawsBackground = YES; _scroll.backgroundColor = NSColor.textBackgroundColor; dc.view = _scroll;
	NSSplitViewItem *di = [NSSplitViewItem splitViewItemWithViewController: dc]; di.minimumThickness = 400; [_split addSplitViewItem: di];
	_win.contentViewController = _split; [_win setFrame: NSMakeRect(210, 800 - 31 - 698, 908, 698) display: NO];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.displayMode = NSToolbarDisplayModeIconOnly; tb.delegate = self; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;
}
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, @"nav", @"home"]; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"nav"]) {
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[[NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: @"Previous"], [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: @"Next"]] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[@"Previous", @"Next"] target: self action: @selector(navigate:)];
		g.label = @"Navigation"; _nav = (NSSegmentedControl *)g.view; [self updateNav]; return g;
	}
	if ([i isEqual: @"home"]) { NSToolbarItem *h = [[NSToolbarItem alloc] initWithItemIdentifier: i]; h.image = [NSImage imageWithSystemSymbolName: @"house" accessibilityDescription: @"Home"]; h.label = @"Home"; h.target = self; h.action = @selector(goHome:); h.bordered = YES; return h; }
	return nil;
}
- (void)updateNav { [_nav setEnabled: _pos > 0 forSegment: 0]; [_nav setEnabled: _pos < (NSInteger)_hist.count - 1 forSegment: 1]; }
- (void)navigate: (NSSegmentedControl *)s { NSInteger d = s.selectedSegment == 0 ? -1 : 1; if (_pos + d < 0 || _pos + d >= (NSInteger)_hist.count) return; _pos += d; [self show]; }
- (void)goHome: (id)s { [self push: @{@"k": @"home"}]; }
- (void)push: (NSDictionary *)p { [_hist removeObjectsInRange: NSMakeRange(_pos + 1, _hist.count - _pos - 1)]; [_hist addObject: p]; _pos++; [self show]; }
#pragma mark Pages
- (NSTextField *)label: (NSString *)s font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = f; t.textColor = c ?: NSColor.labelColor; t.frame = r; return t;
}
- (NSButton *)hit: (NSRect)r target: (NSDictionary *)p {
	NSButton *b = [[NSButton alloc] initWithFrame: r]; b.bordered = NO; b.title = @""; b.target = self; b.action = @selector(open:); b.identifier = nil; objc_setAssociatedObject(b, "p", p, OBJC_ASSOCIATION_RETAIN); return b;
}
- (void)open: (NSButton *)b { [self push: objc_getAssociatedObject(b, "p")]; }
- (NSImageView *)symbol: (NSString *)n size: (CGFloat)sz frame: (NSRect)r {
	NSImageView *v = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: n accessibilityDescription: nil] ?: [NSImage imageWithSystemSymbolName: @"questionmark" accessibilityDescription: nil]];
	v.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: sz weight: NSFontWeightRegular]; v.contentTintColor = NSColor.controlAccentColor; v.frame = r; return v;
}
- (void)show {
	NSDictionary *p = _hist[_pos]; CGFloat W = _scroll.contentSize.width; TPFlip *doc = [[TPFlip alloc] initWithFrame: NSMakeRect(0, 0, W, 800)]; CGFloat y = 0;
	NSString *k = p[@"k"];
	if ([k isEqual: @"home"]) {
		NSTextField *h = [self label: @"Need help? Find answers here." font: [NSFont systemFontOfSize: 34 weight: NSFontWeightMedium] color: nil frame: NSMakeRect((W - 485) / 2, 70, 485, 43)]; h.alignment = NSTextAlignmentCenter; [doc addSubview: h];
		NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect((W - 535) / 2, 125, 535, 36)]; sf.placeholderString = @"“Take a screenshot” or “Text size”"; sf.font = [NSFont systemFontOfSize: 13]; sf.delegate = (id)self; [doc addSubview: sf];
		NSView *g = [[TPFlip alloc] initWithFrame: NSMakeRect(32, 231, 275, 260)]; g.wantsLayer = YES; g.layer.cornerRadius = 18; g.layer.masksToBounds = YES;
		CAGradientLayer *gl = [CAGradientLayer layer]; gl.frame = g.bounds; gl.colors = @[(id)[NSColor colorWithRed: 0.2 green: 0.75 blue: 0.45 alpha: 1].CGColor, (id)[NSColor colorWithRed: 0.05 green: 0.45 blue: 0.3 alpha: 1].CGColor]; [g.layer addSublayer: gl]; [doc addSubview: g];
		NSTextField *gt = [self label: @"pearOS User Guide" font: [NSFont systemFontOfSize: 22 weight: NSFontWeightBold] color: NSColor.whiteColor frame: NSMakeRect(16, 190, 243, 28)]; [g addSubview: gt];
		[g addSubview: [self label: @"See the full guide for your computer." font: [NSFont systemFontOfSize: 12 weight: NSFontWeightMedium] color: NSColor.whiteColor frame: NSMakeRect(16, 218, 243, 34)]];
		CGFloat ry = 231; NSArray *f = Featured(); for (NSUInteger i = 0; i < f.count; i++) {
			[doc addSubview: [self symbol: f[i][0] size: 26 frame: NSMakeRect(358, ry + 20, 44, 44)]];
			[doc addSubview: [self label: f[i][1] font: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold] color: nil frame: NSMakeRect(425, ry + 20, 430, 17)]];
			[doc addSubview: [self label: f[i][2] font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(425, ry + 40, 430, 34)]];
			if (i < f.count - 1) { NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(425, ry + 85, 434, 1)]; line.boxType = NSBoxSeparator; [doc addSubview: line]; }
			[doc addSubview: [self hit: NSMakeRect(337, ry, 522, 86) target: @{@"k": @"collection", @"i": f[i][3]}]]; ry += 86;
		}
		[doc addSubview: [self label: @"Tips" font: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] color: nil frame: NSMakeRect(32, 520, 300, 36)]];
		NSArray *c = Collections(); for (NSUInteger i = 0; i < c.count; i++) { [doc addSubview: [self cardFor: c[i] at: NSMakeRect(20 + i * 211, 612, 216, 178)]]; [doc addSubview: [self hit: NSMakeRect(20 + i * 211, 612, 216, 178) target: @{@"k": @"collection", @"i": @(i)}]]; }
		{ NSButton *all = [NSButton buttonWithTitle: @"See All" target: self action: @selector(goHome:)]; all.bordered = NO; all.contentTintColor = NSColor.controlAccentColor; all.frame = NSMakeRect(W - 130, 895, 66, 24); [doc addSubview: all];
		  NSArray *cats = @[@"Productivity", @"Exploration", @"Communication", @"Entertainment & Home", @"Creativity", @"Utilities"]; CGFloat cx = 32; for (NSString *ct in cats) { NSButton *b = [NSButton buttonWithTitle: ct target: nil action: NULL]; b.bezelStyle = NSBezelStyleRounded; b.frame = NSMakeRect(cx, 938, [ct sizeWithAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13]}].width + 28, 28); [doc addSubview: b]; cx += NSWidth(b.frame) + 8; }
		  [doc addSubview: [self label: @"User Guides" font: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] color: nil frame: NSMakeRect(32, 890, 400, 36)]];
		  [doc addSubview: [self label: @"The user guides are an online service of Apple's: not available here." font: [NSFont systemFontOfSize: 12] color: NSColor.tertiaryLabelColor frame: NSMakeRect(32, 985, 500, 16)]]; }
		y = 1060;
	} else if ([k isEqual: @"collection"]) {
		NSDictionary *c = Collections()[[p[@"i"] integerValue]]; [doc addSubview: [self label: c[@"title"] font: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] color: nil frame: NSMakeRect(32, 70, W - 64, 36)]];
		[doc addSubview: [self label: c[@"sub"] font: [NSFont systemFontOfSize: 15] color: NSColor.secondaryLabelColor frame: NSMakeRect(32, 108, W - 64, 22)]]; y = 150; NSArray *t = c[@"tips"];
		for (NSUInteger i = 0; i < t.count; i++) { NSView *card = [self tipCard: t[i] width: W - 64]; card.frame = NSMakeRect(32, y, W - 64, 150); [doc addSubview: card]; [doc addSubview: [self hit: card.frame target: @{@"k": @"tip", @"i": p[@"i"], @"j": @(i)}]]; y += 166; }
	} else {
		NSDictionary *t = Collections()[[p[@"i"] integerValue]][@"tips"][[p[@"j"] integerValue]];
		[doc addSubview: [self symbol: t[@"s"] size: 90 frame: NSMakeRect(W / 2 - 60, 80, 120, 120)]];
		NSTextField *h = [self label: t[@"t"] font: [NSFont systemFontOfSize: 28 weight: NSFontWeightBold] color: nil frame: NSMakeRect(60, 230, W - 120, 36)]; h.alignment = NSTextAlignmentCenter; [doc addSubview: h];
		NSTextField *b = [self label: t[@"b"] font: [NSFont systemFontOfSize: 16] color: NSColor.secondaryLabelColor frame: NSMakeRect(120, 280, W - 240, 120)]; b.alignment = NSTextAlignmentCenter; [doc addSubview: b]; y = 430;
	}
	doc.frame = NSMakeRect(0, 0, W, MAX(y, NSHeight(_scroll.frame))); _scroll.documentView = doc; [doc scrollPoint: NSZeroPoint]; [self updateNav];
}
- (NSView *)cardFor: (NSDictionary *)c at: (NSRect)r {
	NSView *v = [[TPFlip alloc] initWithFrame: r]; v.wantsLayer = YES; v.layer.cornerRadius = 20; v.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent: 0.05].CGColor; v.layer.borderColor = [NSColor.separatorColor CGColor]; v.layer.borderWidth = 0.5;
	[v addSubview: [self symbol: c[@"symbol"] size: 44 frame: NSMakeRect(0, 18, r.size.width, 70)]];
	[v addSubview: [self label: c[@"title"] font: [NSFont systemFontOfSize: 15 weight: NSFontWeightBold] color: nil frame: NSMakeRect(16, 100, r.size.width - 32, 20)]];
	[v addSubview: [self label: [NSString stringWithFormat: @"%@, %lu tips", c[@"sub"], (unsigned long)[c[@"tips"] count]] font: [NSFont systemFontOfSize: 12] color: NSColor.secondaryLabelColor frame: NSMakeRect(16, 120, r.size.width - 32, 44)]];
	return v;
}
- (NSView *)tipCard: (NSDictionary *)d width: (CGFloat)w {
	NSView *v = [[TPFlip alloc] initWithFrame: NSMakeRect(0, 0, w, 150)]; v.wantsLayer = YES; v.layer.cornerRadius = 14; v.layer.backgroundColor = [NSColor.labelColor colorWithAlphaComponent: 0.05].CGColor;
	[v addSubview: [self symbol: d[@"s"] size: 44 frame: NSMakeRect(16, 35, 110, 80)]];
	[v addSubview: [self label: d[@"t"] font: [NSFont systemFontOfSize: 17 weight: NSFontWeightBold] color: nil frame: NSMakeRect(140, 24, w - 156, 24)]];
	[v addSubview: [self label: d[@"b"] font: [NSFont systemFontOfSize: 13] color: NSColor.secondaryLabelColor frame: NSMakeRect(140, 52, w - 156, 84)]];
	return v;
}
#pragma mark Sidebar
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return _rows.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 220, 32)]; NSDictionary *d = _rows[r];
	NSImageView *iv = [self symbol: d[@"sym"] size: 13 frame: NSMakeRect(8, 6, 20, 20)]; NSTextField *t2 = [NSTextField labelWithString: d[@"title"]]; t2.frame = NSMakeRect(36, 7, 170, 17); [v addSubview: iv]; [v addSubview: t2]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { NSInteger r = _table.selectedRow; if (r >= 0) [self push: @{@"k": _rows[r][@"k"], @"i": _rows[r][@"i"] ?: @0}]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("collections: %lu\n", (unsigned long)Collections().count); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; TPApp *d = [TPApp new]; a.delegate = d; [a run];
	}
	return 0;
}
