/* Console (com.apple.Console) as a program on the Mac's AppKit: the sidebar (the device and the Reports), the toolbar, the tab row
 * (All Messages, Errors and Faults), the message table with the columns of View > Visible Columns, the info pane and the report
 * viewer.  Messages come from `log stream --style ndjson` (the unified log, the same source as the original); where there is no
 * `log` (FreeBSD) it follows /var/log/messages.  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

static const NSUInteger kMaxMessages = 100000;

@interface CMessage : NSObject
@property (copy) NSString *type, *time, *date, *process, *library, *subsystem, *category, *text, *raw; @property long pid, tid; @property long long activity, parentActivity; @property BOOL isError;
@end
@implementation CMessage @end

@interface CAppDelegate : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSToolbarDelegate, NSMenuItemValidation, NSSplitViewDelegate>
@property (strong) NSWindow *window; @property (strong) NSSplitViewController *split; @property (strong) NSTableView *side, *table; @property (strong) NSSearchField *search;
@property (strong) NSMutableArray<CMessage *> *all; @property (strong) NSArray<CMessage *> *shown; @property (strong) NSTask *task; @property (strong) NSMutableData *buf; @property (strong) NSMutableArray<CMessage *> *pendingMsgs;
@property BOOL streaming, nowMode, includeInfo, includeDebug, errorsOnly, infoPaneHidden; @property (strong) NSMutableOrderedSet<NSString *> *columns; @property (strong) NSArray *sideItems; @property NSInteger sideSel;
@property (strong) NSView *empty, *tableHost, *infoPane, *reportHost; @property (strong) NSTextField *infoMsg, *infoMeta, *emptyTitle; @property (strong) NSTextView *reportText; @property (strong) NSButton *allBtn, *errBtn;
@property (strong) NSArray<NSString *> *reportFiles; @property (strong) NSTableView *reportTable; @property (copy) NSString *reportDir; @property (strong) NSToolbarItem *playItem; @property (strong) NSTimer *flush;
@end

static NSString *const kCols[] = { @"Time", @"Date & Time", @"Process", @"Library", @"PID", @"Thread ID", @"PID: Thread ID", @"Volatile", @"Subsystem", @"Category", @"Type", @"Message", @"Activity ID", @"Parent Activity ID", @"Activity Name", @"Activity" };
static NSDictionary *ColWidth(void) { return @{ @"Time": @170, @"Date & Time": @200, @"Process": @110, @"Library": @110, @"PID": @60, @"Thread ID": @80, @"PID: Thread ID": @100, @"Volatile": @60, @"Subsystem": @140, @"Category": @100, @"Type": @60, @"Message": @400, @"Activity ID": @90, @"Parent Activity ID": @110, @"Activity Name": @140, @"Activity": @140 }; }

@implementation CAppDelegate
- (instancetype)init { self = [super init]; _all = [NSMutableArray array]; _shown = @[]; _pendingMsgs = [NSMutableArray array]; _buf = [NSMutableData data]; _columns = [NSMutableOrderedSet orderedSetWithObjects: @"Type", @"Time", @"Process", @"Message", nil]; return self; }

#pragma mark window
- (NSTextField *)label: (NSString *)s size: (CGFloat)sz weight: (NSFontWeight)w color: (NSColor *)c { NSTextField *t = [NSTextField labelWithString: s]; t.font = [NSFont systemFontOfSize: sz weight: w]; t.textColor = c ?: NSColor.labelColor; t.lineBreakMode = NSLineBreakByTruncatingTail; return t; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSString *host = NSHost.currentHost.localizedName ?: NSProcessInfo.processInfo.hostName;
	self.sideItems = @[ @[ @"header", @"Devices" ], @[ @"device", host ], @[ @"header", @"Reports" ], @[ @"report", @"Crash Reports", @"exclamationmark.triangle", @"~/Library/Logs/DiagnosticReports", @"crash,ips" ], @[ @"report", @"Spin Reports", @"fan", @"~/Library/Logs/DiagnosticReports", @"spin" ], @[ @"report", @"Log Reports", @"doc.text", @"~/Library/Logs", @"log" ], @[ @"report", @"Diagnostic Reports", @"wrench.and.screwdriver", @"/Library/Logs/DiagnosticReports", @"diag,ips" ], @[ @"report", @"Mac Analytics Data", @"chart.bar.fill", @"/private/var/db/analyticsd/aggregates", @"" ], @[ @"file", @"system.log", @"doc", @"/var/log/system.log", @"" ] ];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1000, 500) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Console"; w.minSize = NSMakeSize(560, 300); w.releasedWhenClosed = NO; w.toolbarStyle = NSWindowToolbarStyleUnified; self.window = w; w.tabbingMode = NSWindowTabbingModeAutomatic;
	[self updateSubtitle];
	/* sidebar */
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 180, 500)]; ss.hasVerticalScroller = YES; ss.autohidesScrollers = YES; ss.drawsBackground = NO; ss.automaticallyAdjustsContentInsets = YES;
	NSTableView *st = [[NSTableView alloc] initWithFrame: ss.bounds]; self.side = st; st.headerView = nil; st.style = NSTableViewStyleSourceList; st.dataSource = self; st.delegate = self; st.rowSizeStyle = NSTableViewRowSizeStyleDefault; st.floatsGroupRows = NO; st.backgroundColor = NSColor.clearColor;
	NSTableColumn *sc = [[NSTableColumn alloc] initWithIdentifier: @"side"]; sc.width = 160; [st addTableColumn: sc]; ss.documentView = st; self.side = st;
	NSViewController *svc = [NSViewController new]; svc.view = ss; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: svc]; si.minimumThickness = 150; si.maximumThickness = 320; si.canCollapse = YES;
	/* content */
	NSView *content = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 820, 500)]; content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.tableHost = content;
	NSButton *sb = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: @"sidebar.left" accessibilityDescription: @"Sources"] target: self action: @selector(toggleSources:)]; sb.bordered = NO; sb.frame = NSMakeRect(8, 419, 22, 22); sb.autoresizingMask = NSViewMinYMargin; sb.contentTintColor = NSColor.secondaryLabelColor; sb.imageScaling = NSImageScaleProportionallyDown; [content addSubview: sb];
	self.allBtn = [self tabButton: @"All Messages" x: 36 sel: @selector(showAll:)]; self.errBtn = [self tabButton: @"Errors and Faults" x: 126 sel: @selector(showErrors:)]; [content addSubview: self.allBtn]; [content addSubview: self.errBtn]; [self updateTabs];
	NSSplitView *vs = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, 820, 412)]; vs.vertical = NO; vs.dividerStyle = NSSplitViewDividerStyleThin; vs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; vs.identifier = @"vsplit";
	NSScrollView *ts = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 820, 300)]; ts.hasVerticalScroller = YES; ts.hasHorizontalScroller = YES; ts.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *t = [[NSTableView alloc] initWithFrame: ts.bounds]; self.table = t; t.dataSource = self; t.delegate = self; t.usesAlternatingRowBackgroundColors = YES; t.rowHeight = 23; t.style = NSTableViewStyleFullWidth; t.allowsMultipleSelection = YES; t.columnAutoresizingStyle = NSTableViewNoColumnAutoresizing; self.table = t; ts.documentView = t; [self buildColumns];
	/* empty state sits over the table */
	NSView *em = [[NSView alloc] initWithFrame: ts.bounds]; em.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.empty = em;
	NSTextField *e1 = [self label: @"No Messages" size: 17 weight: NSFontWeightBold color: NSColor.secondaryLabelColor]; NSTextField *e2 = [self label: @"Streaming log messages will impact system performance." size: 11 weight: NSFontWeightRegular color: NSColor.secondaryLabelColor];
	NSButton *e3 = [NSButton buttonWithTitle: @"Start streaming" target: self action: @selector(toggleStream:)]; e3.bordered = NO; e3.image = [NSImage imageWithSystemSymbolName: @"play.circle" accessibilityDescription: nil]; e3.imagePosition = NSImageLeft; e3.contentTintColor = NSColor.controlAccentColor; e3.font = [NSFont systemFontOfSize: 12];
	self.emptyTitle = e1; NSStackView *stk = [NSStackView stackViewWithViews: @[ e1, e2, e3 ]]; stk.orientation = NSUserInterfaceLayoutOrientationVertical; stk.spacing = 8; stk.alignment = NSLayoutAttributeCenterX; stk.translatesAutoresizingMaskIntoConstraints = NO; [em addSubview: stk]; [stk.centerXAnchor constraintEqualToAnchor: em.centerXAnchor].active = YES; [stk.centerYAnchor constraintEqualToAnchor: em.centerYAnchor constant: 10].active = YES;
	NSView *tableWrap = [[NSView alloc] initWithFrame: ts.bounds]; tableWrap.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [tableWrap addSubview: ts]; [tableWrap addSubview: em]; self.tableHost = content;
	/* info pane */
	NSView *ip = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 820, 130)]; ip.autoresizingMask = NSViewWidthSizable; self.infoPane = ip;
	self.infoMsg = [self label: @"--" size: 14 weight: NSFontWeightRegular color: nil]; self.infoMsg.frame = NSMakeRect(20, 80, 780, 20); self.infoMsg.autoresizingMask = NSViewWidthSizable; self.infoMsg.lineBreakMode = NSLineBreakByTruncatingTail; [ip addSubview: self.infoMsg];
	self.infoMeta = [self label: @"Subsystem: --   Category: --" size: 11 weight: NSFontWeightRegular color: NSColor.secondaryLabelColor]; self.infoMeta.frame = NSMakeRect(20, 56, 780, 16); self.infoMeta.autoresizingMask = NSViewWidthSizable; [ip addSubview: self.infoMeta];
	[vs addSubview: tableWrap]; [vs addSubview: ip]; self.infoPane.frame = NSMakeRect(0, 0, 820, 120); vs.delegate = self;
	vs.frame = NSMakeRect(0, 0, 820, 412); [content addSubview: vs];
	/* report viewer */
	NSView *rh = [[NSView alloc] initWithFrame: content.bounds]; rh.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; rh.hidden = YES; self.reportHost = rh;
	NSScrollView *rs = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 820, 424)]; rs.hasVerticalScroller = YES; rs.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTextView *rt = [[NSTextView alloc] initWithFrame: rs.bounds]; rt.editable = NO; rt.font = [NSFont userFixedPitchFontOfSize: 11]; rt.autoresizingMask = NSViewWidthSizable; rt.verticallyResizable = YES; rt.textContainer.widthTracksTextView = YES; rt.usesFindBar = YES; rs.documentView = rt; self.reportText = rt; [rh addSubview: rs]; [content addSubview: rh];
	NSViewController *cvc = [NSViewController new]; cvc.view = content; NSSplitViewItem *ci = [NSSplitViewItem splitViewItemWithViewController: cvc];
	NSSplitViewController *sp = [NSSplitViewController new]; [sp addSplitViewItem: si]; [sp addSplitViewItem: ci]; self.split = sp; w.contentViewController = sp;
	[w setContentSize: NSMakeSize(1000, 500)]; { NSRect sf = NSScreen.screens[0].frame; [w setFrame: NSMakeRect(140, NSMaxY(sf) - 165 - 500, 1000, 500) display: NO]; }
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"ConsoleToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb;
	[self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO]; self.sideSel = 1; [self refreshView];
	self.flush = [NSTimer scheduledTimerWithTimeInterval: 0.25 target: self selector: @selector(flushPending) userInfo: nil repeats: YES];
	[w makeKeyAndOrderFront: nil];
}
- (NSButton *)tabButton: (NSString *)t x: (CGFloat)x sel: (SEL)a { NSButton *b = [NSButton buttonWithTitle: t target: self action: a]; b.bordered = NO; b.font = [NSFont systemFontOfSize: 11]; b.wantsLayer = YES; b.layer.cornerRadius = 6; b.frame = NSMakeRect(x, 419, t.length * 6.2 + 20, 22); b.autoresizingMask = NSViewMinYMargin; return b; }
- (void)updateTabs { for (NSButton *b in @[ self.allBtn, self.errBtn ]) { BOOL on = (b == self.errBtn) == self.errorsOnly; b.layer.backgroundColor = on ? [NSColor.labelColor colorWithAlphaComponent: 0.12].CGColor : NSColor.clearColor.CGColor; b.contentTintColor = on ? NSColor.labelColor : NSColor.secondaryLabelColor; } }
- (void)updateSubtitle { self.window.title = @"Console"; self.window.subtitle = self.sideSel == 1 ? [NSString stringWithFormat: @"%@ messages", [NSNumberFormatter localizedStringFromNumber: @(self.shown.count) numberStyle: NSNumberFormatterDecimalStyle]] : @""; }

