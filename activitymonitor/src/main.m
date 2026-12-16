/* Activity Monitor (com.apple.ActivityMonitor) as a program on the Mac's AppKit: the process table (CPU, Memory, Energy, Disk, Network
 * tabs), the search field, the toolbar and the load panel at the bottom.  Process data come from libproc (proc_listpids, proc_pidinfo),
 * the system load from host_statistics: the same calls the original makes.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#include <libproc.h>
#include <mach/mach.h>
#include <mach/mach_time.h>
#include <sys/sysctl.h>
#include <pwd.h>

@interface AMProc : NSObject
@property int pid; @property (copy) NSString *name, *user; @property double cpu, cpuTime; @property int threads, wakeups; @property uint64_t mem, ticks, prevTicks; @property uint64_t diskR, diskW, prevCsw; @property (strong) NSImage *icon;
@end
@implementation AMProc @end

@interface AMGraph : NSView
@property (strong) NSMutableArray<NSNumber *> *sys, *usr;
@end
@implementation AMGraph
- (instancetype)initWithFrame: (NSRect)f { if ((self = [super initWithFrame: f])) { _sys = [NSMutableArray array]; _usr = [NSMutableArray array]; } return self; }
- (void)drawRect: (NSRect)r {
	NSRect b = NSInsetRect(self.bounds, 0, 0); [[NSColor colorWithWhite: 1 alpha: 0.0] set]; NSRectFill(b);
	[[NSColor.separatorColor colorWithAlphaComponent: 0.5] set]; NSFrameRect(b);
	CGFloat n = 60, dx = b.size.width / n; NSInteger c = _usr.count;
	for (int pass = 0; pass < 2; pass++) {
		NSBezierPath *p = [NSBezierPath bezierPath]; [p moveToPoint: NSMakePoint(b.origin.x + b.size.width - dx * c, b.origin.y)];
		for (NSInteger i = 0; i < c; i++) { double u = _usr[i].doubleValue, s = _sys[i].doubleValue; double v = pass == 0 ? u + s : s; [p lineToPoint: NSMakePoint(b.origin.x + b.size.width - dx * (c - i), b.origin.y + v * b.size.height)]; }
		[p lineToPoint: NSMakePoint(NSMaxX(b), b.origin.y)]; [p closePath];
		[(pass == 0 ? [NSColor colorWithRed: 0.3 green: 0.75 blue: 0.95 alpha: 0.5] : [NSColor colorWithRed: 0.95 green: 0.3 blue: 0.3 alpha: 0.5]) set]; [p fill];
	}
}
@end

@interface AMController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSToolbarDelegate, NSSearchFieldDelegate>
@property (strong) NSWindow *window; @property (strong) NSTableView *table; @property (strong) NSMutableDictionary<NSNumber *, AMProc *> *procs; @property (strong) NSArray<AMProc *> *rows; @property (copy) NSString *query;
@property NSInteger tab; @property (strong) NSTimer *timer; @property (strong) NSArray<NSSortDescriptor *> *sorts; @property (strong) AMGraph *graph;
@property (strong) NSTextField *sysV, *usrV, *idleV, *thrV, *procV; @property host_cpu_load_info_data_t lastLoad; @property (strong) NSToolbarItem *stopItem; @property (strong) NSTextField *subtitle;
@end

static NSArray *Columns(NSInteger tab) {
	switch (tab) {
	case 1: return @[ @[ @"name", @"Process Name", @200 ], @[ @"mem", @"Memory", @90 ], @[ @"threads", @"Threads", @80 ], @[ @"pid", @"PID", @70 ], @[ @"user", @"User", @90 ] ];
	case 2: return @[ @[ @"name", @"Process Name", @200 ], @[ @"cpu", @"CPU", @80 ], @[ @"wakeups", @"Idle Wake Ups", @100 ], @[ @"pid", @"PID", @70 ], @[ @"user", @"User", @90 ] ];
	case 3: return @[ @[ @"name", @"Process Name", @200 ], @[ @"diskR", @"Bytes Read", @100 ], @[ @"diskW", @"Bytes Written", @100 ], @[ @"pid", @"PID", @70 ], @[ @"user", @"User", @90 ] ];
	case 4: return @[ @[ @"name", @"Process Name", @200 ], @[ @"pid", @"PID", @70 ], @[ @"user", @"User", @90 ] ];
	default: return @[ @[ @"name", @"Process Name", @210 ], @[ @"cpu", @"% CPU", @80 ], @[ @"cpuTime", @"CPU Time", @90 ], @[ @"threads", @"Threads", @80 ], @[ @"wakeups", @"Idle Wake Ups", @110 ], @[ @"gpu", @"% GPU", @80 ], @[ @"gpuTime", @"GPU Time", @90 ], @[ @"pid", @"PID", @70 ], @[ @"user", @"User", @90 ] ];
	}
}

@implementation AMController
- (instancetype)init { self = [super init]; _procs = [NSMutableDictionary dictionary]; _query = @""; return self; }
- (void)sample {
	int n = proc_listpids(PROC_ALL_PIDS, 0, NULL, 0); if (n <= 0) return; pid_t *pids = malloc(n); n = proc_listpids(PROC_ALL_PIDS, 0, pids, n); n /= sizeof(pid_t);
	static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb); NSMutableSet *seen = [NSMutableSet set]; NSTimeInterval dt = self.timer.timeInterval ?: 1;
	for (int i = 0; i < n; i++) {
		pid_t pid = pids[i]; if (!pid) continue; struct proc_taskallinfo ti; if (proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &ti, sizeof ti) != sizeof ti) continue;
		AMProc *p = self.procs[@(pid)]; if (!p) { p = [AMProc new]; p.pid = pid; char nm[256]; proc_name(pid, nm, sizeof nm); p.name = @(nm); struct passwd *pw = getpwuid(ti.pbsd.pbi_uid); p.user = pw ? @(pw->pw_name) : @(ti.pbsd.pbi_uid).stringValue; self.procs[@(pid)] = p; p.prevTicks = (ti.ptinfo.pti_total_user + ti.ptinfo.pti_total_system); p.prevCsw = ti.ptinfo.pti_csw; }
		uint64_t ticks = ti.ptinfo.pti_total_user + ti.ptinfo.pti_total_system; double ns = (double)(ticks - p.prevTicks) * tb.numer / tb.denom; p.cpu = ns / (dt * 1e9) * 100; p.prevTicks = ticks;
		p.cpuTime = (double)ticks * tb.numer / tb.denom / 1e9; p.threads = ti.ptinfo.pti_threadnum; p.mem = ti.ptinfo.pti_resident_size; { uint64_t cs = ti.ptinfo.pti_csw; p.wakeups = (int)((cs - p.prevCsw) / dt); p.prevCsw = cs; } [seen addObject: @(pid)];
		struct rusage_info_v2 ru; if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ru) == 0) { p.diskR = ru.ri_diskio_bytesread; p.diskW = ru.ri_diskio_byteswritten; }
	}
	free(pids); for (NSNumber *k in [self.procs.allKeys copy]) if (![seen containsObject: k]) [self.procs removeObjectForKey: k];
	host_cpu_load_info_data_t l; mach_msg_type_number_t c = HOST_CPU_LOAD_INFO_COUNT; if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&l, &c) == KERN_SUCCESS) {
		host_cpu_load_info_data_t o = self.lastLoad; double u = l.cpu_ticks[CPU_STATE_USER] + l.cpu_ticks[CPU_STATE_NICE] - o.cpu_ticks[CPU_STATE_USER] - o.cpu_ticks[CPU_STATE_NICE], s = (double)l.cpu_ticks[CPU_STATE_SYSTEM] - o.cpu_ticks[CPU_STATE_SYSTEM], id = (double)l.cpu_ticks[CPU_STATE_IDLE] - o.cpu_ticks[CPU_STATE_IDLE], t = u + s + id;
		if (t > 0 && o.cpu_ticks[CPU_STATE_IDLE]) { self.sysV.stringValue = [NSString stringWithFormat: @"%.2f%%", s / t * 100]; self.usrV.stringValue = [NSString stringWithFormat: @"%.2f%%", u / t * 100]; self.idleV.stringValue = [NSString stringWithFormat: @"%.2f%%", id / t * 100]; [self.graph.sys addObject: @(s / t)]; [self.graph.usr addObject: @(u / t)]; if (self.graph.sys.count > 60) { [self.graph.sys removeObjectAtIndex: 0]; [self.graph.usr removeObjectAtIndex: 0]; } [self.graph setNeedsDisplay: YES]; }
		self.lastLoad = l;
	}
	int th = 0; for (AMProc *p in self.procs.allValues) th += p.threads; self.thrV.stringValue = [NSString stringWithFormat: @"%d", th]; self.procV.stringValue = [NSString stringWithFormat: @"%lu", (unsigned long)self.procs.count];
	[self refresh];
}
- (void)refresh {
	NSMutableArray *r = [NSMutableArray array]; for (AMProc *p in self.procs.allValues) if (!self.query.length || [p.name rangeOfString: self.query options: NSCaseInsensitiveSearch].location != NSNotFound) [r addObject: p];
	NSArray *sd = self.table.sortDescriptors.count ? self.table.sortDescriptors : @[ [NSSortDescriptor sortDescriptorWithKey: @"cpu" ascending: NO] ];
	self.rows = [r sortedArrayUsingDescriptors: sd]; NSInteger sel = self.table.selectedRow; int selPid = sel >= 0 && sel < (NSInteger)self.rows.count ? self.rows[sel].pid : 0; (void)selPid;
	[self.table reloadData];
}
- (void)buildColumns {
	for (NSTableColumn *c in [self.table.tableColumns copy]) [self.table removeTableColumn: c];
	for (NSArray *d in Columns(self.tab)) { NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: d[0]]; c.title = d[1]; c.width = [d[2] doubleValue]; c.minWidth = 40; c.sortDescriptorPrototype = [NSSortDescriptor sortDescriptorWithKey: [d[0] isEqual: @"gpu"] || [d[0] isEqual: @"gpuTime"] ? @"pid" : d[0] ascending: [d[0] isEqual: @"name"] || [d[0] isEqual: @"user"]]; if (![d[0] isEqual: @"name"] && ![d[0] isEqual: @"user"]) c.headerCell.alignment = NSTextAlignmentRight; [self.table addTableColumn: c]; }
	NSString *key = self.tab == 1 ? @"mem" : self.tab == 3 ? @"diskR" : @"cpu"; self.table.sortDescriptors = @[ [NSSortDescriptor sortDescriptorWithKey: key ascending: NO] ];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(160, 101, 960, 640) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Activity Monitor"; w.subtitle = @"My Processes"; w.minSize = NSMakeSize(640, 380); w.releasedWhenClosed = NO; [w setFrameAutosaveName: @"Activity Monitor Window"]; w.toolbarStyle = NSWindowToolbarStyleUnified; self.window = w;
	NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 960, 640)];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 100, 960, 540)]; sc.hasVerticalScroller = YES; sc.hasHorizontalScroller = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sc.automaticallyAdjustsContentInsets = NO; sc.contentInsets = NSEdgeInsetsMake(52, 0, 0, 0);
	NSTableView *t = [[NSTableView alloc] initWithFrame: sc.bounds]; t.dataSource = self; t.delegate = self; t.usesAlternatingRowBackgroundColors = YES; t.allowsMultipleSelection = NO; t.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle; t.rowHeight = 24; t.style = NSTableViewStyleFullWidth; self.table = t; [self buildColumns]; sc.documentView = t; [root addSubview: sc];
	NSView *panel = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 960, 100)]; panel.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin;
	NSArray *lab = @[ @"System:", @"User:", @"Idle:" ]; NSMutableArray *vals = [NSMutableArray array]; NSColor *cols[] = { NSColor.systemRedColor, NSColor.systemTealColor, NSColor.labelColor };
	for (int i = 0; i < 3; i++) { NSTextField *l = [NSTextField labelWithString: lab[i]]; l.font = [NSFont systemFontOfSize: 11]; l.frame = NSMakeRect(194, 78 - i * 20, 70, 14); [panel addSubview: l]; NSTextField *v = [NSTextField labelWithString: @"0.00%"]; v.font = [NSFont monospacedDigitSystemFontOfSize: 11 weight: NSFontWeightRegular]; v.textColor = cols[i]; v.alignment = NSTextAlignmentRight; v.frame = NSMakeRect(300, 78 - i * 20, 75, 14); [panel addSubview: v]; [vals addObject: v]; }
	self.sysV = vals[0]; self.usrV = vals[1]; self.idleV = vals[2];
	NSTextField *cl = [NSTextField labelWithString: @"CPU LOAD"]; cl.font = [NSFont systemFontOfSize: 9 weight: NSFontWeightSemibold]; cl.textColor = NSColor.secondaryLabelColor; cl.alignment = NSTextAlignmentCenter; cl.frame = NSMakeRect(390, 82, 180, 12); [panel addSubview: cl];
	self.graph = [[AMGraph alloc] initWithFrame: NSMakeRect(390, 8, 180, 70)]; [panel addSubview: self.graph];
	NSArray *l2 = @[ @"Threads:", @"Processes:" ]; NSMutableArray *v2 = [NSMutableArray array];
	for (int i = 0; i < 2; i++) { NSTextField *l = [NSTextField labelWithString: l2[i]]; l.font = [NSFont systemFontOfSize: 11]; l.frame = NSMakeRect(590, 78 - i * 20, 90, 14); [panel addSubview: l]; NSTextField *v = [NSTextField labelWithString: @"0"]; v.font = [NSFont monospacedDigitSystemFontOfSize: 11 weight: NSFontWeightRegular]; v.alignment = NSTextAlignmentRight; v.frame = NSMakeRect(680, 78 - i * 20, 75, 14); [panel addSubview: v]; [v2 addObject: v]; }
	self.thrV = v2[0]; self.procV = v2[1]; [root addSubview: panel]; w.contentView = root;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"AMToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb;
	[self sample]; self.timer = [NSTimer scheduledTimerWithTimeInterval: 5 target: self selector: @selector(sample) userInfo: nil repeats: YES]; [w makeKeyAndOrderFront: nil];
}
#pragma mark table
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.rows.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	AMProc *p = self.rows[r]; NSString *k = c.identifier; NSTableCellView *v = [t makeViewWithIdentifier: k owner: self];
	if (!v) { v = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 24)]; v.identifier = k; NSTextField *x = [NSTextField labelWithString: @""]; x.translatesAutoresizingMaskIntoConstraints = NO; x.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: x]; v.textField = x;
		BOOL left = [k isEqual: @"name"] || [k isEqual: @"user"]; x.alignment = left ? NSTextAlignmentLeft : NSTextAlignmentRight;
		if ([k isEqual: @"name"]) { NSImageView *im = [NSImageView new]; im.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: im]; v.imageView = im; [NSLayoutConstraint activateConstraints: @[ [im.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 6], [im.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [im.widthAnchor constraintEqualToConstant: 16], [im.heightAnchor constraintEqualToConstant: 16], [x.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 30], [x.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -4], [x.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]]; }
		else [NSLayoutConstraint activateConstraints: @[ [x.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 6], [x.trailingAnchor constraintEqualToAnchor: v.trailingAnchor constant: -14], [x.centerYAnchor constraintEqualToAnchor: v.centerYAnchor] ]];
		if (!left) x.font = [NSFont monospacedDigitSystemFontOfSize: 12 weight: NSFontWeightRegular]; }
	NSString *s;
	if ([k isEqual: @"name"]) { s = p.name; if (!p.icon) { NSRunningApplication *a = [NSRunningApplication runningApplicationWithProcessIdentifier: p.pid]; p.icon = a.icon ?: (id)NSNull.null; } v.imageView.image = [p.icon isKindOfClass: NSImage.class] ? p.icon : nil; }
	else if ([k isEqual: @"cpu"]) s = [NSString stringWithFormat: @"%.1f", p.cpu];
	else if ([k isEqual: @"cpuTime"]) { int sec = (int)p.cpuTime; double fr = p.cpuTime - sec; s = sec >= 60 ? [NSString stringWithFormat: @"%d:%02d.%02d", sec / 60, sec % 60, (int)(fr * 100)] : [NSString stringWithFormat: @"%.2f", p.cpuTime]; }
	else if ([k isEqual: @"threads"]) s = @(p.threads).stringValue; else if ([k isEqual: @"wakeups"]) s = @(p.wakeups).stringValue;
	else if ([k isEqual: @"gpu"]) s = @"0.0"; else if ([k isEqual: @"gpuTime"]) s = @"0.00"; else if ([k isEqual: @"pid"]) s = @(p.pid).stringValue; else if ([k isEqual: @"user"]) s = p.user;
	else if ([k isEqual: @"mem"]) s = [NSByteCountFormatter stringFromByteCount: p.mem countStyle: NSByteCountFormatterCountStyleMemory];
	else if ([k isEqual: @"diskR"]) s = [NSByteCountFormatter stringFromByteCount: p.diskR countStyle: NSByteCountFormatterCountStyleFile]; else s = [NSByteCountFormatter stringFromByteCount: p.diskW countStyle: NSByteCountFormatterCountStyleFile];
	v.textField.stringValue = s ?: @""; return v;
}
- (void)tableView: (NSTableView *)t sortDescriptorsDidChange: (NSArray *)o { [self refresh]; }
#pragma mark toolbar
- (void)tabChanged: (NSSegmentedControl *)s { self.tab = s.selectedSegment; [self buildColumns]; [self refresh]; }
- (void)controlTextDidChange: (NSNotification *)n { self.query = [n.object stringValue]; [self refresh]; }
- (void)quitProcess: (id)s { NSInteger r = self.table.selectedRow; if (r >= 0) kill(self.rows[r].pid, SIGTERM); }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"stop", @"info", @"action", NSToolbarFlexibleSpaceItemIdentifier, @"tabs", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"stop"]) { it.image = [NSImage imageWithSystemSymbolName: @"xmark.circle" accessibilityDescription: @"Stop"]; it.target = self; it.action = @selector(quitProcess:); it.label = @"Stop"; }
	else if ([i isEqual: @"info"]) { it.image = [NSImage imageWithSystemSymbolName: @"info.circle" accessibilityDescription: @"Inspect"]; it.label = @"Inspect"; }
	else if ([i isEqual: @"action"]) { NSMenuToolbarItem *m = [[NSMenuToolbarItem alloc] initWithItemIdentifier: i]; m.image = [NSImage imageWithSystemSymbolName: @"ellipsis.circle" accessibilityDescription: @"Action"]; m.menu = [NSMenu new]; m.label = @"Action"; return m; }
	else if ([i isEqual: @"tabs"]) { NSSegmentedControl *s = [NSSegmentedControl segmentedControlWithLabels: @[ @"CPU", @"Memory", @"Energy", @"Disk", @"Network" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tabChanged:)]; s.selectedSegment = 0; it.view = s; it.label = @"View"; }
	else if ([i isEqual: @"search"]) { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 160, 28)]; sf.delegate = self; sf.placeholderString = @"Search"; [sf.widthAnchor constraintEqualToConstant: 160].active = YES; it.view = sf; it.label = @"Search"; }
	return it;
}
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AMController *c = [AMController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Activity Monitor");
		Add(a, @"About Activity Monitor", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Activity Monitor", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Activity Monitor", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"Save…", nil, @"s", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Close", @selector(performClose:), @"w", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *v = Top(bar, @"View"); Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Activity Monitor Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
