// SPDX-License-Identifier: BSD-2-Clause
/*
 * System Settings of pearOS (our own application, Objective-C on the real AppKit: pearOS and macOS).
 * Window 723 x 625 with the sidebar (search field, account row, the entries in the order of System Settings of macOS 26.7.2), back / forward
 * and the pane title in the toolbar.  The panes are views of this application (SSPanes.m); the panes of other entries are not written yet and
 * the detail side stays empty for them.  Settings are read and written through cfprefsd (CFPreferences) in the domains and keys Apple uses.
 * The pane registry LaunchServices/settings (SPRegistry) is optional: it gives the real pane icons (IconServices) and the search terms when the
 * extension bundles are installed.
 *
 *   System Settings [-r ROOT] [x-apple.systempreferences:ID[?anchor]]
 *   System Settings --sidebar              no window: the sidebar, one name per line, a blank line between sections
 *   SETTINGS_SHOT=/path.png                the window writes its picture once on screen, then quits (CI)
 */
#import <Cocoa/Cocoa.h>
#import "SPRegistry.h"
#import "SSUI.h"
#import "SSPanes.h"
#import "../dock-cocoa/DockIcons.h"

typedef struct { const char *name, *ident, *symbol; int r, g, b; } SSEntry;
/* Sections and order as measured on the Mac VM (accessibility tree of the sidebar, macOS 26.7.2); NULL name = gap between sections. */
static const SSEntry kEntries[] = {
	{ "Wi\xE2\x80\x91" "Fi", "com.apple.wifi-settings-extension", "wifi", 0x0a, 0x84, 0xff },
	{ "Bluetooth", "com.apple.BluetoothSettings", "dot.radiowaves.right", 0x0a, 0x84, 0xff },
	{ "Network", "com.apple.Network-Settings.extension", "globe", 0x0a, 0x84, 0xff },
	{ "Energy", "com.apple.Battery-Settings.extension", "bolt.fill", 0x30, 0xd1, 0x58 },
	{ NULL },
	{ "General", "com.apple.systempreferences.GeneralSettings", "gearshape", 0x8e, 0x8e, 0x93 },
	{ "Accessibility", "com.apple.Accessibility-Settings.extension", "accessibility", 0x0a, 0x84, 0xff },
	{ "Appearance", "com.apple.Appearance-Settings.extension", "circle.lefthalf.filled", 0x1c, 0x1c, 0x1e },
	{ "Desktop & Dock", "com.apple.Desktop-Settings.extension", "dock.rectangle", 0x1c, 0x1c, 0x1e },
	{ "Displays", "com.apple.Displays-Settings.extension", "sun.max.fill", 0x0a, 0x84, 0xff },
	{ "Menu Bar", "com.apple.ControlCenter-Settings.extension", "menubar.rectangle", 0x8e, 0x8e, 0x93 },
	{ "Pear Intelligence & Siri", "com.apple.Siri-Settings.extension", "waveform", 0x5e, 0x5c, 0xe6 },
	{ "Spotlight", "com.apple.Spotlight-Settings.extension", "magnifyingglass", 0x8e, 0x8e, 0x93 },
	{ "Wallpaper", "com.apple.Wallpaper-Settings.extension", "photo", 0x32, 0xad, 0xe6 },
	{ NULL },
	{ "Notifications", "com.apple.Notifications-Settings.extension", "bell.badge.fill", 0xff, 0x3b, 0x30 },
	{ "Sound", "com.apple.Sound-Settings.extension", "speaker.wave.3.fill", 0xff, 0x2d, 0x55 },
	{ "Focus", "com.apple.Focus-Settings.extension", "moon.fill", 0x5e, 0x5c, 0xe6 },
	{ "Screen Time", "com.apple.Screen-Time-Settings.extension", "hourglass", 0x5e, 0x5c, 0xe6 },
	{ NULL },
	{ "Lock Screen", "com.apple.Lock-Screen-Settings.extension", "lock.fill", 0x1c, 0x1c, 0x1e },
	{ "Privacy & Security", "com.apple.settings.PrivacySecurity.extension", "hand.raised.fill", 0x0a, 0x84, 0xff },
	{ "Login Password", "com.apple.Touch-ID-Settings.extension", "touchid", 0x8e, 0x8e, 0x93 },
	{ "Users & Groups", "com.apple.Users-Groups-Settings.extension", "person.2.fill", 0x0a, 0x84, 0xff },
	{ NULL },
	{ "Internet Accounts", "com.apple.Internet-Accounts-Settings.extension", "at", 0x0a, 0x84, 0xff },
	{ "Game Center", "com.apple.Game-Center-Settings.extension", "gamecontroller.fill", 0xf2, 0xf2, 0xf7 },
	{ "iCloud", "com.apple.systempreferences.AppleIDSettings:icloud", "icloud.fill", 0x0a, 0x84, 0xff },
	{ "Wallet & Apple Pay", "com.apple.WalletSettingsExtension", "wallet.pass.fill", 0x1c, 0x1c, 0x1e },
	{ NULL },
	{ "Keyboard", "com.apple.Keyboard-Settings.extension", "keyboard.fill", 0x8e, 0x8e, 0x93 },
	{ "Mouse", "com.apple.Mouse-Settings.extension", "computermouse.fill", 0x8e, 0x8e, 0x93 },
	{ "Printers & Scanners", "com.apple.Print-Scan-Settings.extension", "printer.fill", 0x8e, 0x8e, 0x93 },
};
#define NENTRIES (sizeof kEntries / sizeof kEntries[0])

