/* Add Printer (com.apple.print.add 12.2, LSUIElement; the sheet-less window System Settings > Printers & Scanners opens): one titled window "Add Printer"
 * about 547 x 512 at (38,216) with a centred toolbar of three selectable items, Default, IP and Windows (UBrowserDefaultToolbarItems: the plug-ins
 * Uber, IP and SMB).  Measured on the Mac VM (macOS 26.7.2, 2026-12-18; the VM has no printer on the network):
 *   Default: search field, a table with the columns Name and Kind (empty), then a box with Name, Location and Use (all disabled) and the Add button
 *     (disabled) with a Help button at the left.
 *   IP: Address (host name or IP address; hint "Enter host name or IP address."), Protocol (a pop-up, "Internet Printing Protocol - IPP"), Queue,
 *     over the same Name / Location / Use box.
 *   Windows: an empty browser (workgroups of an SMB network).
 * Menus: Add Printer (About, Services, Hide, Hide Others, Show All, Quit Printer Proxy), Edit, Window, Help.
 * Ours: the same window.  The Default list is what CUPS finds on the network (cupsEnumDests with CUPS_PRINTER_DISCOVERED, printers advertised by
 * Bonjour/DNS-SD), shown with its make and model; with none it is empty, as on the VM.  Choosing a printer or typing an address fills Name and
 * enables Add, which runs lpadmin (driverless IPP Everywhere: `lpadmin -p NAME -E -v URI -m everywhere`); an error shows Apple's
 * "An error occurred while trying to add the selected device." text with the tool's message.
 * Not done: the Windows (SMB) browser has no data source (no SMB browsing, so it stays empty), the Use pop-up's driver list, "Secure IPP", LPD and
 * JetDirect protocol items (listed, not tested), fax and installable-options pages, the Wi-Fi join and walk-up dialogs, queue settings.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <cups/cups.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"
#import "SystemBundle.h"

static const char *kMenu =
"MENU \"Add Printer\"\n"
"  \"About Add Printer\"\n"
"  null\n"
"  \"Hide Add Printer\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Printer Proxy\" key=\"Q\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Window\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"Add Printer Help\" key=\"?\" mods=0\n";

static NSString *T(NSString *k) { return PearSystemString(@"AddPrinter", @"Localizable", k, k); }

@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end

static int DestCB(void *user, unsigned flags, cups_dest_t *dest) {
	NSMutableArray *a = (__bridge NSMutableArray *)user;
	if ((flags & CUPS_DEST_FLAGS_REMOVED) || !dest->name) return 1;
	const char *mm = cupsGetOption("printer-make-and-model", dest->num_options, dest->options), *uri = cupsGetOption("printer-uri-supported", dest->num_options, dest->options);
	if (!uri) uri = cupsGetOption("device-uri", dest->num_options, dest->options);
	@synchronized (a) { [a addObject: @{@"name": @(dest->name), @"kind": mm ? @(mm) : @"", @"uri": uri ? @(uri) : @""}]; }
	return 1;
}

@interface AppDelegate : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate>
@property NSWindow *win; @property NSView *content; @property NSArray *panels; @property NSMutableArray *found, *shown;
@property NSTableView *table; @property NSSearchField *search; @property NSTextField *name, *loc, *address, *queue; @property NSPopUpButton *proto, *use; @property NSButton *add; @property NSInteger tab;
@end
@implementation AppDelegate
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[@"Default", @"IP", @"Windows"]; }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[@"Default", @"IP", @"Windows"]; }
- (NSArray *)toolbarSelectableItemIdentifiers: (NSToolbar *)t { return @[@"Default", @"IP", @"Windows"]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = i; it.toolTip = i; it.target = self; it.action = @selector(pick:);
	it.image = [NSImage pearSymbol: [i isEqual: @"Default"] ? @"printer" : [i isEqual: @"IP"] ? @"globe" : @"printer.dotmatrix" accessibilityDescription: i]; return it;
}
- (void)pick: (NSToolbarItem *)s { [self showTab: [@[@"Default", @"IP", @"Windows"] indexOfObject: s.itemIdentifier]]; }
- (void)showTab: (NSInteger)i {
	self.tab = i; for (NSInteger k = 0; k < 3; k++) [self.panels[k] setHidden: k != i];
	self.win.toolbar.selectedItemIdentifier = @[@"Default", @"IP", @"Windows"][i]; [self refresh];
}
- (NSTextField *)label: (NSString *)s at: (NSRect)r in: (NSView *)v { NSTextField *l = [NSTextField labelWithString: s]; l.alignment = NSTextAlignmentRight; l.frame = r; [v addSubview: l]; return l; }
- (NSTextField *)field: (NSRect)r in: (NSView *)v { NSTextField *f = [NSTextField textFieldWithString: @""]; f.frame = r; f.delegate = (id)self; [v addSubview: f]; return f; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.shown.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r { return self.shown[r][c.identifier]; }
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	NSInteger r = self.table.selectedRow; if (r >= 0) self.name.stringValue = self.shown[r][@"name"]; [self refresh];
}
- (void)controlTextDidChange: (NSNotification *)n {
	if (n.object == self.search) {
		NSString *q = self.search.stringValue; NSArray *all; @synchronized (self.found) { all = [self.found copy]; }
		self.shown = [NSMutableArray array]; for (NSDictionary *d in all) if (!q.length || [d[@"name"] rangeOfString: q options: NSCaseInsensitiveSearch].location != NSNotFound) [self.shown addObject: d];
		[self.table reloadData];
	}
	if (n.object == self.address && self.address.stringValue.length) self.name.stringValue = self.address.stringValue;
	[self refresh];
}
- (NSString *)currentURI {
	if (self.tab == 0) { NSInteger r = self.table.selectedRow; return r >= 0 ? self.shown[r][@"uri"] : nil; }
	if (self.tab == 1 && self.address.stringValue.length) {
		NSString *scheme = @[@"ipp", @"lpd", @"socket"][MAX(0, MIN(2, self.proto.indexOfSelectedItem))]; NSString *q = self.queue.stringValue;
		if (self.proto.indexOfSelectedItem == 0 && !q.length) q = @"ipp/print";
		return [NSString stringWithFormat: @"%@://%@/%@", scheme, self.address.stringValue, q];
	}
	return nil;
}
- (void)refresh {
	BOOL on = [self currentURI] != nil; self.name.enabled = on; self.loc.enabled = on; self.add.enabled = on && self.name.stringValue.length;
}
- (void)doAdd: (id)s {
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/usr/sbin/lpadmin"];
	t.arguments = @[@"-p", self.name.stringValue, @"-E", @"-v", [self currentURI], @"-m", @"everywhere", @"-L", self.loc.stringValue ?: @""];
	NSPipe *p = [NSPipe pipe]; t.standardError = p; NSError *e = nil; NSString *msg = nil;
	if (![t launchAndReturnError: &e]) msg = e.localizedDescription; else { [t waitUntilExit]; if (t.terminationStatus) msg = [[NSString alloc] initWithData: [p.fileHandleForReading readDataToEndOfFile] encoding: NSUTF8StringEncoding]; }
	if (msg) { NSAlert *a = [NSAlert new]; a.messageText = [NSString stringWithFormat: T(@"An error occurred while trying to add the selected device.\n\n%@"), msg]; [a addButtonWithTitle: T(@"OK")]; [a beginSheetModalForWindow: self.win completionHandler: nil]; }
	else [self.win close];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(38, 72, 547, 424) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Add Printer"; w.releasedWhenClosed = NO; self.win = w; [w standardWindowButton: NSWindowMiniaturizeButton].enabled = NO;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"AddPrinter"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStylePreference;
	w.titleVisibility = NSWindowTitleVisible;
	NSView *c = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 547, 424)]; w.contentView = c; self.content = c;
	/* three panels share the geometry measured: 24,24 (relative to the content) 506 wide */
	NSView *p0 = [[FlippedView alloc] initWithFrame: c.bounds], *p1 = [[FlippedView alloc] initWithFrame: c.bounds], *p2 = [[FlippedView alloc] initWithFrame: c.bounds];
	self.panels = @[p0, p1, p2]; for (NSView *p in self.panels) [c addSubview: p];
	self.found = [NSMutableArray array]; self.shown = [NSMutableArray array];
	/* Default */
	self.search = [[NSSearchField alloc] initWithFrame: NSMakeRect(23, 20, 508, 26)]; self.search.placeholderString = T(@"Search"); self.search.delegate = self; [p0 addSubview: self.search];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(24, 52, 506, 180)]; sc.hasVerticalScroller = YES; sc.borderType = NSBezelBorder;
	NSTableView *tv = [[NSTableView alloc] initWithFrame: sc.bounds]; tv.usesAlternatingRowBackgroundColors = YES; tv.dataSource = self; tv.delegate = self;
	NSTableColumn *c1 = [[NSTableColumn alloc] initWithIdentifier: @"name"]; c1.title = @"Name"; c1.width = 335; NSTableColumn *c2 = [[NSTableColumn alloc] initWithIdentifier: @"kind"]; c2.title = @"Kind"; c2.width = 169;
	[tv addTableColumn: c1]; [tv addTableColumn: c2]; sc.documentView = tv; [p0 addSubview: sc]; self.table = tv;
	/* IP */
	[self label: @"Address:" at: NSMakeRect(15, 25, 57, 18) in: p1];
	self.address = [self field: NSMakeRect(78, 21, 413, 26) in: p1];
	NSTextField *hint = [NSTextField labelWithString: @"Enter host name or IP address."]; hint.font = [NSFont systemFontOfSize: 11]; hint.textColor = NSColor.secondaryLabelColor; hint.frame = NSMakeRect(78, 51, 413, 16); [p1 addSubview: hint];
	[self label: @"Protocol:" at: NSMakeRect(15, 76, 57, 18) in: p1];
	self.proto = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(78, 72, 413, 26) pullsDown: NO]; [self.proto addItemsWithTitles: @[@"Internet Printing Protocol - IPP", @"Line Printer Daemon - LPD", @"HP Jetdirect - Socket"]]; [p1 addSubview: self.proto];
	[self label: @"Queue:" at: NSMakeRect(15, 108, 57, 18) in: p1]; self.queue = [self field: NSMakeRect(78, 104, 413, 26) in: p1];
	/* Windows: an empty browser */
	NSBrowser *br = [[NSBrowser alloc] initWithFrame: NSMakeRect(23, 20, 508, 210)]; [p2 addSubview: br];
	/* the Name / Location / Use box, shared (outside the panels) */
	NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(24, 242, 506, 124)]; box.boxType = NSBoxCustom; box.borderWidth = 0; box.cornerRadius = 12; box.fillColor = NSColor.quaternaryLabelColor; box.titlePosition = NSNoTitle; [c addSubview: box];
	NSView *bc = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 506, 124)]; box.contentView = bc;
	[self label: @"Name:" at: NSMakeRect(17, 16, 58, 18) in: bc]; self.name = [self field: NSMakeRect(81, 12, 410, 26) in: bc];
	[self label: @"Location:" at: NSMakeRect(17, 48, 58, 18) in: bc]; self.loc = [self field: NSMakeRect(81, 44, 410, 26) in: bc];
	[self label: @"Use:" at: NSMakeRect(17, 78, 58, 18) in: bc]; self.use = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(82, 75, 408, 26) pullsDown: NO]; [bc addSubview: self.use];
	self.name.enabled = NO; self.loc.enabled = NO; self.use.enabled = NO;
	NSButton *help = [NSButton buttonWithTitle: @"" target: nil action: nil]; help.bezelStyle = NSBezelStyleHelpButton; help.frame = NSMakeRect(26, 384, 26, 22); [c addSubview: help];
	self.add = [NSButton buttonWithTitle: T(@"Add") target: self action: @selector(doAdd:)]; self.add.frame = NSMakeRect(461, 385, 74, 20); self.add.enabled = NO; [c addSubview: self.add];
	[self showTab: 0];
	[w makeKeyAndOrderFront: nil]; [w makeFirstResponder: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSMutableArray *found = self.found;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
		cupsEnumDests(CUPS_DEST_FLAGS_NONE, 5000, NULL, CUPS_PRINTER_DISCOVERED, CUPS_PRINTER_DISCOVERED, DestCB, (__bridge void *)found);
		dispatch_async(dispatch_get_main_queue(), ^{ @synchronized (found) { self.shown = [found mutableCopy]; } [self.table reloadData]; });
	});
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		app.mainMenu = MSBuild(kMenu, @"Add Printer", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