#pragma mark columns
- (void)buildColumns {
	for (NSTableColumn *c in [self.table.tableColumns copy]) [self.table removeTableColumn: c];
	for (NSUInteger i = 0; i < sizeof kCols / sizeof *kCols; i++) { NSString *name = kCols[i]; (void)name; }
	NSArray *order = @[ @"Type", @"Time", @"Date & Time", @"Process", @"Library", @"PID", @"Thread ID", @"PID: Thread ID", @"Volatile", @"Subsystem", @"Category", @"Message", @"Activity ID", @"Parent Activity ID", @"Activity Name", @"Activity" ];
	NSMutableArray *vis = [NSMutableArray array]; for (NSString *o in order) if ([self.columns containsObject: o]) [vis addObject: o];
	for (NSString *n in vis) { NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: n]; c.title = n; c.width = [ColWidth()[n] doubleValue]; c.minWidth = 40; c.resizingMask = NSTableColumnUserResizingMask; [self.table addTableColumn: c]; }
	if ([vis.lastObject isEqual: @"Message"]) { self.table.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; }
}
- (NSString *)valueOf: (CMessage *)m column: (NSString *)k {
	if ([k isEqual: @"Type"]) return m.isError ? m.type : @""; if ([k isEqual: @"Time"]) return m.time; if ([k isEqual: @"Date & Time"]) return m.date; if ([k isEqual: @"Process"]) return m.process; if ([k isEqual: @"Library"]) return m.library ?: @"";
	if ([k isEqual: @"PID"]) return @(m.pid).stringValue; if ([k isEqual: @"Thread ID"]) return [NSString stringWithFormat: @"0x%lx", m.tid]; if ([k isEqual: @"PID: Thread ID"]) return [NSString stringWithFormat: @"%ld: 0x%lx", m.pid, m.tid]; if ([k isEqual: @"Volatile"]) return @"No";
	if ([k isEqual: @"Subsystem"]) return m.subsystem ?: @""; if ([k isEqual: @"Category"]) return m.category ?: @""; if ([k isEqual: @"Message"]) return m.text; if ([k isEqual: @"Activity ID"]) return m.activity ? [NSString stringWithFormat: @"0x%llx", m.activity] : @"";
	if ([k isEqual: @"Parent Activity ID"]) return m.parentActivity ? [NSString stringWithFormat: @"0x%llx", m.parentActivity] : @""; return @"";
}