static NSString *gRoot = @"";
static NSString *const kAccountIdent = @"com.apple.systempreferences.AppleIDSettings";

/* the owner's own pictures for entries that have one (assets/, Resources of the bundle); they win over the pane bundle's icon so the sidebar looks the same everywhere */
static NSImage *OwnEntryIcon(NSString *ident)
{
	NSString *n = [ident isEqualToString: @"com.apple.Accessibility-Settings.extension"] ? @"accessib" : [ident isEqualToString: @"com.apple.Siri-Settings.extension"] ? @"pear_intelligence" : nil;
	NSImage *i = n ? SSAsset(n) : nil; if (!i) return nil;
	i = [i copy]; i.size = NSMakeSize(24, 24); return i;
}

@interface SSEntryObj : NSObject
@property NSString *name, *ident, *symbol;
@property NSColor *color;
@end
@implementation SSEntryObj
@end

static NSArray<SSEntryObj *> *AllEntries(void)      /* NSNull-free list; a nil name entry is a gap */
{
	NSMutableArray *a = [NSMutableArray array];
	for (size_t i = 0; i < NENTRIES; i++) {
		SSEntryObj *e = [SSEntryObj new];
		if (kEntries[i].name) { e.name = @(kEntries[i].name); e.ident = @(kEntries[i].ident); e.symbol = @(kEntries[i].symbol); e.color = [NSColor colorWithSRGBRed: kEntries[i].r / 255.0 green: kEntries[i].g / 255.0 blue: kEntries[i].b / 255.0 alpha: 1]; }
		[a addObject: e];
	}
	return a;
}

@interface SSCell : NSTableCellView
@end
@implementation SSCell
- (void)layout
{
	[super layout];
	self.imageView.frame = NSMakeRect(8, 4, 24, 24);
	self.textField.frame = NSMakeRect(40, 6, MAX(20, NSWidth(self.bounds) - 48), 17);
}
@end

@interface SSController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate, NSToolbarDelegate, SSNavigator>
@end

