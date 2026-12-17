/* Keychain Access (com.apple.keychainaccess): our version of the UI.  It lists the items of the keychains through the Security framework (SecItemCopyMatching with attributes only, so no
 * secret is read until "Show password" is ticked in an item's Get Info, where Security asks for the permission as it does for the original).  Keychains: login, Local Items, System, System Roots.
 * Categories: All Items, Passwords, Secure Notes, My Certificates, Keys, Certificates.  The secd side is a separate stream: nothing here talks to a daemon of our own.  See docs/development/apps/keychainaccess.md. */
#import <Cocoa/Cocoa.h>
#import <Security/Security.h>

#pragma mark - model

@interface KAItem : NSObject
@property (copy) NSString *name, *kind, *account, *where, *keychain, *comments;
@property (strong) NSDate *modified, *expires;
@property (assign) CFTypeRef ref;     /* SecKeychainItemRef / certificate / key (for the secret) */
@property (copy) NSDictionary *query;  /* what finds exactly this item again */
@property (assign) int category;       /* 1 passwords, 2 notes, 3 my certificates, 4 keys, 5 certificates */
@end
@implementation KAItem
@end

static NSArray *KeychainDefs(void) {   /* name, path (nil: the data protection keychain) */
	NSString *h = NSHomeDirectory();
	return @[ @[ @"login", [h stringByAppendingPathComponent: @"Library/Keychains/login.keychain-db"] ], @[ @"Local Items", @"" ],
		@[ @"System", @"/Library/Keychains/System.keychain" ], @[ @"System Roots", @"/System/Library/Keychains/SystemRootCertificates.keychain" ] ];
}
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
static NSDate *CertExpiry(SecCertificateRef c) {
	CFErrorRef e = NULL; CFDictionaryRef v = SecCertificateCopyValues(c, (__bridge CFArrayRef)@[ (__bridge id)kSecOIDX509V1ValidityNotAfter ], &e);
	if (!v) { if (e) CFRelease(e); return nil; }
	NSDictionary *d = (__bridge_transfer NSDictionary *)v; id n = d[(__bridge id)kSecOIDX509V1ValidityNotAfter][(__bridge id)kSecPropertyKeyValue];
	return [n isKindOfClass: [NSNumber class]] ? [NSDate dateWithTimeIntervalSinceReferenceDate: [n doubleValue]] : nil;
}
static void Collect(NSString *kcName, NSString *path, NSMutableArray *out) {
	NSMutableDictionary *base = [@{ (__bridge id)kSecReturnAttributes: @YES, (__bridge id)kSecReturnRef: @YES, (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitAll } mutableCopy];
	SecKeychainRef kc = NULL;
	if (path.length) {
		if ([[NSFileManager defaultManager] fileExistsAtPath: path] && SecKeychainOpen(path.fileSystemRepresentation, &kc) == errSecSuccess && kc) base[(__bridge id)kSecMatchSearchList] = @[ (__bridge id)kc ];
		else return;
	} else base[(__bridge id)kSecUseDataProtectionKeychain] = @YES;
	for (id cls in @[ (__bridge id)kSecClassGenericPassword, (__bridge id)kSecClassInternetPassword, (__bridge id)kSecClassCertificate, (__bridge id)kSecClassKey, (__bridge id)kSecClassIdentity ]) {
		NSMutableDictionary *q = [base mutableCopy]; q[(__bridge id)kSecClass] = cls; CFTypeRef res = NULL;
		if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &res) != errSecSuccess || !res) continue;
		for (NSDictionary *a in (__bridge_transfer NSArray *)res) {
			KAItem *it = [KAItem new]; it.keychain = kcName; it.modified = a[(__bridge id)kSecAttrModificationDate]; it.name = a[(__bridge id)kSecAttrLabel] ?: @"";
			it.account = a[(__bridge id)kSecAttrAccount]; it.comments = a[(__bridge id)kSecAttrComment]; it.ref = (__bridge_retained CFTypeRef)a[(__bridge id)kSecValueRef];
			if (cls == (__bridge id)kSecClassGenericPassword) {
				BOOL note = [a[(__bridge id)kSecAttrType] isEqual: @(0x6e6f7465)] || [a[(__bridge id)kSecAttrService] isEqual: @"Secure Note"] ;
				it.category = note ? 2 : 1; it.kind = note ? @"secure note" : @"application password"; it.where = a[(__bridge id)kSecAttrService]; if (note) it.where = nil;
			} else if (cls == (__bridge id)kSecClassInternetPassword) {
				it.category = 1; NSString *proto = a[(__bridge id)kSecAttrProtocol] ? [NSString stringWithFormat: @"%@", a[(__bridge id)kSecAttrProtocol]] : @"";
				it.kind = [a[(__bridge id)kSecAttrAuthenticationType] isEqual: (__bridge id)kSecAttrAuthenticationTypeHTMLForm] ? @"web form password" : @"Internet password";
				NSString *srv = a[(__bridge id)kSecAttrServer] ?: @""; NSString *sch = [proto isEqual: (__bridge id)kSecAttrProtocolHTTPS] ? @"https" : @"http"; it.where = [NSString stringWithFormat: @"%@://%@%@", sch, srv, a[(__bridge id)kSecAttrPath] ?: @""];
			} else if (cls == (__bridge id)kSecClassCertificate || cls == (__bridge id)kSecClassIdentity) {
				it.kind = @"certificate"; it.category = cls == (__bridge id)kSecClassIdentity ? 3 : 5;
				SecCertificateRef c = NULL; if (cls == (__bridge id)kSecClassIdentity && it.ref) SecIdentityCopyCertificate((SecIdentityRef)it.ref, &c); else if (it.ref) c = (SecCertificateRef)CFRetain(it.ref);
				if (c) { CFStringRef s = SecCertificateCopySubjectSummary(c); if (!it.name.length && s) it.name = (__bridge NSString *)s; if (s) CFRelease(s); it.expires = CertExpiry(c); CFRelease(c); }
			} else if (cls == (__bridge id)kSecClassKey) {
				it.category = 4; NSNumber *kc2 = a[(__bridge id)kSecAttrKeyClass]; it.kind = [kc2 isEqual: (__bridge id)kSecAttrKeyClassPublic] || [[kc2 description] isEqual: [(__bridge id)kSecAttrKeyClassPublic description]] ? @"public key" : [[kc2 description] isEqual: [(__bridge id)kSecAttrKeyClassPrivate description]] ? @"private key" : @"key";
			}
			if (cls != (__bridge id)kSecClassCertificate && cls != (__bridge id)kSecClassIdentity && !it.name.length) it.name = a[(__bridge id)kSecAttrService] ?: a[(__bridge id)kSecAttrServer] ?: @"<unnamed>";
			[out addObject: it];
		}
	}
	if (kc) CFRelease(kc);
}
#pragma clang diagnostic pop

