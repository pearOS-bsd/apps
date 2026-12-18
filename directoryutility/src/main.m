/* Directory Utility (com.apple.DirectoryUtility) on the Mac's AppKit and OpenDirectory.  Window 809 x 637, toolbar Services / Search Policy /
 * Directory Editor, the lock and Apply bar: measured on the Mac VM (macOS 26.7.2, Directory Utility 7.0 / 464).  Services lists the two plug-ins the
 * original lists (Active Directory, LDAPv3); Search Policy reads the nodes of /Search and /Contacts; Directory Editor browses the records of a node
 * through OpenDirectory (ODNode / ODRecord), read only.  The lock asks Authorization Services for system.services.directory.configure with the original's prompt text; File > Connect... shows the "Authenticate" sheet and opens an OpenDirectory proxy session.
 * Written for pearOS (docs/development/apps/directoryutility.md). */
#import <Cocoa/Cocoa.h>
#import <OpenDirectory/OpenDirectory.h>
#import <Security/Authorization.h>
#import "../../common/SafeSymbol.h"
#import "../../common/QuickMenu.h"

@interface DUApp : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate>
@property (strong) NSWindow *win; @property (strong) NSView *pane; @property (strong) NSToolbar *tb;
@property (strong) NSButton *lock, *apply; @property (strong) NSTextField *lockText;
@property (strong) NSTableView *services, *domains, *records, *attrs; @property (strong) NSSegmentedControl *seg;
@property (strong) NSPopUpButton *types, *nodes; @property (strong) NSSearchField *search; @property (strong) NSTextField *count, *authText;
@property (strong) NSArray<NSString *> *domainList, *recordNames, *shownNames; @property (strong) NSDictionary *attrDict; @property (strong) ODNode *node; @property (copy) NSString *tab;
@property (assign) AuthorizationRef auth; @property (strong) NSPopUpButton *pathPopup; @property (strong) ODSession *session; @property (strong) NSWindow *connectSheet; @property (strong) NSTextField *addrField, *userField; @property (strong) NSSecureTextField *passField; @property (copy) NSString *connectedTo;
@end

@implementation DUApp
static NSArray *kTabs(void) { return @[ @"Services", @"Search Policy", @"Directory Editor" ]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Directory Utility", @[
		@[ @"File", @"Connect…|connect:|", @"Disconnect|disconnect:|", @"-", @"Close Window|performClose:|w", @"Close All|closeAll:|~w", @"Save Changes" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Clear|delete:|", @"Select All|selectAll:|a", @"-", @"Change Root Password…", @"Root User…" ] ], @"Directory Utility Help", self);
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 809, 637) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Directory Utility"; self.win.releasedWhenClosed = NO; self.win.toolbarStyle = NSWindowToolbarStylePreference;
	self.tb = [[NSToolbar alloc] initWithIdentifier: @"DUToolbar"]; self.tb.delegate = self; self.tb.displayMode = NSToolbarDisplayModeIconAndLabel; self.win.toolbar = self.tb; self.tb.selectedItemIdentifier = @"Services";
	NSView *root = self.win.contentView;
	self.lock = [NSButton buttonWithImage: [NSImage pearSymbol: @"lock.fill" accessibilityDescription: @"Lock"] target: self action: @selector(toggleLock:)]; self.lock.bordered = NO; self.lock.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightRegular]; self.lock.frame = NSMakeRect(30, 16, 28, 28); self.lock.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin; [root addSubview: self.lock];
	self.lockText = [NSTextField labelWithString: @"Click the lock to make changes."]; self.lockText.frame = NSMakeRect(66, 21, 300, 17); [root addSubview: self.lockText];
	NSButton *help = [NSButton buttonWithTitle: @"?" target: self action: @selector(showHelp:)]; help.bezelStyle = NSBezelStyleHelpButton; help.title = @""; help.frame = NSMakeRect(677, 17, 26, 26); help.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin; [root addSubview: help];
	self.apply = [NSButton buttonWithTitle: @"Apply" target: nil action: nil]; self.apply.frame = NSMakeRect(714, 15, 60, 28); self.apply.enabled = NO; self.apply.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin; [root addSubview: self.apply];
	self.pane = [[NSView alloc] initWithFrame: NSMakeRect(0, 60, 809, root.bounds.size.height - 60)]; self.pane.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [root addSubview: self.pane];
	[self show: @"Services"];
	NSRect sf = NSScreen.screens[0].frame; [self.win setFrame: NSMakeRect(162, NSMaxY(sf) - 88 - 637, 809, 637) display: YES]; [self.win makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSArray *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[ NSToolbarFlexibleSpaceItemIdentifier, @"Services", @"Search Policy", @"Directory Editor" ]; }