@implementation SSController
{
	NSWindow *window; NSTableView *table; NSSearchField *search; NSView *detail; NSView *paneView; NSScrollView *paneScroll;
	NSArray<SSEntryObj *> *entries, *rows;      /* rows: entries matching the search; a nil name is a gap */
	NSMutableDictionary<NSString *, SPPane *> *registry;
	NSMutableDictionary<NSString *, NSImage *> *icons;
	NSMutableArray<NSString *> *history; NSInteger histPos;
	NSString *current, *pendingURL; BOOL navigating;
}

- (void)loadRegistry
{
	registry = [NSMutableDictionary dictionary];
	for (SPPane *p in SPPanesInDirectories(SPExtensionDirectories(gRoot))) registry[p.identifier] = p;
}

- (void)filter:(NSString *)text
{
	NSString *t = [text stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
	NSMutableArray *r = [NSMutableArray array];
	if (!t.length) { rows = entries; [table reloadData]; return; }
	for (SSEntryObj *e in entries) {
		if (!e.name) continue;
		SPPane *p = registry[e.ident];
		if ([e.name rangeOfString: t options: NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound || (p && SPPaneMatches(p, t))) [r addObject: e];
	}
	rows = r; [table reloadData];
}

static NSImage *Tile(SSEntryObj *e)
{
	return [NSImage imageWithSize: NSMakeSize(24, 24) flipped: NO drawingHandler: ^BOOL(NSRect rect) {
		[e.color setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSInsetRect(rect, 0.5, 0.5) xRadius: 6 yRadius: 6] fill];
		NSImage *s = [NSImage imageWithSystemSymbolName: e.symbol accessibilityDescription: nil];
		if (s) {
			s = [s imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: 13 weight: NSFontWeightMedium]];
			NSImage *w = [NSImage imageWithSize: s.size flipped: NO drawingHandler: ^BOOL(NSRect r2) { [s drawInRect: r2]; [NSColor.whiteColor set]; NSRectFillUsingOperation(r2, NSCompositingOperationSourceAtop); return YES; }];
			NSSize z = w.size; [w drawInRect: NSMakeRect((24 - z.width) / 2, (24 - z.height) / 2, z.width, z.height)];
		}
		return YES; }];
}

/* The real icon of the pane bundle (IconServices, as the Dock asks) when the extension is installed; else a drawn tile. */
- (NSImage *)iconFor:(SSEntryObj *)e
{
	NSImage *i = icons[e.ident]; if (i) return i;
	i = OwnEntryIcon(e.ident); if (i) return icons[e.ident] = i;
	SPPane *p = registry[e.ident];
	icons[e.ident] = Tile(e);
	if (!p) return icons[e.ident];
	NSString *ident = e.ident;
	DockLoadBundleIcon(p.path, 24, 2, ^(CGImageRef image) {
		if (!image) return;
		NSImage *n = [[NSImage alloc] initWithCGImage: image size: NSMakeSize(24, 24)];
		dispatch_async(dispatch_get_main_queue(), ^{
			self->icons[ident] = n;
			for (NSUInteger r = 0; r < self->rows.count; r++) { if (![self->rows[r].ident isEqualToString: ident]) continue; NSTableCellView *v = [self->table viewAtColumn: 0 row: (NSInteger)r + 1 makeIfNecessary: NO]; if ([v isKindOfClass: NSTableCellView.class]) v.imageView.image = n; }
		});
	});
	return icons[e.ident];
}