#pragma mark - app

@interface KAApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSearchFieldDelegate>
@property (strong) NSWindow *win;
@property (strong) NSOutlineView *side;
@property (strong) NSTableView *table;
@property (strong) NSTextField *previewName, *previewKind, *previewInfo;
@property (strong) NSSearchField *search;
@property (assign) NSInteger cat;                /* category row of the original's check boxes above the table: 0 All Items ... 5 Certificates */
@property (strong) NSArray<NSButton *> *catButtons;
@property (strong) NSMutableArray<KAItem *> *all;
@property (strong) NSArray<KAItem *> *shown;
@property (strong) NSArray *sideItems;          /* section strings and @[kind, title, payload] */
@end

static NSString *DateStr(NSDate *d) { if (!d) return @"--"; NSDateFormatter *f = [NSDateFormatter new]; f.dateStyle = NSDateFormatterMediumStyle; f.timeStyle = NSDateFormatterMediumStyle; return [f stringFromDate: d]; }

@implementation KAApp
- (void)reload {
	self.all = [NSMutableArray array];
	for (NSArray *k in KeychainDefs()) Collect(k[0], k[1], self.all);
	[self refilter];
}
- (void)refilter {
	NSInteger r = self.side.selectedRow; NSArray *sel = r >= 0 ? [self.side itemAtRow: r] : nil;
	NSString *q = self.search.stringValue.lowercaseString; NSMutableArray *a = [NSMutableArray array];
	for (KAItem *it in self.all) {
		if (sel && [sel[0] isEqual: @"kc"] && ![it.keychain isEqual: sel[1]]) continue;
		if (self.cat && it.category != self.cat) continue;
		if (q.length && ![[it.name lowercaseString] containsString: q] && ![[it.kind lowercaseString] containsString: q] && ![[it.account lowercaseString] containsString: q]) continue;
		[a addObject: it];
	}
	[a sortUsingComparator: ^NSComparisonResult(KAItem *x, KAItem *y) { return [x.name localizedCaseInsensitiveCompare: y.name]; }];
	self.shown = a; [self.table reloadData]; if (a.count && self.table.selectedRow < 0) [self.table selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self updatePreview];     /* the original opens with the first item chosen and its summary shown */
}
#pragma mark sidebar: keychains on top, categories below, like the original
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { return !item ? self.sideItems.count : 0; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { return self.sideItems[i]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return NO; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (id)item { return [item[0] isEqual: @"hdr"]; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)item { return ![item[0] isEqual: @"hdr"]; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	BOOL hdr = [item[0] isEqual: @"hdr"]; NSTableCellView *cell = [NSTableCellView new]; NSTextField *t = [NSTextField labelWithString: item[1]];
	t.font = hdr ? [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold] : [NSFont systemFontOfSize: 13]; if (hdr) t.textColor = NSColor.secondaryLabelColor;
	t.translatesAutoresizingMaskIntoConstraints = NO; [cell addSubview: t]; cell.textField = t;
	[NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: cell.leadingAnchor constant: 2], [t.trailingAnchor constraintEqualToAnchor: cell.trailingAnchor], [t.centerYAnchor constraintEqualToAnchor: cell.centerYAnchor] ]];
	return cell;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { [self refilter]; }
#pragma mark table
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)self.shown.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	KAItem *it = self.shown[r]; NSString *id_ = c.identifier; NSString *s = [id_ isEqual: @"name"] ? it.name : [id_ isEqual: @"kind"] ? it.kind : [id_ isEqual: @"mod"] ? DateStr(it.modified) : [id_ isEqual: @"exp"] ? DateStr(it.expires) : it.keychain;
	NSTextField *f = [NSTextField labelWithString: s ?: @""]; f.lineBreakMode = NSLineBreakByTruncatingTail; f.font = [NSFont systemFontOfSize: 12]; return f;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { [self updatePreview]; }