#pragma mark source
- (BOOL)hasLogTool { return [NSFileManager.defaultManager isExecutableFileAtPath: @"/usr/bin/log"]; }
- (void)startStream {
	if (self.task) return; NSTask *t = [NSTask new];
	if ([self hasLogTool]) { t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/log"]; NSMutableArray *a = [@[ @"stream", @"--style", @"ndjson" ] mutableCopy]; if (self.includeInfo) [a addObject: @"--info"]; if (self.includeDebug) [a addObject: @"--debug"]; t.arguments = a; }
	else { t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/tail"]; t.arguments = @[ @"-n", @"200", @"-F", @"/var/log/messages" ]; }
	NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = NSFileHandle.fileHandleWithNullDevice; __weak CAppDelegate *ws = self; BOOL nd = [self hasLogTool];
	p.fileHandleForReading.readabilityHandler = ^(NSFileHandle *h) { NSData *d = h.availableData; if (!d.length) { h.readabilityHandler = nil; return; } dispatch_async(dispatch_get_main_queue(), ^{ [ws consume: d ndjson: nd]; }); };
	if (![t launchAndReturnError: nil]) return; self.task = t; self.streaming = YES; [self refreshView]; [self updatePlay];
}
- (void)stopStream { self.task.standardOutput = nil; [self.task terminate]; self.task = nil; self.streaming = NO; [self updatePlay]; [self refreshView]; }
- (void)consume: (NSData *)d ndjson: (BOOL)nd {
	[self.buf appendData: d]; for (;;) { NSRange r = [self.buf rangeOfData: [NSData dataWithBytes: "\n" length: 1] options: 0 range: NSMakeRange(0, self.buf.length)]; if (r.location == NSNotFound) break;
		NSString *line = [[NSString alloc] initWithData: [self.buf subdataWithRange: NSMakeRange(0, r.location)] encoding: NSUTF8StringEncoding]; [self.buf replaceBytesInRange: NSMakeRange(0, r.location + 1) withBytes: NULL length: 0];
		CMessage *m = line.length ? (nd ? [self parseJSON: line] : [self parseSyslog: line]) : nil; if (m) [self.pendingMsgs addObject: m]; }
}
- (CMessage *)parseJSON: (NSString *)line {
	NSDictionary *j = [NSJSONSerialization JSONObjectWithData: [line dataUsingEncoding: NSUTF8StringEncoding] options: 0 error: nil]; if (![j isKindOfClass: NSDictionary.class] || !j[@"eventMessage"]) return nil;
	CMessage *m = [CMessage new]; NSString *ts = j[@"timestamp"] ?: @""; m.date = ts; m.time = ts.length > 11 ? [ts substringFromIndex: 11] : ts; m.process = [j[@"processImagePath"] lastPathComponent] ?: @""; m.library = [j[@"senderImagePath"] lastPathComponent]; m.pid = [j[@"processID"] longValue]; m.tid = [j[@"threadID"] longValue];
	m.subsystem = j[@"subsystem"]; m.category = j[@"category"]; m.type = j[@"messageType"] ?: @"Default"; m.isError = [m.type isEqual: @"Error"] || [m.type isEqual: @"Fault"]; m.text = j[@"eventMessage"]; m.activity = [j[@"activityIdentifier"] longLongValue]; m.parentActivity = [j[@"parentActivityIdentifier"] longLongValue]; m.raw = line; return m;
}
- (CMessage *)parseSyslog: (NSString *)line {
	CMessage *m = [CMessage new]; m.raw = line; m.type = @"Default"; m.text = line; m.process = @"";
	if (line.length > 16) { m.time = [line substringWithRange: NSMakeRange(7, 8)]; m.date = [line substringToIndex: 15]; NSString *rest = [line substringFromIndex: 16]; NSRange sp = [rest rangeOfString: @" "]; if (sp.location != NSNotFound) { rest = [rest substringFromIndex: sp.location + 1]; NSRange c = [rest rangeOfString: @": "]; if (c.location != NSNotFound) { NSString *who = [rest substringToIndex: c.location]; m.text = [rest substringFromIndex: c.location + 2]; NSRange b = [who rangeOfString: @"["]; if (b.location != NSNotFound) { m.pid = [[who substringFromIndex: b.location + 1] intValue]; who = [who substringToIndex: b.location]; } m.process = who; } else m.text = rest; } }
	NSString *lc = m.text.lowercaseString; m.isError = [lc containsString: @"error"] || [lc containsString: @"fail"]; if (m.isError) m.type = @"Error"; return m;
}
- (void)flushPending {
	if (!self.pendingMsgs.count) return; [self.all addObjectsFromArray: self.pendingMsgs]; [self.pendingMsgs removeAllObjects]; if (self.all.count > kMaxMessages) [self.all removeObjectsInRange: NSMakeRange(0, self.all.count - kMaxMessages)];
	[self refilter]; if (self.nowMode && self.shown.count) [self.table scrollRowToVisible: self.shown.count - 1];
}
- (void)refilter {
	NSString *q = self.search.stringValue; NSMutableArray *r = [NSMutableArray array];
	for (CMessage *m in self.all) { if (self.errorsOnly && !m.isError) continue; if (q.length && [m.text rangeOfString: q options: NSCaseInsensitiveSearch].location == NSNotFound && [m.process rangeOfString: q options: NSCaseInsensitiveSearch].location == NSNotFound && [m.subsystem ?: @"" rangeOfString: q options: NSCaseInsensitiveSearch].location == NSNotFound) continue; [r addObject: m]; }
	self.shown = r; [self.table reloadData]; [self refreshView];
}
- (void)refreshView {
	BOOL isDev = self.sideSel == 1; BOOL none = self.shown.count == 0 && !self.streaming; self.reportHost.hidden = isDev;
	for (NSView *v in self.tableHost.subviews) if ([v.identifier isEqual: @"vsplit"]) v.hidden = !isDev;
	self.table.enclosingScrollView.hidden = none; self.empty.hidden = !none; [self updateSubtitle];
}

#pragma mark table
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.side ? self.sideItems.count : t == self.table ? self.shown.count : self.reportFiles.count; }
- (BOOL)tableView: (NSTableView *)t isGroupRow: (NSInteger)r { return t == self.side && [self.sideItems[r][0] isEqual: @"header"]; }
- (BOOL)tableView: (NSTableView *)t shouldSelectRow: (NSInteger)r { return t != self.side || ![self.sideItems[r][0] isEqual: @"header"]; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if (t == self.side) { NSArray *it = self.sideItems[r]; NSTableCellView *v = [t makeViewWithIdentifier: @"sideCell" owner: self];
		if (!v) { v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, 160, 28)]; v.identifier = @"sideCell"; NSImageView *im = [NSImageView new]; im.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: im]; v.imageView = im; NSTextField *x = [NSTextField labelWithString: @""]; x.translatesAutoresizingMaskIntoConstraints = NO; x.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: x]; v.textField = x; [NSLayoutConstraint activateConstraints: @[ [im.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [im.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [im.widthAnchor constraintEqualToConstant: 20], [im.heightAnchor constraintEqualToConstant: 20], [x.leadingAnchor constraintEqualToAnchor: im.trailingAnchor constant: 6], [x.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -2], [x.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; }
		if ([it[0] isEqual: @"header"]) { v.textField.stringValue = it[1]; v.textField.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; v.textField.textColor = NSColor.secondaryLabelColor; v.imageView.image = nil; }
		else { v.textField.stringValue = it[1]; v.textField.font = [NSFont systemFontOfSize: 13]; v.textField.textColor = NSColor.labelColor; v.imageView.image = [NSImage imageWithSystemSymbolName: [it[0] isEqual: @"device"] ? @"desktopcomputer" : it[2] accessibilityDescription: it[1]]; v.imageView.contentTintColor = NSColor.labelColor; }
		return v; }
	if (t == self.reportTable) { NSTextField *x = [NSTextField labelWithString: self.reportFiles[r]]; return x; }
	CMessage *m = self.shown[r]; NSString *k = c.identifier; NSTableCellView *v = [t makeViewWithIdentifier: k owner: self];
	if (!v) { v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 23)]; v.identifier = k; NSTextField *x = [NSTextField labelWithString: @""]; x.translatesAutoresizingMaskIntoConstraints = NO; x.lineBreakMode = NSLineBreakByTruncatingTail; x.font = [NSFont userFixedPitchFontOfSize: 11]; if ([k isEqual: @"Process"] || [k isEqual: @"Library"] || [k isEqual: @"Subsystem"] || [k isEqual: @"Category"]) x.font = [NSFont userFixedPitchFontOfSize: 11]; [v addSubview: x]; v.textField = x; [NSLayoutConstraint activateConstraints: @[ [x.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 6], [x.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -4], [x.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; }
	v.textField.stringValue = [self valueOf: m column: k] ?: @""; v.textField.textColor = m.isError && [k isEqual: @"Type"] ? ([m.type isEqual: @"Fault"] ? NSColor.systemRedColor : NSColor.systemYellowColor) : NSColor.labelColor; return v;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n {
	if (n.object == self.side) { NSInteger r = self.side.selectedRow; if (r < 0) return; self.sideSel = r; NSArray *it = self.sideItems[r]; [self showSource: it]; return; }
	NSInteger r = self.table.selectedRow; if (r < 0 || r >= (NSInteger)self.shown.count) { self.infoMsg.stringValue = @"--"; self.infoMeta.stringValue = @"Subsystem: --   Category: --"; return; }
	CMessage *m = self.shown[r]; self.infoMsg.stringValue = m.text; self.infoMeta.stringValue = [NSString stringWithFormat: @"Subsystem: %@   Category: %@   %@", m.subsystem ?: @"--", m.category ?: @"--", m.time];
}
- (void)showSource: (NSArray *)it {
	if ([it[0] isEqual: @"device"]) { [self refreshView]; return; }
	NSString *path = [it[3] stringByExpandingTildeInPath]; NSString *text = @"";
	if ([it[0] isEqual: @"file"]) text = [NSString stringWithContentsOfFile: path encoding: NSUTF8StringEncoding error: nil] ?: [NSString stringWithFormat: @"%@ cannot be read.", it[1]];
	else { NSArray *exts = [it[4] length] ? [it[4] componentsSeparatedByString: @","] : @[]; NSMutableArray *rows = [NSMutableArray array]; for (NSString *f in [[NSFileManager.defaultManager contentsOfDirectoryAtPath: path error: nil] sortedArrayUsingSelector: @selector(compare:)]) if (!exts.count || [exts containsObject: f.pathExtension]) [rows addObject: f]; text = rows.count ? [rows componentsJoinedByString: @"\n"] : @"No reports."; }
	self.reportText.string = text; [self refreshView]; self.window.subtitle = @"";
}

#pragma mark actions
- (void)updatePlay { self.playItem.image = [NSImage imageWithSystemSymbolName: self.streaming ? @"pause.circle" : @"play.circle" accessibilityDescription: @"Streaming"]; self.playItem.label = self.streaming ? @"Pause" : @"Start"; }
- (void)toggleStream: (id)s { if (self.streaming) [self stopStream]; else [self startStream]; }
- (void)clear: (id)s { [self.all removeAllObjects]; [self.pendingMsgs removeAllObjects]; [self refilter]; }
- (void)reload: (id)s { [self clear: s]; if (!self.streaming && [self hasLogTool]) { NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/log"]; t.arguments = @[ @"show", @"--style", @"ndjson", @"--last", @"1m" ]; NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = NSFileHandle.fileHandleWithNullDevice; if ([t launchAndReturnError: nil]) { NSData *d = [p.fileHandleForReading readDataToEndOfFile]; [self.buf setLength: 0]; [self consume: d ndjson: YES]; [self flushPending]; } } }
- (void)toggleNow: (id)s { self.nowMode = !self.nowMode; if (self.nowMode && self.shown.count) [self.table scrollRowToVisible: self.shown.count - 1]; }
- (void)goNow: (id)s { self.nowMode = YES; if (self.shown.count) [self.table scrollRowToVisible: self.shown.count - 1]; }
- (void)toggleInfo: (id)s { self.includeInfo = !self.includeInfo; if (self.streaming) { [self stopStream]; [self startStream]; } }
- (void)toggleDebug: (id)s { self.includeDebug = !self.includeDebug; if (self.includeDebug) self.includeInfo = YES; if (self.streaming) { [self stopStream]; [self startStream]; } }
- (void)showAll: (id)s { self.errorsOnly = NO; [self updateTabs]; [self refilter]; }
- (void)showErrors: (id)s { self.errorsOnly = YES; [self updateTabs]; [self refilter]; }
- (void)toggleSources: (id)s { [self.split toggleSidebar: s]; }
- (void)toggleInfoPane: (id)s { self.infoPaneHidden = !self.infoPaneHidden; NSSplitView *vs = (NSSplitView *)self.infoPane.superview; CGFloat h = vs.bounds.size.height; [vs setPosition: self.infoPaneHidden ? h : h - 120 ofDividerAtIndex: 0]; }
- (void)focusSearch: (id)s { [self.window makeFirstResponder: self.search]; }
- (void)toggleColumn: (NSMenuItem *)m { if ([self.columns containsObject: m.title]) { if (self.columns.count > 1) [self.columns removeObject: m.title]; } else [self.columns addObject: m.title]; [self buildColumns]; [self.table reloadData]; }
- (void)openFile: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; if ([p runModal] != NSModalResponseOK) return; NSString *t = [NSString stringWithContentsOfURL: p.URL encoding: NSUTF8StringEncoding error: nil]; if (!t) return; self.sideItems = [self.sideItems arrayByAddingObject: @[ @"file", p.URL.lastPathComponent, @"doc", p.URL.path, @"" ]]; [self.side reloadData]; [self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: self.sideItems.count - 1] byExtendingSelection: NO]; }
- (void)revealInFinder: (id)s { NSInteger r = self.side.selectedRow; if (r > 1) [NSWorkspace.sharedWorkspace selectFile: [self.sideItems[r][3] stringByExpandingTildeInPath] inFileViewerRootedAtPath: @""]; }
- (void)noop: (id)s {}
- (BOOL)validateMenuItem: (NSMenuItem *)m {
	SEL a = m.action;
	if (a == @selector(toggleColumn:)) { m.state = [self.columns containsObject: m.title] ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(toggleStream:)) { m.title = self.streaming ? @"Stop Streaming" : @"Start Streaming"; return YES; }
	if (a == @selector(toggleNow:)) { m.title = self.nowMode ? @"Disable Now Mode" : @"Enable Now Mode"; return YES; }
	if (a == @selector(toggleInfo:)) { m.state = self.includeInfo ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(toggleDebug:)) { m.state = self.includeDebug ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(showAll:)) { m.state = !self.errorsOnly; return YES; } if (a == @selector(showErrors:)) { m.state = self.errorsOnly; return YES; }
	if (a == @selector(toggleSources:)) { m.title = self.split.splitViewItems.firstObject.collapsed ? @"Show Sources" : @"Hide Sources"; return YES; }
	if (a == @selector(toggleInfoPane:)) { m.title = self.infoPaneHidden ? @"Show Info Pane" : @"Hide Info Pane"; return YES; }
	if (a == @selector(revealInFinder:)) return self.side.selectedRow > 1;
	if (a == @selector(noop:)) return NO;
	if (a == @selector(copy:)) return self.table.selectedRow >= 0;
	return YES;
}
- (void)copy: (id)s { NSMutableArray *l = [NSMutableArray array]; [self.table.selectedRowIndexes enumerateIndexesUsingBlock: ^(NSUInteger i, BOOL *st) { CMessage *m = self.shown[i]; [l addObject: [NSString stringWithFormat: @"%@  %@  %@", m.time, m.process, m.text]]; }]; [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString: [l componentsJoinedByString: @"\n"] forType: NSPasteboardTypeString]; }
- (void)controlTextDidChange: (NSNotification *)n { [self refilter]; }
- (void)applicationWillTerminate: (NSNotification *)n { [self stopStream]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }

#pragma mark toolbar
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"play", @"nowgrp", @"cleargrp", @"info", @"share", @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.target = self;
	if ([i isEqual: @"play"]) { it.image = [NSImage imageWithSystemSymbolName: @"play.circle" accessibilityDescription: @"Start streaming"]; it.action = @selector(toggleStream:); it.label = @"Start"; self.playItem = it; }
	else if ([i isEqual: @"nowgrp"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ [NSImage imageWithSystemSymbolName: @"arrow.up.left.circle.fill" accessibilityDescription: @"Now"], [NSImage imageWithSystemSymbolName: @"point.topleft.down.to.point.bottomright.curvepath" accessibilityDescription: @"Activities"] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Now", @"Activities" ] target: self action: @selector(nowGroup:)]; return g; }
	else if ([i isEqual: @"cleargrp"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ [NSImage imageWithSystemSymbolName: @"xmark.circle" accessibilityDescription: @"Clear"], [NSImage imageWithSystemSymbolName: @"arrow.clockwise" accessibilityDescription: @"Reload"] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Clear", @"Reload" ] target: self action: @selector(clearGroup:)]; return g; }
	else if ([i isEqual: @"info"]) { it.image = [NSImage imageWithSystemSymbolName: @"info.circle.fill" accessibilityDescription: @"Info"]; it.action = @selector(toggleInfoPane:); it.label = @"Info"; }
	else if ([i isEqual: @"share"]) { it.image = [NSImage imageWithSystemSymbolName: @"square.and.arrow.up" accessibilityDescription: @"Share"]; it.action = @selector(noop:); it.label = @"Share"; }
	else if ([i isEqual: @"search"]) { NSSearchToolbarItem *si = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; self.search = si.searchField; self.search.delegate = self; self.search.placeholderString = @"Search"; si.resignsFirstResponderWithCancel = YES; return si; }
	return it;
}
- (void)nowGroup: (NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self goNow: g]; }
- (void)clearGroup: (NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self clear: g]; else [self reload: g]; }
@end

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; CAppDelegate *d = [CAppDelegate new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMutableDictionary *act = [@{ @"Open…": @"openFile:", @"Reveal in Finder": @"revealInFinder:", @"Search": @"focusSearch:", @"Clear": @"clear:", @"Reload": @"reload:", @"Disable Now Mode": @"toggleNow:", @"Start Streaming": @"toggleStream:", @"Include Info Messages": @"toggleInfo:", @"Include Debug Messages": @"toggleDebug:", @"All Messages": @"showAll:", @"Errors and Faults": @"showErrors:", @"Hide Sources": @"toggleSources:", @"Hide Info Pane": @"toggleInfoPane:", @"Show Activities View": @"noop:", @"Expand Selected Row": @"noop:", @"Collapse Selected Row": @"noop:", @"Move to Trash": @"noop:", @"Show All Tabs": @"noop:", @"Console Help": @"showHelp:" } mutableCopy];
		for (NSUInteger i = 0; i < sizeof kCols / sizeof *kCols; i++) act[kCols[i]] = @"toggleColumn:"; act[@"Type"] = @"toggleColumn:";
		NSMenu *bar = MSBuild(kMenuSpec, @"Console", act, d, @{ @"Find…": @1, @"Find Next": @2, @"Find Previous": @3, @"Use Selection for Find": @7 }); app.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) { NSString *t = mi.title; if ([t isEqual: @"Console"]) { for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; } } else if ([t isEqual: @"Window"]) app.windowsMenu = mi.submenu; else if ([t isEqual: @"Help"]) app.helpMenu = mi.submenu; }
		[app run];
	}
	return 0;
}