- (void)buildWindow
{
	icons = [NSMutableDictionary dictionary];
	window = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 723, 625)
		styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView
		backing: NSBackingStoreBuffered defer: NO];
	window.title = @"System Settings"; window.delegate = self; window.minSize = NSMakeSize(660, 420);
	window.toolbarStyle = NSWindowToolbarStyleUnified;
	[window setFrameAutosaveName: @"SystemSettingsWindow"];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"main"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; window.toolbar = tb;

	/* sidebar: search field above the list */
	NSViewController *sideVC = [NSViewController new];
	NSView *side = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 223, 625)]; sideVC.view = side;
	search = [[NSSearchField alloc] initWithFrame: NSMakeRect(18, 625 - 90, 195, 28)];
	search.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; search.placeholderString = @"Search"; search.delegate = self;
	NSScrollView *scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 223, 625 - 98)];
	scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO; scroll.autohidesScrollers = YES;
	table = [[NSTableView alloc] initWithFrame: scroll.bounds];
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"pane"]; col.resizingMask = NSTableColumnAutoresizingMask; col.width = 200;
	[table addTableColumn: col]; table.headerView = nil; table.backgroundColor = NSColor.clearColor;
	table.style = NSTableViewStyleSourceList; table.rowHeight = 30; table.intercellSpacing = NSMakeSize(0, 2);
	table.dataSource = self; table.delegate = self; table.allowsEmptySelection = NO;
	scroll.documentView = table;
	[side addSubview: scroll]; [side addSubview: search];

	/* detail: the pane, below the toolbar */
	NSViewController *detailVC = [NSViewController new];
	detail = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 500, 625)]; detailVC.view = detail;

	NSSplitViewController *svc = [NSSplitViewController new];
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 215; si.maximumThickness = 320;
	[svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: detailVC]];
	window.contentViewController = svc; [window setContentSize: NSMakeSize(723, 625)];
	window.initialFirstResponder = table; [window center];
	dispatch_async(dispatch_get_main_queue(), ^{ [svc.splitView setPosition: 215 ofDividerAtIndex: 0]; });
}

