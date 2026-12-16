/* Ticket Viewer (com.apple.Ticket-Viewer) as a program on the Mac's AppKit: the list of Kerberos identities with their tickets and the toolbar
 * (Add Identity, Remove Identity, Set as Default, Change Password).  The credential caches are read with klist(1) and changed with kinit(1), kdestroy(1)
 * and kpasswd(1) (MIT Kerberos command line tools, present on macOS).  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>

@interface TVIdentity : NSObject
@property (copy) NSString *principal, *cache, *expires; @property BOOL isDefault;
@end
@implementation TVIdentity @end

static NSString *Run(NSString *tool, NSArray *args, int *status) {
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: tool]; t.arguments = args; NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = p;
	NSError *e = nil; if (![t launchAndReturnError: &e]) { if (status) *status = -1; return @""; }
	NSData *d = [p.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit]; if (status) *status = t.terminationStatus; return [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] ?: @"";
}

@interface TVController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSToolbarItemValidation>
@property (strong) NSWindow *window; @property (strong) NSTableView *table; @property (strong) NSArray<TVIdentity *> *ids;
@end

@implementation TVController
- (void)reload {
	NSMutableArray *r = [NSMutableArray array]; int st = 0; NSString *out = Run(@"/usr/bin/klist", @[ @"-A" ], &st);
	TVIdentity *cur = nil; for (NSString *line in [out componentsSeparatedByString: @"\n"]) {
		if ([line hasPrefix: @"Credentials cache:"]) { cur = [TVIdentity new]; cur.cache = [[line substringFromIndex: 18] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; [r addObject: cur]; }
		else if ([line hasPrefix: @"Principal:"] && cur) cur.principal = [[line substringFromIndex: 10] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
		else if (cur && !cur.expires && line.length > 40 && [line rangeOfString: @"krbtgt/"].location != NSNotFound) { NSArray *parts = [line componentsSeparatedByString: @"  "]; NSMutableArray *nz = [NSMutableArray array]; for (NSString *x in parts) if (x.length) [nz addObject: x]; if (nz.count >= 2) cur.expires = nz[1]; }
	}
	for (TVIdentity *i in r) if (!i.principal) i.principal = i.cache; if (r.count) ((TVIdentity *)r.firstObject).isDefault = YES;
	self.ids = r; [self.table reloadData]; [self.window.toolbar validateVisibleItems];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(343, 184, 674, 301) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Ticket Viewer"; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(420, 250); [w setFrameAutosaveName: @"Ticket Viewer Window"]; self.window = w;
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 674, 300)]; sc.hasVerticalScroller = YES; sc.autohidesScrollers = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sc.borderType = NSNoBorder;
	NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.headerView = nil; t.usesAlternatingRowBackgroundColors = YES; t.rowHeight = 46; t.dataSource = self; t.delegate = self; t.style = NSTableViewStyleFullWidth; t.gridStyleMask = NSTableViewGridNone;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; c.resizingMask = NSTableColumnAutoresizingMask; [t addTableColumn: c]; [t sizeLastColumnToFit]; sc.documentView = t; self.table = t; w.contentView = sc;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"TVToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; w.toolbar = tb; w.toolbarStyle = NSWindowToolbarStylePreference;
	[self reload]; [w makeKeyAndOrderFront: nil];
}
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.ids.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	TVIdentity *i = self.ids[r]; NSTableCellView *v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 600, 46)];
	NSTextField *a = [NSTextField labelWithString: i.principal]; a.font = [NSFont systemFontOfSize: 13 weight: i.isDefault ? NSFontWeightSemibold : NSFontWeightRegular]; a.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: a];
	NSTextField *b = [NSTextField labelWithString: i.expires ? [@"Expires: " stringByAppendingString: i.expires] : @"No tickets"]; b.font = [NSFont systemFontOfSize: 11]; b.textColor = NSColor.secondaryLabelColor; b.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: b];
	[NSLayoutConstraint activateConstraints: @[ [a.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 16], [a.topAnchor constraintEqualToAnchor: v.topAnchor constant: 7], [b.leadingAnchor constraintEqualToAnchor: a.leadingAnchor], [b.topAnchor constraintEqualToAnchor: a.bottomAnchor constant: 2] ]]; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { [self.window.toolbar validateVisibleItems]; }
- (TVIdentity *)selected { NSInteger r = self.table.selectedRow; return r >= 0 && r < (NSInteger)self.ids.count ? self.ids[r] : nil; }
- (NSString *)ask: (NSString *)msg secure: (BOOL)secure {
	NSAlert *a = [NSAlert new]; a.messageText = msg; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; NSTextField *f = secure ? [[NSSecureTextField alloc] initWithFrame: NSMakeRect(0, 0, 260, 24)] : [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 260, 24)]; a.accessoryView = f; a.window.initialFirstResponder = f;
	return [a runModal] == NSAlertFirstButtonReturn ? f.stringValue : nil;
}
- (void)addIdentity: (id)s { NSString *p = [self ask: @"Enter the principal of the new identity (name@REALM):" secure: NO]; if (!p.length) return; NSString *pw = [self ask: [NSString stringWithFormat: @"Password for %@:", p] secure: YES]; if (!pw) return;
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/kinit"]; t.arguments = @[ @"--password-file=STDIN", p ]; NSPipe *in = [NSPipe pipe]; t.standardInput = in; t.standardOutput = [NSPipe pipe]; t.standardError = [NSPipe pipe];
	if ([t launchAndReturnError: nil]) { [in.fileHandleForWriting writeData: [pw dataUsingEncoding: NSUTF8StringEncoding]]; [in.fileHandleForWriting closeFile]; [t waitUntilExit]; if (t.terminationStatus) { NSAlert *a = [NSAlert new]; a.messageText = @"The identity could not be added."; a.informativeText = @"Check the principal and the password."; [a runModal]; } }
	[self reload]; }
- (void)removeIdentity: (id)s { TVIdentity *i = [self selected]; if (!i) return; int st; Run(@"/usr/bin/kdestroy", @[ @"-c", i.cache ], &st); [self reload]; }
- (void)setDefault: (id)s { TVIdentity *i = [self selected]; if (!i) return; int st; Run(@"/usr/bin/kswitch", @[ @"-c", i.cache ], &st); [self reload]; }
- (void)changePassword: (id)s { TVIdentity *i = [self selected]; if (!i) return; NSAlert *a = [NSAlert new]; a.messageText = @"Change Password"; a.informativeText = [NSString stringWithFormat: @"Use kpasswd to change the password of %@.", i.principal]; [a runModal]; }
- (BOOL)validateToolbarItem: (NSToolbarItem *)i { return [i.itemIdentifier isEqual: @"add"] ? YES : [self selected] != nil; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"add", @"remove", @"default", @"password" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.target = self;
	NSArray *d = @{ @"add": @[ @"Add Identity", @"plus.circle", @"addIdentity:" ], @"remove": @[ @"Remove Identity", @"minus.circle", @"removeIdentity:" ], @"default": @[ @"Set as Default", @"checkmark.circle", @"setDefault:" ], @"password": @[ @"Change Password", @"key", @"changePassword:" ] }[i];
	it.label = d[0]; it.image = [NSImage imageWithSystemSymbolName: d[1] accessibilityDescription: d[0]]; it.action = NSSelectorFromString(d[2]); return it;
}
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; TVController *c = [TVController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Ticket Viewer");
		Add(a, @"About Ticket Viewer", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Ticket Viewer", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Ticket Viewer", @selector(terminate:), @"q", 0);
		NSMenu *tk = Top(bar, @"Ticket"); for (NSArray *r in @[ @[ @"Add Identity…", @"addIdentity:", @"n" ], @[ @"Remove Identity", @"removeIdentity:", @"" ], @[ @"Set as Default", @"setDefault:", @"" ], @[ @"Change Password…", @"changePassword:", @"" ] ]) { NSMenuItem *i = Add(tk, r[0], NSSelectorFromString(r[1]), r[2], 0); i.target = c; }
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Ticket Viewer Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