- (KAItem *)selected { NSInteger r = self.table.selectedRow; return r >= 0 && r < (NSInteger)self.shown.count ? self.shown[r] : nil; }
- (void)updatePreview {
	KAItem *it = self.selected;
	self.previewName.stringValue = it ? it.name : @""; self.previewKind.stringValue = it ? [NSString stringWithFormat: @"Kind: %@", it.kind] : @"";
	NSMutableArray *l = [NSMutableArray array]; if (it.account.length) [l addObject: [@"Account: " stringByAppendingString: it.account]]; if (it.where.length) [l addObject: [@"Where: " stringByAppendingString: it.where]]; if (it.modified) [l addObject: [@"Modified: " stringByAppendingString: DateStr(it.modified)]]; if (it.expires) [l addObject: [@"Expires: " stringByAppendingString: DateStr(it.expires)]];
	self.previewInfo.stringValue = [l componentsJoinedByString: @"\n"];
}
- (void)controlTextDidChange: (NSNotification *)n { [self refilter]; }
#pragma mark actions
- (void)getInfo: (id)s {
	KAItem *it = self.selected; if (!it) return;
	NSAlert *a = [NSAlert new]; a.messageText = it.name; a.informativeText = self.previewInfo.stringValue;
	NSButton *show = [NSButton checkboxWithTitle: @"Show password" target: self action: @selector(toggleSecret:)]; show.identifier = @"show"; show.enabled = it.category == 1 || it.category == 2;
	NSTextField *secret = [NSTextField labelWithString: @""]; secret.identifier = @"secret"; secret.selectable = YES;
	NSStackView *st = [NSStackView stackViewWithViews: @[ show, secret ]]; st.orientation = NSUserInterfaceLayoutOrientationVertical; st.alignment = NSLayoutAttributeLeading; st.frame = NSMakeRect(0, 0, 280, 44); a.accessoryView = st;
	[a addButtonWithTitle: @"Done"]; [a beginSheetModalForWindow: self.win completionHandler: nil];
}
- (void)toggleSecret: (NSButton *)b {
	KAItem *it = self.selected; NSTextField *secret = nil; for (NSView *v in b.superview.subviews) if ([v.identifier isEqual: @"secret"]) secret = (NSTextField *)v;
	if (b.state != NSControlStateValueOn || !it.ref) { secret.stringValue = @""; return; }
	NSDictionary *q = @{ (__bridge id)kSecValueRef: (__bridge id)it.ref, (__bridge id)kSecReturnData: @YES, (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne };
	CFTypeRef d = NULL; OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)q, &d);          /* Security asks the user here */
	if (st == errSecSuccess && d) { secret.stringValue = [[NSString alloc] initWithData: (__bridge_transfer NSData *)d encoding: NSUTF8StringEncoding] ?: @"(binary)"; } else { secret.stringValue = @"(not allowed)"; b.state = NSControlStateValueOff; }
}
- (void)lockKeychain: (id)s { NSInteger r = self.side.selectedRow; NSArray *sel = r >= 0 ? [self.side itemAtRow: r] : nil; if (![sel[0] isEqual: @"kc"]) return;
	for (NSArray *k in KeychainDefs()) if ([k[0] isEqual: sel[1]] && [k[1] length]) { SecKeychainRef kc = NULL; if (SecKeychainOpen([k[1] fileSystemRepresentation], &kc) == errSecSuccess && kc) { SecKeychainLock(kc); CFRelease(kc); } } }