/* toolbar: back and forward (one group), as the real window */
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers:(NSToolbar *)t { return @[ @"nav", NSToolbarFlexibleSpaceItemIdentifier ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return @[ @"nav" ]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSToolbarItemIdentifier)ident willBeInsertedIntoToolbar:(BOOL)flag
{
	NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: ident images: @[ [NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: @"Back"], [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: @"Forward"] ]
		selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Back", @"Forward" ] target: self action: @selector(navigate:)];
	g.navigational = YES; return g;
}
- (void)navigate:(NSToolbarItemGroup *)g
{
	NSInteger d = g.selectedIndex == 0 ? -1 : 1, p = histPos + d;
	if (p < 0 || p >= (NSInteger)history.count) return;
	histPos = p; navigating = YES; [self showIdentifier: history[(NSUInteger)p]]; navigating = NO; [self updateNav];
}
- (BOOL)validateToolbarItem:(NSToolbarItem *)i { return YES; }
- (void)updateNav
{
	for (NSToolbarItem *i in window.toolbar.items) if ([i isKindOfClass: NSToolbarItemGroup.class]) {
		NSToolbarItemGroup *g = (id)i; g.subitems[0].enabled = histPos > 0; g.subitems[1].enabled = histPos + 1 < (NSInteger)history.count;
	}
}

- (void)openPane:(NSString *)ident { [self showIdentifier: ident]; }

- (void)showIdentifier:(NSString *)ident
{
	SSEntryObj *entry = nil; for (SSEntryObj *e in entries) if ([e.ident isEqualToString: ident]) entry = e;
	NSString *title = entry ? entry.name : SSPaneTitle(ident); if (!title) return;
	if (!navigating) {
		if (history.count && [history[(NSUInteger)histPos] isEqualToString: ident]) { } else {
			if (histPos + 1 < (NSInteger)history.count) [history removeObjectsInRange: NSMakeRange((NSUInteger)histPos + 1, history.count - (NSUInteger)histPos - 1)];
			[history addObject: ident]; histPos = (NSInteger)history.count - 1; }
	}
	current = ident; window.title = title;
	[paneView removeFromSuperview]; paneView = SSBuildPane(ident, self);
	if (paneView) { paneView.frame = detail.bounds; paneView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [detail addSubview: paneView]; }
	/* the sidebar follows (a pane hosted under General keeps General selected) */
	NSString *sel = entry ? ident : @"com.apple.systempreferences.GeneralSettings";
	if ([ident isEqualToString: kAccountIdent] && table.selectedRow != 0) { navigating = YES; [table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; navigating = NO; }
	else for (NSUInteger r = 0; r < rows.count; r++) if ([rows[r].ident isEqualToString: sel] && table.selectedRow != (NSInteger)r + 1) { navigating = YES; [table selectRowIndexes: [NSIndexSet indexSetWithIndex: r + 1] byExtendingSelection: NO]; navigating = NO; }
	[self updateNav];
}

/* NSTableView */
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return (NSInteger)rows.count + 1; }       /* row 0: the account */
- (CGFloat)tableView:(NSTableView *)t heightOfRow:(NSInteger)r { if (r == 0) return 52; return rows[(NSUInteger)r - 1].name ? 30 : 12; }
- (BOOL)tableView:(NSTableView *)t shouldSelectRow:(NSInteger)r { return r == 0 || rows[(NSUInteger)r - 1].name != nil; }
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)r
{
	if (r == 0) {          /* signed out: the row asks to sign in (the service is not available: it opens the Pear Account pane, which says so) */
		NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 200, 52)];
		NSImage *pic = SSAsset(@"pearid");
		NSImageView *iv = [NSImageView imageViewWithImage: pic ?: [NSImage imageWithSystemSymbolName: @"person.crop.circle.fill" accessibilityDescription: nil] ?: [NSImage new]];
		iv.frame = NSMakeRect(8, 6, 40, 40); iv.imageScaling = NSImageScaleProportionallyUpOrDown;
		if (!pic) { iv.contentTintColor = NSColor.tertiaryLabelColor; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 36 weight: NSFontWeightRegular]; }
		[v addSubview: iv];
		NSTextField *a = SSLabel(@"Sign in", 13, NSFontWeightSemibold, nil); a.frame = NSMakeRect(56, 28, 140, 17); [v addSubview: a];
		NSTextField *b = SSLabel(@"with your Pear Account", 11, NSFontWeightRegular, NSColor.secondaryLabelColor); b.font = [NSFont systemFontOfSize: 10]; b.frame = NSMakeRect(54, 10, 126, 14); [v addSubview: b];
		return v;
	}
	SSEntryObj *e = rows[(NSUInteger)r - 1];
	if (!e.name) return [[NSView alloc] initWithFrame: NSZeroRect];
	SSCell *v = [t makeViewWithIdentifier: @"pane" owner: self];
	if (!v) {
		v = [[SSCell alloc] initWithFrame: NSMakeRect(0, 0, 200, 30)]; v.identifier = @"pane";
		NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(8, 4, 24, 24)]; [v addSubview: iv]; v.imageView = iv;
		NSTextField *tf = [NSTextField labelWithString: @""]; tf.translatesAutoresizingMaskIntoConstraints = YES; tf.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: tf]; v.textField = tf;
	}
	v.textField.stringValue = e.name; v.imageView.image = [self iconFor: e];
	return v;
}
- (void)tableViewSelectionDidChange:(NSNotification *)n
{
	NSInteger r = table.selectedRow; if (navigating || r < 0) return;
	if (r == 0) { [self showIdentifier: kAccountIdent]; return; }
	[self showIdentifier: rows[(NSUInteger)r - 1].ident];
}

- (void)controlTextDidChange:(NSNotification *)n
{
	[self filter: search.stringValue];
	NSUInteger first = NSNotFound; for (NSUInteger i = 0; i < rows.count; i++) { if (rows[i].name && [rows[i].ident isEqualToString: current]) { first = i; break; } if (rows[i].name && first == NSNotFound) first = i; }
	if (first != NSNotFound) [table selectRowIndexes: [NSIndexSet indexSetWithIndex: first + 1] byExtendingSelection: NO];
}
- (void)focusSearch:(id)sender { [window makeFirstResponder: search]; }