- (NSArray *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ NSToolbarFlexibleSpaceItemIdentifier, @"Services", @"Search Policy", @"Directory Editor", NSToolbarFlexibleSpaceItemIdentifier ]; }
- (NSArray *)toolbarSelectableItemIdentifiers: (NSToolbar *)t { return kTabs(); }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSString *)i willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.label = i; NSDictionary *sym = @{ @"Services": @"gearshape", @"Search Policy": @"doc.text.magnifyingglass", @"Directory Editor": @"map" };
	it.image = [NSImage pearSymbol: sym[i] accessibilityDescription: i]; it.target = self; it.action = @selector(pick:); return it;
}
- (void)pick: (NSToolbarItem *)s { [self show: s.itemIdentifier]; }
- (NSScrollView *)table: (NSTableView *)tv frame: (NSRect)f cols: (NSArray *)cols {
	for (NSArray *c in cols) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; col.resizingMask = NSTableColumnAutoresizingMask | NSTableColumnUserResizingMask; [tv addTableColumn: col]; }
	tv.dataSource = self; tv.delegate = self; tv.usesAlternatingRowBackgroundColors = YES; tv.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: f]; sv.documentView = tv; sv.hasVerticalScroller = YES; sv.borderType = NSBezelBorder; tv.focusRingType = NSFocusRingTypeNone; sv.focusRingType = NSFocusRingTypeNone; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; return sv;
}
- (void)show: (NSString *)tab {
	self.tab = tab; [self.pane.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; NSRect b = self.pane.bounds; self.tb.selectedItemIdentifier = tab;
	if ([tab isEqual: @"Services"]) {
		self.services = [NSTableView new]; [self.pane addSubview: [self table: self.services frame: NSMakeRect(36, 38, b.size.width - 72, b.size.height - 38 - 24) cols: @[ @[ @"service", @"Service", @(600) ] ]]];
		NSButton *pen = [NSButton buttonWithImage: [NSImage pearSymbol: @"pencil" accessibilityDescription: @"Edit"] target: nil action: nil]; pen.frame = NSMakeRect(36, 8, 25, 22); pen.enabled = NO; pen.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin; [self.pane addSubview: pen];
	} else if ([tab isEqual: @"Search Policy"]) {
		self.seg = [NSSegmentedControl segmentedControlWithLabels: @[ @"Authentication", @"Contacts" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(policyTab:)]; self.seg.selectedSegment = 0; self.seg.frame = NSMakeRect(b.size.width / 2 - 97, b.size.height - 34, 194, 24); self.seg.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin; [self.pane addSubview: self.seg];
		NSTextField *l = [NSTextField labelWithString: @"Search Path:"]; l.frame = NSMakeRect(b.size.width / 2 - 170, b.size.height - 70, 80, 17); l.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin | NSViewMaxXMargin; [self.pane addSubview: l];
		NSPopUpButton *pp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(b.size.width / 2 - 86, b.size.height - 75, 170, 26) pullsDown: NO]; [pp addItemsWithTitles: @[ @"Automatic", @"Local directory", @"Custom path" ]]; pp.enabled = self.auth != NULL; self.pathPopup = pp; pp.autoresizingMask = NSViewMinYMargin | NSViewMinXMargin | NSViewMaxXMargin; [self.pane addSubview: pp];
		self.domains = [NSTableView new]; [self.pane addSubview: [self table: self.domains frame: NSMakeRect(36, 40, b.size.width - 72, b.size.height - 130) cols: @[ @[ @"domain", @"Directory Domains", @(600) ] ]]]; [self loadDomains: @"/Search"];
	} else {
		NSTextField *l = [NSTextField labelWithString: @"Viewing"]; l.frame = NSMakeRect(8, b.size.height - 30, 50, 17); l.autoresizingMask = NSViewMinYMargin; [self.pane addSubview: l];
		self.types = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(56, b.size.height - 34, 165, 25) pullsDown: NO]; self.types.autoresizingMask = NSViewMinYMargin; self.types.target = self; self.types.action = @selector(reload:); [self.pane addSubview: self.types];
		NSTextField *in = [NSTextField labelWithString: @"in node"]; in.frame = NSMakeRect(226, b.size.height - 30, 50, 17); in.autoresizingMask = NSViewMinYMargin; [self.pane addSubview: in];
		self.nodes = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(276, b.size.height - 34, 205, 25) pullsDown: NO]; self.nodes.autoresizingMask = NSViewMinYMargin; self.nodes.target = self; self.nodes.action = @selector(reload:); [self.pane addSubview: self.nodes];
		self.authText = [NSTextField labelWithString: self.connectedTo ? [@"Connected to " stringByAppendingString: self.connectedTo] : @"Not authenticated"]; self.authText.frame = NSMakeRect(512, b.size.height - 30, 200, 17); self.authText.autoresizingMask = NSViewMinYMargin; [self.pane addSubview: self.authText];
		NSSplitView *sp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, b.size.width, b.size.height - 40)]; sp.vertical = YES; sp.dividerStyle = NSSplitViewDividerStyleThin; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [self.pane addSubview: sp];
		NSView *left = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 310, sp.bounds.size.height)]; self.search = [[NSSearchField alloc] initWithFrame: NSMakeRect(8, left.bounds.size.height - 34, 294, 24)]; self.search.autoresizingMask = NSViewMinYMargin | NSViewWidthSizable; self.search.delegate = self; [left addSubview: self.search];
		self.records = [NSTableView new]; self.records.headerView = nil; NSScrollView *rs = [self table: self.records frame: NSMakeRect(0, 28, 310, left.bounds.size.height - 40 - 28) cols: @[ @[ @"name", @"Name", @(300) ] ]]; rs.borderType = NSNoBorder; [left addSubview: rs];
		self.count = [NSTextField labelWithString: @"0 records"]; self.count.frame = NSMakeRect(60, 6, 200, 17); self.count.autoresizingMask = NSViewMaxYMargin; [left addSubview: self.count]; [sp addSubview: left];
		self.attrs = [NSTableView new]; NSScrollView *as = [self table: self.attrs frame: NSMakeRect(0, 0, 490, sp.bounds.size.height) cols: @[ @[ @"attr", @"Name", @(200) ], @[ @"value", @"Value", @(280) ] ]]; as.borderType = NSNoBorder; [sp addSubview: as]; [sp setPosition: 310 ofDividerAtIndex: 0];
		[self loadEditor];
	}
	[self.services reloadData];
}
- (void)loadDomains: (NSString *)path {
	ODNode *n = [ODNode nodeWithSession: (self.session ?: ODSession.defaultSession) name: path error: nil]; NSArray *sub = nil;
	if (n) { id v = [n subnodeNamesAndReturnError: nil]; sub = [v isKindOfClass: NSArray.class] ? v : nil; if (!sub) { id p = [n nodeDetailsForKeys: @[ kODAttributeTypeSearchPath ] error: nil][kODAttributeTypeSearchPath]; sub = [p isKindOfClass: NSArray.class] ? p : nil; } }
	self.domainList = sub ?: @[]; [self.domains reloadData];
}
- (void)policyTab: (NSSegmentedControl *)s { [self loadDomains: s.selectedSegment == 0 ? @"/Search" : @"/Contacts"]; }
- (void)loadEditor {
	NSArray *nn = [[ODNode nodeWithSession: (self.session ?: ODSession.defaultSession) name: @"/Local/Default" error: nil] ? @[ @"/Local/Default" ] : @[] arrayByAddingObjectsFromArray: @[ @"/Search", @"/Contacts" ]];
	[self.nodes removeAllItems]; [self.nodes addItemsWithTitles: nn];
	[self.types removeAllItems]; for (NSString *t in @[ @"Users", @"Groups", @"Computers", @"Computer Groups", @"Computer Lists", @"Config", @"Aliases", @"Mounts", @"Presets Users", @"Presets Groups", @"Presets Computers" ]) [self.types addItemWithTitle: t];
	[self reload: nil];
}
- (NSString *)typeConst { NSDictionary *m = @{ @"Users": kODRecordTypeUsers, @"Groups": kODRecordTypeGroups, @"Computers": kODRecordTypeComputers, @"Computer Groups": kODRecordTypeComputerGroups, @"Computer Lists": kODRecordTypeComputerLists, @"Config": @"dsRecTypeStandard:Config", @"Aliases": kODRecordTypeAliases, @"Mounts": kODRecordTypeMounts, @"Presets Users": kODRecordTypePresetUsers, @"Presets Groups": kODRecordTypePresetGroups, @"Presets Computers": kODRecordTypePresetComputers }; return m[self.types.titleOfSelectedItem]; }
- (void)reload: (id)s {
	self.node = [ODNode nodeWithSession: (self.session ?: ODSession.defaultSession) name: self.nodes.titleOfSelectedItem ?: @"/Local/Default" error: nil]; NSMutableArray *names = [NSMutableArray array];
	ODQuery *q = self.node ? [ODQuery queryWithNode: self.node forRecordTypes: [self typeConst] attribute: kODAttributeTypeRecordName matchType: kODMatchAny queryValues: nil returnAttributes: kODAttributeTypeStandardOnly maximumResults: 0 error: nil] : nil;
	for (ODRecord *r in [q resultsAllowingPartial: NO error: nil] ?: @[]) [names addObject: r.recordName]; [names sortUsingSelector: @selector(localizedCaseInsensitiveCompare:)];
	self.recordNames = names; [self filter]; self.attrDict = @{}; [self.attrs reloadData];
}
- (void)filter { NSString *f = self.search.stringValue; self.shownNames = f.length ? [self.recordNames filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"SELF CONTAINS[cd] %@", f]] : self.recordNames; self.count.stringValue = [NSString stringWithFormat: @"%lu records", (unsigned long)self.shownNames.count]; [self.records reloadData]; }
- (void)controlTextDidChange: (NSNotification *)n { [self filter]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t {
	if (t == self.services) return 2; if (t == self.domains) return self.domainList.count; if (t == self.records) return self.shownNames.count; return self.attrDict.count;
}
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if (t == self.services) return @[ @"Active Directory", @"LDAPv3" ][r]; if (t == self.domains) return self.domainList[r]; if (t == self.records) return self.shownNames[r];
	NSString *k = [self.attrDict.allKeys sortedArrayUsingSelector: @selector(compare:)][r]; if ([c.identifier isEqual: @"attr"]) return k; id v = self.attrDict[k]; return [v isKindOfClass: NSArray.class] ? [v componentsJoinedByString: @", "] : [v description];
}
- (void)tableView: (NSTableView *)t willDisplayCell: (id)cell forTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if ([cell isKindOfClass: NSTextFieldCell.class] && t != self.records && t != self.attrs) [cell setTextColor: (self.auth && t == self.services) ? NSColor.labelColor : NSColor.disabledControlTextColor];
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	if (n.object != self.records) return; NSInteger r = self.records.selectedRow; self.attrDict = @{};
	if (r >= 0) { ODRecord *rec = [self.node recordWithRecordType: [self typeConst] name: self.shownNames[r] attributes: nil error: nil]; self.attrDict = [rec recordDetailsForAttributes: nil error: nil] ?: @{}; }
	[self.attrs reloadData];
}
- (void)toggleLock: (id)s {
	if (self.auth) { AuthorizationFree(self.auth, kAuthorizationFlagDestroyRights); self.auth = NULL; }
	else {
		/* the lock's right and prompt as measured on the original: right system.services.directory.configure ("For making Directory Services changes."), SecurityAgent text below */
		AuthorizationItem it = { "system.services.directory.configure", 0, NULL, 0 }; AuthorizationRights rt = { 1, &it }; AuthorizationRef a = NULL; NSString *prompt = @"Directory Utility is trying to modify the Directory Services configuration."; AuthorizationItem pr = { kAuthorizationEnvironmentPrompt, strlen(prompt.UTF8String), (void *)prompt.UTF8String, 0 }; AuthorizationEnvironment env = { 1, &pr };
		if (AuthorizationCreate(NULL, kAuthorizationEmptyEnvironment, kAuthorizationFlagDefaults, &a) != errAuthorizationSuccess) return;
		if (AuthorizationCopyRights(a, &rt, &env, kAuthorizationFlagInteractionAllowed | kAuthorizationFlagExtendRights | kAuthorizationFlagPreAuthorize, NULL) != errAuthorizationSuccess) { AuthorizationFree(a, kAuthorizationFlagDefaults); return; }
		self.auth = a;
	}
	self.lock.image = [NSImage pearSymbol: self.auth ? @"lock.open.fill" : @"lock.fill" accessibilityDescription: @"Lock"]; self.lockText.stringValue = self.auth ? @"Click the lock to prevent further changes." : @"Click the lock to make changes."; self.pathPopup.enabled = self.auth != NULL; [self.services reloadData];
}
/* File > Connect...: the "Authenticate" sheet (Address, User Name, Password, Cancel, Connect, measured on the original); the connection is an OpenDirectory proxy session to that address */
- (void)connect: (id)s {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 445, 203) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; w.title = @"Authenticate"; NSView *c = w.contentView; self.connectSheet = w;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageNamed: NSImageNameNetwork]]; iv.frame = NSMakeRect(24, 90, 52, 52); [c addSubview: iv];
	int i = 0; for (NSString *t in @[ @"Address:", @"User Name:", @"Password:" ]) { NSTextField *l = [NSTextField labelWithString: t]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(80, 150 - 32 * i, 90, 17); [c addSubview: l]; i++; }
	self.addrField = [[NSTextField alloc] initWithFrame: NSMakeRect(178, 146, 248, 24)]; self.userField = [[NSTextField alloc] initWithFrame: NSMakeRect(178, 114, 248, 24)]; self.userField.stringValue = NSUserName(); self.passField = [[NSSecureTextField alloc] initWithFrame: NSMakeRect(178, 82, 248, 24)]; [c addSubview: self.addrField]; [c addSubview: self.userField]; [c addSubview: self.passField];
	NSButton *cn = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(connectCancel:)]; cn.frame = NSMakeRect(250, 24, 80, 28); [c addSubview: cn]; NSButton *ok = [NSButton buttonWithTitle: @"Connect" target: self action: @selector(connectGo:)]; ok.frame = NSMakeRect(340, 24, 86, 28); ok.keyEquivalent = @"\r"; [c addSubview: ok];
	[w center]; [NSApp runModalForWindow: w];
}
- (void)connectCancel: (id)s { [NSApp stopModal]; [self.connectSheet orderOut: nil]; }
- (void)connectGo: (id)s {
	NSString *addr = self.addrField.stringValue; if (!addr.length) return; NSError *e = nil;
	ODSession *se = [ODSession sessionWithOptions: @{ ODSessionProxyAddress: addr, ODSessionProxyUsername: self.userField.stringValue, ODSessionProxyPassword: self.passField.stringValue } error: &e];
	[self connectCancel: nil]; if (!se) { [NSApp presentError: e ?: [NSError errorWithDomain: NSPOSIXErrorDomain code: ECONNREFUSED userInfo: nil]]; return; }
	self.session = se; self.connectedTo = addr; if ([self.tab isEqual: @"Directory Editor"]) [self show: self.tab];
}
- (void)disconnect: (id)s { self.session = nil; self.connectedTo = nil; if ([self.tab isEqual: @"Directory Editor"]) [self show: self.tab]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m { if (m.action == @selector(disconnect:)) return self.session != nil; return YES; }
- (void)showHelp: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/directory-utility/welcome/mac"]]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {
			ODNode *n = [ODNode nodeWithSession: ODSession.defaultSession name: @"/Local/Default" error: nil]; printf("node %s\n", n ? "ok" : "none");
			ODQuery *q = [ODQuery queryWithNode: n forRecordTypes: kODRecordTypeUsers attribute: kODAttributeTypeRecordName matchType: kODMatchAny queryValues: nil returnAttributes: kODAttributeTypeStandardOnly maximumResults: 0 error: nil];
			printf("users %lu\n", (unsigned long)[q resultsAllowingPartial: NO error: nil].count); return n ? 0 : 1;
		}
		NSApplication *a = NSApplication.sharedApplication; DUApp *d = [DUApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