- (void)pickCategory: (NSButton *)b { self.cat = b.tag; for (NSButton *o in self.catButtons) { o.state = o == b ? NSControlStateValueOn : NSControlStateValueOff; o.layer.backgroundColor = (o == b ? [NSColor colorWithWhite: 0.5 alpha: 0.25] : NSColor.clearColor).CGColor; } [self refilter]; }
- (void)lockAll: (id)s { SecKeychainLockAll(); }
- (void)refresh: (id)s { [self reload]; }
- (void)notAvailable: (id)s {}
- (BOOL)validateMenuItem: (NSMenuItem *)m { if (m.action == @selector(getInfo:)) return self.selected != nil; if (m.action == @selector(notAvailable:)) return NO; return YES; }
#pragma mark start
typedef struct { const char *title, *key; int flags; const char *sel; } MI;
static NSMenu *Sub(NSMenu *bar, NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
static void Items(NSMenu *m, const MI *a, int n) {
	for (int i = 0; i < n; i++) {
		if (!a[i].title) { [m addItem: NSMenuItem.separatorItem]; continue; }
		NSMenuItem *it = [m addItemWithTitle: @(a[i].title) action: a[i].sel ? NSSelectorFromString(@(a[i].sel)) : nil keyEquivalent: @(a[i].key)];
		NSUInteger f = NSEventModifierFlagCommand; if (a[i].flags & 1) f |= NSEventModifierFlagShift; if (a[i].flags & 2) f |= NSEventModifierFlagOption; if (a[i].flags & 4) f |= NSEventModifierFlagControl;
		it.keyEquivalentModifierMask = a[i].key[0] ? f : 0;
	}
}
static NSMenu *Stub(NSMenu *m, NSString *t, NSArray *items) { NSMenu *s = Sub(m, t); for (NSString *i in items) { if ([i isEqual: @"-"]) [s addItem: NSMenuItem.separatorItem]; else [s addItemWithTitle: i action: nil keyEquivalent: @""].enabled = NO; } return s; }
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	NSMenu *app = Sub(bar, @"Keychain Access"), *file = Sub(bar, @"File"), *edit = Sub(bar, @"Edit"), *view = Sub(bar, @"View"), *win = Sub(bar, @"Window"), *help = Sub(bar, @"Help");
	{ MI a[] = { { "About Keychain Access", "", 0, "orderFrontStandardAboutPanel:" }, { 0 }, { "Settings\u2026", ",", 0, "notAvailable:" }, { 0 } }; Items(app, a, 4); }
	Stub(app, @"Certificate Assistant", @[ @"Open\u2026", @"Create a Certificate\u2026", @"Create a Certificate Authority\u2026", @"Create a Certificate For Someone Else as a Certificate Authority...", @"Request a Certificate From a Certificate Authority\u2026", @"Set the default Certificate Authority...", @"Evaluate a Certificate\u2026" ]);
	{ MI a[] = { { "Ticket Viewer", "k", 2, "notAvailable:" }, { 0 } }; Items(app, a, 2); }
	NSApp.servicesMenu = Sub(app, @"Services");
	{ MI a[] = { { 0 }, { "Hide Keychain Access", "h", 0, "hide:" }, { "Hide Others", "h", 2, "hideOtherApplications:" }, { "Show All", "", 0, "unhideAllApplications:" }, { 0 }, { "Quit Keychain Access", "q", 0, "terminate:" } }; Items(app, a, 6); }
	{ MI a[] = { { "New Password Item\u2026", "n", 0, "notAvailable:" }, { "New Keychain\u2026", "n", 2, "notAvailable:" }, { "New Identity Preference\u2026", "", 0, "notAvailable:" }, { 0 }, { "Import Items\u2026", "i", 1, "notAvailable:" }, { "Export Items\u2026", "e", 1, "notAvailable:" },
		{ 0 }, { "Add Keychain...", "a", 1, "notAvailable:" }, { "Delete Keychain", "", 0, "notAvailable:" }, { 0 }, { "Close", "w", 0, "performClose:" }, { "Close All", "w", 2, "closeAll:" }, { 0 }, { "Go There", "", 0, "notAvailable:" }, { "Get Info", "i", 0, "getInfo:" }, { 0 }, { "Lock \u201cKeychain\u201d", "l", 0, "lockKeychain:" } }; Items(file, a, 17); }
	{ MI a[] = { { "Undo", "z", 0, "undo:" }, { "Redo", "z", 1, "redo:" }, { 0 }, { "Cut", "x", 0, "cut:" }, { "Copy", "c", 0, "copy:" }, { "Copy Password to Clipboard", "c", 1, "notAvailable:" }, { "Paste", "v", 0, "paste:" }, { "Delete", "", 0, "delete:" }, { "Select All", "a", 0, "selectAll:" }, { 0 },
		{ "\u201cKeychain\u201d Settings\u2026", "", 0, "notAvailable:" }, { "Change \u201cKeychain\u201d Password\u2026", "", 0, "notAvailable:" }, { 0 } }; Items(edit, a, 13); }
	{ MI a[] = { { "Find", "f", 2, "notAvailable:" }, { 0 } }; Items(edit, a, 2); }                       /* the original's Edit menu has this one Find item (option-command-F) */
	Stub(edit, @"AutoFill", @[ @"Contact\u2026", @"Passwords\u2026", @"Credit Card\u2026" ]);
	{ MI a[] = { { "Start Dictation\u2026", "", 0, "notAvailable:" }, { "Emoji & Symbols", "", 0, "orderFrontCharacterPalette:" } }; Items(edit, a, 2); }
	Stub(view, @"Sort By", @[ @"Name", @"Kind", @"Date Modified", @"Expires", @"Keychain" ]);
	{ MI a[] = { { 0 }, { "Show Expired Certificates", "", 0, "notAvailable:" }, { 0 }, { "Hide Summary", "", 0, "notAvailable:" }, { "Show Invisible Items", "", 0, "notAvailable:" }, { 0 }, { "Show Sidebar", "s", 4, "toggleSidebar:" }, { "Enter Full Screen", "f", 4, "toggleFullScreen:" } }; Items(view, a, 8); }
	{ MI a[] = { { "Minimize", "m", 0, "performMiniaturize:" }, { "Minimize All", "m", 2, "miniaturizeAll:" }, { "Zoom", "", 0, "performZoom:" }, { "Zoom All", "", 0, "zoomAll:" }, { 0 }, { "Bring All to Front", "", 0, "arrangeInFront:" } }; Items(win, a, 6); }
	NSApp.windowsMenu = win; NSApp.helpMenu = help;
	{ MI a[] = { { "Keychain Access Help", "", 0, "showHelp:" } }; Items(help, a, 1); }
}
- (void)closeAll: (id)s { for (NSWindow *w in NSApp.windows) [w performClose: nil]; }
- (void)zoomAll: (id)s { for (NSWindow *w in NSApp.windows) [w performZoom: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	/* the original (macOS 26.7.2, read on the Mac VM 2026-12-17): window 877 x 533 at 0,140; sidebar of the four keychains only (148 points wide); the categories are
	 * six check boxes in a row above the summary box and the table; the toolbar has the title, Add Item, Info and a 327 point search field */
	self.sideItems = @[ @[ @"hdr", @"Default Keychains" ], @[ @"kc", @"login" ], @[ @"kc", @"Local Items" ], @[ @"hdr", @"System Keychains" ], @[ @"kc", @"System" ], @[ @"kc", @"System Roots" ] ];
	[self buildMenus];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 877, 533) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Keychain Access"; self.win.minSize = NSMakeSize(600, 360); self.win.releasedWhenClosed = NO; 
	NSSplitViewController *sv = [NSSplitViewController new];
	NSScrollView *sc = [NSScrollView new]; self.side = [NSOutlineView new]; self.side.headerView = nil; self.side.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; [self.side addTableColumn: c]; self.side.outlineTableColumn = c; self.side.dataSource = self; self.side.delegate = self; sc.documentView = self.side;
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sc;
	self.previewName = [NSTextField labelWithString: @""]; self.previewName.font = [NSFont systemFontOfSize: 14 weight: NSFontWeightBold];
	self.previewKind = [NSTextField labelWithString: @""]; self.previewKind.textColor = NSColor.secondaryLabelColor;
	self.previewInfo = [NSTextField labelWithString: @""]; self.previewInfo.textColor = NSColor.secondaryLabelColor; self.previewInfo.font = [NSFont systemFontOfSize: 11];
	NSStackView *pv = [NSStackView stackViewWithViews: @[ self.previewName, self.previewKind, self.previewInfo ]]; pv.orientation = NSUserInterfaceLayoutOrientationVertical; pv.alignment = NSLayoutAttributeLeading; pv.spacing = 2; pv.edgeInsets = NSEdgeInsetsMake(10, 14, 10, 14);
	self.table = [NSTableView new]; self.table.dataSource = self; self.table.delegate = self; self.table.usesAlternatingRowBackgroundColors = YES; self.table.rowHeight = 18; self.table.allowsMultipleSelection = NO;
	for (NSArray *col in @[ @[ @"name", @"Name", @226 ], @[ @"kind", @"Kind", @123 ], @[ @"mod", @"Date Modified", @151 ], @[ @"exp", @"Expires", @151 ], @[ @"kc", @"Keychain", @89 ] ]) {
		NSTableColumn *tc = [[NSTableColumn alloc] initWithIdentifier: col[0]]; tc.title = col[1]; tc.width = [col[2] doubleValue]; tc.minWidth = 60; [self.table addTableColumn: tc]; }
	self.table.target = self; self.table.doubleAction = @selector(getInfo:);
	NSScrollView *ts = [NSScrollView new]; ts.documentView = self.table; ts.hasVerticalScroller = YES;
	NSMutableArray<NSButton *> *cb = [NSMutableArray array];
	for (NSString *t in @[ @"All Items", @"Passwords", @"Secure Notes", @"My Certificates", @"Keys", @"Certificates" ]) { NSButton *b = [NSButton buttonWithTitle: t target: self action: @selector(pickCategory:)]; [b setButtonType: NSButtonTypePushOnPushOff]; b.bordered = NO; b.font = [NSFont systemFontOfSize: 12]; b.wantsLayer = YES; b.layer.cornerRadius = 6; [b.widthAnchor constraintEqualToConstant: ceil(b.intrinsicContentSize.width) + 20].active = YES; [b.heightAnchor constraintEqualToConstant: 24].active = YES; b.tag = (NSInteger)cb.count; b.state = cb.count == 0 ? NSControlStateValueOn : NSControlStateValueOff;
		b.layer.backgroundColor = (cb.count == 0 ? [NSColor colorWithWhite: 0.5 alpha: 0.25] : NSColor.clearColor).CGColor; [cb addObject: b]; }      /* the original: plain text with a grey pill behind the chosen one */
	self.catButtons = cb; NSStackView *bar = [NSStackView stackViewWithViews: cb]; bar.orientation = NSUserInterfaceLayoutOrientationHorizontal; bar.spacing = 1; bar.edgeInsets = NSEdgeInsetsMake(6, 8, 6, 8); bar.distribution = NSStackViewDistributionGravityAreas;
	NSStackView *right = [NSStackView stackViewWithViews: @[ bar, pv, ts ]]; right.orientation = NSUserInterfaceLayoutOrientationVertical; right.spacing = 0; right.distribution = NSStackViewDistributionFill; right.alignment = NSLayoutAttributeLeading; right.edgeInsets = NSEdgeInsetsMake(52, 0, 0, 0);   /* below the 52 point toolbar: the category row starts at y 192 of the window as in the original */
	[bar.widthAnchor constraintEqualToAnchor: right.widthAnchor].active = YES; [bar.heightAnchor constraintEqualToConstant: 36].active = YES; [pv.heightAnchor constraintEqualToConstant: 106].active = YES;
	[pv.widthAnchor constraintEqualToAnchor: right.widthAnchor].active = YES; [ts.widthAnchor constraintEqualToAnchor: right.widthAnchor].active = YES;
	NSViewController *detVC = [NSViewController new]; detVC.view = right;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 140; si.maximumThickness = 300; si.preferredThicknessFraction = 148.0 / 877.0;
	[sv addSplitViewItem: si]; [sv addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: detVC]];
	self.win.contentViewController = sv; [self.win setContentSize: NSMakeSize(877, 533)]; [self.win setFrameOrigin: NSMakePoint(0, NSScreen.screens.firstObject.frame.size.height - 140 - 533)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"KeychainAccessToolbar"]; tb.delegate = (id)self; tb.displayMode = NSToolbarDisplayModeIconOnly; self.win.toolbar = tb;
	[self.side reloadData]; [self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO];
	[self reload]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[ @"add", @"info", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"add", @"info", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)ident willBeInsertedIntoToolbar: (BOOL)flag {
	if ([ident isEqual: @"search"]) { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; self.search = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 327, 24)]; [self.search.widthAnchor constraintEqualToConstant: 327].active = YES; self.search.delegate = self; self.search.placeholderString = @"Search"; it.view = self.search; it.label = @"Search"; return it; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; NSDictionary *sym = @{ @"lock": @"lock", @"add": @"square.and.pencil", @"info": @"info.circle" };
	it.label = @{ @"lock": @"Lock", @"add": @"Add Item", @"info": @"Info" }[ident]; it.toolTip = ident; it.target = self; it.action = @{ @"lock": @"lockKeychain:", @"add": @"notAvailable:", @"info": @"getInfo:" }[ident] ? NSSelectorFromString(@{ @"lock": @"lockKeychain:", @"add": @"notAvailable:", @"info": @"getInfo:" }[ident]) : nil;
	if (@available(macOS 11.0, *)) it.image = [NSImage imageWithSystemSymbolName: sym[ident] accessibilityDescription: ident]; return it;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {     /* CI: the Security queries run (attributes only, no secret is read) */
			NSMutableArray *a = [NSMutableArray array]; for (NSArray *k in KeychainDefs()) Collect(k[0], k[1], a);
			printf("items: %lu\n", (unsigned long)a.count); return 0;
		}
		NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyRegular;
		KAApp *d = [KAApp new]; a.delegate = d; [a run];
	}
	return 0;
}