- (void)application:(NSApplication *)app openURLs:(NSArray<NSURL *> *)urls { for (NSURL *u in urls) { [self selectURL: u.absoluteString]; break; } [window makeKeyAndOrderFront: nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (void)selectURL:(NSString *)url
{
	NSString *s = [url substringFromIndex: MIN(url.length, 26)]; NSRange q = [s rangeOfString: @"?"]; if (q.location != NSNotFound) s = [s substringToIndex: q.location];
	SPPane *p = SPPaneForURL(registry.allValues, url, NULL); if (p) s = p.identifier;
	[self showIdentifier: s];
}

static NSMenuItem *Item(NSString *title, SEL action, NSString *key, id target)
{ NSMenuItem *i = [[NSMenuItem alloc] initWithTitle: title action: action keyEquivalent: key]; i.target = target; return i; }

- (void)buildMenus
{
	NSMenu *bar = [NSMenu new];
	NSMenuItem *appItem = [NSMenuItem new]; [bar addItem: appItem];
	NSMenu *am = [[NSMenu alloc] initWithTitle: @"System Settings"]; appItem.submenu = am;
	[am addItem: Item(@"About System Settings", @selector(orderFrontStandardAboutPanel:), @"", NSApp)];
	[am addItem: [NSMenuItem separatorItem]];
	[am addItem: Item(@"Hide System Settings", @selector(hide:), @"h", NSApp)];
	[am addItem: [NSMenuItem separatorItem]];
	[am addItem: Item(@"Quit System Settings", @selector(terminate:), @"q", NSApp)];
	NSMenuItem *editItem = [NSMenuItem new]; [bar addItem: editItem];
	NSMenu *em = [[NSMenu alloc] initWithTitle: @"Edit"]; editItem.submenu = em;
	[em addItem: Item(@"Search", @selector(focusSearch:), @"f", self)];
	NSMenuItem *winItem = [NSMenuItem new]; [bar addItem: winItem];
	NSMenu *wm = [[NSMenu alloc] initWithTitle: @"Window"]; winItem.submenu = wm;
	[wm addItem: Item(@"Minimize", @selector(performMiniaturize:), @"m", nil)];
	[wm addItem: Item(@"Close", @selector(performClose:), @"w", nil)];
	NSApp.mainMenu = bar; NSApp.windowsMenu = wm;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	entries = AllEntries(); rows = entries; history = [NSMutableArray array];
	[self loadRegistry]; [self buildMenus]; [self buildWindow]; [table reloadData];
	NSString *first = pendingURL; pendingURL = nil;
	if (first) [self selectURL: first]; else [self showIdentifier: @"com.apple.systempreferences.GeneralSettings"];
	[window makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	const char *shot = getenv("SETTINGS_SHOT");
	if (shot) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		NSString *out = @(shot);
		NSTask *t = [NSTask launchedTaskWithLaunchPath: @"/usr/sbin/screencapture" arguments: @[ @"-x", @"-o", @"-l", [NSString stringWithFormat: @"%ld", (long)self->window.windowNumber], out ]];
		[t waitUntilExit]; [NSApp terminate: nil];
	});
}
- (void)setPendingURL:(NSString *)u { pendingURL = u; }
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		NSString *url = nil;
		for (int i = 1; i < argc; i++) {
			if (!strcmp(argv[i], "-r") && i + 1 < argc) gRoot = @(argv[++i]);
			else if (!strcmp(argv[i], "--sidebar")) { NSString *last = nil; for (SSEntryObj *e in AllEntries()) { if (e.name) printf("%s\n", e.name.UTF8String); else puts(""); last = e.name; } (void)last; return 0; }
			else if (!strncmp(argv[i], "x-apple.systempreferences:", 26)) url = @(argv[i]);
		}
		NSApplication *app = [NSApplication sharedApplication];
		app.activationPolicy = NSApplicationActivationPolicyRegular;
		SSController *c = [SSController new]; [c setPendingURL: url];
		app.delegate = c;
		[app run];
	}
	return 0;
}
