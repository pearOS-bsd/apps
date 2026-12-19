/* Activity Monitor (com.apple.ActivityMonitor) as a program on the Mac's AppKit: the process table (CPU, Memory, Energy, Disk, Network
 * tabs), the search field, the toolbar and the load panel at the bottom.  Process data come from libproc (proc_listpids, proc_pidinfo),
 * the system load from host_statistics: the same calls the original makes.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#include <libproc.h>
#include <mach/mach.h>
#include <mach/mach_init.h>
#include <mach/mach_time.h>
#include <sys/sysctl.h>
#include <pwd.h>
#include <sys/proc.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface AMProc : NSObject
@property int pid; @property (copy) NSString *name, *user; @property double cpu, cpuTime; @property int threads, wakeups; @property uint64_t mem, ticks, prevTicks; @property uint64_t diskR, diskW, prevCsw, footprint; @property int uid; @property BOOL limited; @property (strong) NSImage *icon;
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
@property (strong) NSMutableSet *extraCols, *removedCols; @property NSInteger filter; @property NSTimeInterval period; @property (strong) NSMutableSet<NSString *> *hiddenCols; @property (strong) NSToolbarItem *inspectItem; @property (strong) NSSearchField *search;
@property (strong) NSTextField *sysV, *usrV, *idleV, *thrV, *procV; @property host_cpu_load_info_data_t lastLoad; @property (strong) NSToolbarItem *stopItem; @property (strong) NSTextField *subtitle;
@end

/* every column of the View > Columns menu: menu title, key, header, width.  Keys without a measurement here show 0. */
static NSArray *Catalog(void) {
	return @[ @[ @"Process ID", @"pid", @"PID", @70 ], @[ @"User", @"user", @"User", @90 ], @[ @"% CPU", @"cpu", @"% CPU", @80 ], @[ @"CPU Time", @"cpuTime", @"CPU Time", @90 ], @[ @"% GPU", @"gpu", @"% GPU", @80 ], @[ @"GPU Time", @"gpuTime", @"GPU Time", @90 ],
		@[ @"# Threads", @"threads", @"Threads", @80 ], @[ @"# Ports", @"ports", @"Ports", @70 ], @[ @"Real Memory", @"rmem", @"Real Mem", @90 ], @[ @"Real Private Memory", @"rpriv", @"Real Private Mem", @110 ], @[ @"Real Shared Memory", @"rshared", @"Real Shared Mem", @110 ], @[ @"Sudden Termination", @"sudden", @"Sudden Termination", @130 ],
		@[ @"Sandbox", @"sandbox", @"Sandbox", @70 ], @[ @"Restricted", @"restricted", @"Restricted", @80 ], @[ @"Idle Wake Ups", @"wakeups", @"Idle Wake Ups", @110 ], @[ @"Energy Impact", @"energy", @"Energy Impact", @100 ], @[ @"App Nap", @"nap", @"App Nap", @70 ], @[ @"Sent Bytes", @"sentB", @"Sent Bytes", @90 ], @[ @"Sent Packets", @"sentP", @"Sent Packets", @90 ],
		@[ @"Received Bytes", @"recvB", @"Rcvd Bytes", @90 ], @[ @"Received Packets", @"recvP", @"Rcvd Packets", @90 ], @[ @"Purgeable Memory", @"purge", @"Purgeable", @80 ], @[ @"Memory", @"mem", @"Memory", @90 ], @[ @"Compressed Memory", @"comp", @"Compressed Mem", @110 ], @[ @"Bytes Written", @"diskW", @"Bytes Written", @100 ], @[ @"Bytes Read", @"diskR", @"Bytes Read", @100 ], @[ @"Preventing Sleep", @"sleep", @"Preventing Sleep", @110 ] ];
}
static NSArray<NSString *> *DefaultKeys(NSInteger tab) {
	switch (tab) {
	case 1: return @[ @"mem", @"comp", @"purge", @"threads", @"ports", @"pid", @"user" ];
	case 2: return @[ @"energy", @"nap", @"pid", @"user" ];
	case 3: return @[ @"diskW", @"diskR", @"pid", @"user" ];
	case 4: return @[ @"sentB", @"recvB", @"sentP", @"recvP", @"pid", @"user" ];
	default: return @[ @"cpu", @"cpuTime", @"threads", @"wakeups", @"gpu", @"gpuTime", @"pid", @"user" ];
	}
}
static NSArray *Columns(NSInteger tab, NSSet *extra, NSSet *removed) {
	NSMutableArray *r = [NSMutableArray arrayWithObject: @[ @"name", @"Process Name", @210 ]]; NSMutableArray *keys = [DefaultKeys(tab) mutableCopy];
	for (NSString *k in extra) if (![keys containsObject: k]) [keys insertObject: k atIndex: 0];
	for (NSString *k in keys) { if ([removed containsObject: k]) continue; for (NSArray *c in Catalog()) if ([c[1] isEqual: k]) [r addObject: @[ c[1], c[2], c[3] ]]; }
	return r;
}

@implementation AMController
- (instancetype)init { self = [super init]; _procs = [NSMutableDictionary dictionary]; _query = @""; _period = 5; _filter = 2; _extraCols = [NSMutableSet set]; _removedCols = [NSMutableSet set]; return self; }
- (void)sample {
	int n = proc_listpids(PROC_ALL_PIDS, 0, NULL, 0); if (n <= 0) return; pid_t *pids = malloc(n); n = proc_listpids(PROC_ALL_PIDS, 0, pids, n); n /= sizeof(pid_t);
	static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb); NSMutableSet *seen = [NSMutableSet set]; NSTimeInterval dt = self.period ?: 5;
	for (int i = 0; i < n; i++) {
		pid_t pid = pids[i]; if (!pid) continue; struct proc_taskallinfo ti; if (proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &ti, sizeof ti) != sizeof ti) continue;
		AMProc *p = self.procs[@(pid)]; if (!p) { p = [AMProc new]; p.pid = pid; char nm[256]; proc_name(pid, nm, sizeof nm); p.name = @(nm); p.uid = ti.pbsd.pbi_uid; struct passwd *pw = getpwuid(ti.pbsd.pbi_uid); p.user = pw ? @(pw->pw_name) : @(ti.pbsd.pbi_uid).stringValue; self.procs[@(pid)] = p; p.prevTicks = (ti.ptinfo.pti_total_user + ti.ptinfo.pti_total_system); p.prevCsw = ti.ptinfo.pti_csw; }
		uint64_t ticks = ti.ptinfo.pti_total_user + ti.ptinfo.pti_total_system; double ns = (double)(ticks - p.prevTicks) * tb.numer / tb.denom; p.cpu = ns / (dt * 1e9) * 100; p.prevTicks = ticks;
		p.cpuTime = (double)ticks * tb.numer / tb.denom / 1e9; p.threads = ti.ptinfo.pti_threadnum; p.mem = ti.ptinfo.pti_resident_size; { uint64_t cs = ti.ptinfo.pti_csw; p.wakeups = (int)((cs - p.prevCsw) / dt); p.prevCsw = cs; } [seen addObject: @(pid)];
		struct rusage_info_v2 ru; if (proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)&ru) == 0) { p.diskR = ru.ri_diskio_bytesread; p.diskW = ru.ri_diskio_byteswritten; p.footprint = ru.ri_phys_footprint; }
	}
	free(pids); [self sampleOthers: seen];
	for (NSNumber *k in [self.procs.allKeys copy]) if (![seen containsObject: k]) [self.procs removeObjectForKey: k];
	host_cpu_load_info_data_t l; mach_msg_type_number_t c = HOST_CPU_LOAD_INFO_COUNT; if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&l, &c) == KERN_SUCCESS) {
		host_cpu_load_info_data_t o = self.lastLoad; double u = l.cpu_ticks[CPU_STATE_USER] + l.cpu_ticks[CPU_STATE_NICE] - o.cpu_ticks[CPU_STATE_USER] - o.cpu_ticks[CPU_STATE_NICE], s = (double)l.cpu_ticks[CPU_STATE_SYSTEM] - o.cpu_ticks[CPU_STATE_SYSTEM], id = (double)l.cpu_ticks[CPU_STATE_IDLE] - o.cpu_ticks[CPU_STATE_IDLE], t = u + s + id;
		if (t > 0 && o.cpu_ticks[CPU_STATE_IDLE]) { self.sysV.stringValue = [NSString stringWithFormat: @"%.2f%%", s / t * 100]; self.usrV.stringValue = [NSString stringWithFormat: @"%.2f%%", u / t * 100]; self.idleV.stringValue = [NSString stringWithFormat: @"%.2f%%", id / t * 100]; [self.graph.sys addObject: @(s / t)]; [self.graph.usr addObject: @(u / t)]; if (self.graph.sys.count > 60) { [self.graph.sys removeObjectAtIndex: 0]; [self.graph.usr removeObjectAtIndex: 0]; } [self.graph setNeedsDisplay: YES]; }
		self.lastLoad = l;
	}
	int th = 0; for (AMProc *p in self.procs.allValues) th += p.threads; self.thrV.stringValue = [NSString stringWithFormat: @"%d", th]; self.procV.stringValue = [NSString stringWithFormat: @"%lu", (unsigned long)self.procs.count];
	[self refresh];
}
- (void)sampleOthers: (NSMutableSet *)seen {
	/* processes proc_pidinfo refuses (other users): name, user and id from sysctl kern.proc.all, times from ps (a setuid program) */
	int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 }; size_t len = 0; if (sysctl(mib, 3, NULL, &len, NULL, 0) < 0) return; struct kinfo_proc *kp = malloc(len * 2); len *= 2; if (sysctl(mib, 3, kp, &len, NULL, 0) < 0) { free(kp); return; }
	NSMutableDictionary *ps = [NSMutableDictionary dictionary];
	{ NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/bin/ps"]; t.arguments = @[ @"-axo", @"pid=,%cpu=,cputime=" ]; NSPipe *pp = [NSPipe pipe]; t.standardOutput = pp; t.standardError = NSFileHandle.fileHandleWithNullDevice;
	  if ([t launchAndReturnError: nil]) { NSData *d = [pp.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit]; for (NSString *l in [[[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] componentsSeparatedByString: @"\n"]) { NSArray *f = [[l stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet] componentsSeparatedByCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; NSMutableArray *g = [NSMutableArray array]; for (NSString *x in f) if (x.length) [g addObject: x]; if (g.count == 3) ps[@([g[0] intValue])] = @[ @([g[1] doubleValue]), g[2] ]; } } }
	for (size_t i = 0; i < len / sizeof *kp; i++) {
		pid_t pid = kp[i].kp_proc.p_pid; if (!pid || [seen containsObject: @(pid)]) continue;
		AMProc *p = self.procs[@(pid)]; if (!p) { p = [AMProc new]; p.pid = pid; p.limited = YES; p.uid = kp[i].kp_eproc.e_ucred.cr_uid; char nm[256]; if (proc_name(pid, nm, sizeof nm) <= 0) strlcpy(nm, kp[i].kp_proc.p_comm, sizeof nm); p.name = @(nm); struct passwd *pw = getpwuid(p.uid); p.user = pw ? @(pw->pw_name) : @(p.uid).stringValue; self.procs[@(pid)] = p; }
		NSArray *e = ps[@(pid)]; if (e) { p.cpu = [e[0] doubleValue]; double t = 0; for (NSString *c in [e[1] componentsSeparatedByString: @":"]) t = t * 60 + c.doubleValue; p.cpuTime = t; }
		[seen addObject: @(pid)];
	}
	free(kp);
}
- (void)refresh {
	NSMutableArray *r = [NSMutableArray array]; for (AMProc *p in self.procs.allValues) if ([self passes: p] && (!self.query.length || [p.name rangeOfString: self.query options: NSCaseInsensitiveSearch].location != NSNotFound)) [r addObject: p];
	NSArray *sd = self.table.sortDescriptors.count ? self.table.sortDescriptors : @[ [NSSortDescriptor sortDescriptorWithKey: @"cpu" ascending: NO] ];
	self.rows = [r sortedArrayUsingDescriptors: sd]; NSInteger sel = self.table.selectedRow; int selPid = sel >= 0 && sel < (NSInteger)self.rows.count ? self.rows[sel].pid : 0; (void)selPid;
	[self.table reloadData];
}
- (BOOL)passes: (AMProc *)p {
	switch (self.filter) {
	case 2: return p.uid == getuid(); case 3: return p.uid < 500; case 4: return p.uid != getuid() && p.uid >= 500 ? YES : p.uid != getuid(); case 5: return p.cpu > 0; case 6: return p.cpu == 0; case 7: return NO;
	case 8: return [NSRunningApplication runningApplicationWithProcessIdentifier: p.pid] != nil; default: return YES;
	}
}
- (void)buildColumns {
	for (NSTableColumn *c in [self.table.tableColumns copy]) [self.table removeTableColumn: c];
	for (NSArray *d in Columns(self.tab, self.extraCols, self.removedCols)) { NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: d[0]]; c.title = d[1]; c.width = [d[2] doubleValue]; c.minWidth = 40; c.sortDescriptorPrototype = [NSSortDescriptor sortDescriptorWithKey: [d[0] isEqual: @"gpu"] || [d[0] isEqual: @"gpuTime"] ? @"pid" : d[0] ascending: [d[0] isEqual: @"name"] || [d[0] isEqual: @"user"]]; if (![d[0] isEqual: @"name"] && ![d[0] isEqual: @"user"]) c.headerCell.alignment = NSTextAlignmentRight; [self.table addTableColumn: c]; }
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
	else if ([k isEqual: @"mem"]) s = [NSByteCountFormatter stringFromByteCount: p.footprint ?: p.mem countStyle: NSByteCountFormatterCountStyleMemory]; else if ([k isEqual: @"rmem"]) s = [NSByteCountFormatter stringFromByteCount: p.mem countStyle: NSByteCountFormatterCountStyleMemory];
	else if ([k isEqual: @"energy"]) s = [NSString stringWithFormat: @"%.1f", p.cpu]; else if ([k isEqual: @"ports"] || [k isEqual: @"sentP"] || [k isEqual: @"recvP"]) s = @"0"; else if ([k isEqual: @"sentB"] || [k isEqual: @"recvB"] || [k isEqual: @"comp"] || [k isEqual: @"purge"] || [k isEqual: @"rpriv"] || [k isEqual: @"rshared"]) s = @"0 bytes"; else if ([k isEqual: @"nap"] || [k isEqual: @"sudden"] || [k isEqual: @"sandbox"] || [k isEqual: @"restricted"] || [k isEqual: @"sleep"]) s = @"No";
	else if ([k isEqual: @"diskR"]) s = [NSByteCountFormatter stringFromByteCount: p.diskR countStyle: NSByteCountFormatterCountStyleFile]; else if ([k isEqual: @"diskW"]) s = [NSByteCountFormatter stringFromByteCount: p.diskW countStyle: NSByteCountFormatterCountStyleFile];
	v.textField.stringValue = s ?: @""; return v;
}
- (void)tableView: (NSTableView *)t sortDescriptorsDidChange: (NSArray *)o { [self refresh]; }
#pragma mark actions
- (void)setFilter: (NSMenuItem *)m { self.filter = m.tag; self.window.subtitle = @[ @"All Processes", @"All Processes, Hierarchically", @"My Processes", @"System Processes", @"Other Users’ Processes", @"Active Processes", @"Inactive Processes", @"GPU Processes", @"Windowed Processes" ][MAX(1, m.tag) - 1]; [self refresh]; }
- (void)setPeriod: (NSMenuItem *)m { self.period = m.tag; [self.timer invalidate]; self.timer = [NSTimer scheduledTimerWithTimeInterval: self.period target: self selector: @selector(sample) userInfo: nil repeats: YES]; }
- (void)toggleColumn: (NSMenuItem *)m { NSString *k = nil; for (NSArray *c in Catalog()) if ([c[0] isEqual: m.title]) k = c[1]; if (!k) return; BOOL on = [[Columns(self.tab, self.extraCols, self.removedCols) valueForKey: @"@unionOfObjects.self"] indexOfObjectPassingTest: ^BOOL(NSArray *c, NSUInteger i, BOOL *st) { return [c[0] isEqual: k]; }] != NSNotFound;
	if (on) { [self.extraCols removeObject: k]; [self.removedCols addObject: k]; } else { [self.removedCols removeObject: k]; [self.extraCols addObject: k]; } [self buildColumns]; [self refresh]; }
- (void)clearHistory: (id)s { [self.graph.sys removeAllObjects]; [self.graph.usr removeAllObjects]; [self.graph setNeedsDisplay: YES]; }
- (void)focusSearch: (id)s { [self.window makeFirstResponder: self.search]; }
- (void)copy: (id)s { NSInteger r = self.table.selectedRow; if (r < 0) return; AMProc *p = self.rows[r]; [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString: [NSString stringWithFormat: @"%@\t%d\t%@", p.name, p.pid, p.user] forType: NSPasteboardTypeString]; }
- (void)inspect: (id)s {} - (void)sample: (id)s {} - (void)spindump: (id)s {} - (void)diagnostics: (id)s {} - (void)sendSignal: (id)s {} - (void)deltas: (id)s {} - (void)dockIcon: (id)s {}
- (void)showAux: (id)s { [self.window makeKeyAndOrderFront: nil]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m {
	SEL a = m.action;
	if (a == @selector(setFilter:)) { m.state = (self.filter ?: 2) == m.tag ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(setPeriod:)) { m.state = (NSInteger)self.period == m.tag ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (a == @selector(toggleColumn:)) { for (NSArray *c in Catalog()) if ([c[0] isEqual: m.title]) { for (NSArray *v in Columns(self.tab, self.extraCols, self.removedCols)) if ([v[0] isEqual: c[1]]) { m.state = NSControlStateValueOn; return YES; } } m.state = NSControlStateValueOff; return YES; }
	if (a == @selector(quitProcess:) || a == @selector(inspect:) || a == @selector(sample:) || a == @selector(sendSignal:) || a == @selector(deltas:) || a == @selector(copy:)) return self.table.selectedRow >= 0 && a != @selector(inspect:) && a != @selector(sample:) && a != @selector(deltas:);
	if (a == @selector(dockIcon:) || a == @selector(spindump:) || a == @selector(diagnostics:) || a == @selector(showHelp:)) return NO;
	return YES;
}
#pragma mark toolbar
- (void)tabChanged: (NSSegmentedControl *)s { self.tab = s.selectedSegment; [self buildColumns]; [self refresh]; }
- (void)controlTextDidChange: (NSNotification *)n { self.query = [n.object stringValue]; [self refresh]; }
- (void)quitProcess: (id)s { NSInteger r = self.table.selectedRow; if (r < 0) return; AMProc *p = self.rows[r];
	NSAlert *al = [NSAlert new]; al.messageText = [NSString stringWithFormat: @"Are you sure you want to quit this process?"]; al.informativeText = [NSString stringWithFormat: @"Do you want to quit “%@” (pid %d)?", p.name, p.pid]; [al addButtonWithTitle: @"Quit"]; [al addButtonWithTitle: @"Force Quit"]; [al addButtonWithTitle: @"Cancel"];
	[al beginSheetModalForWindow: self.window completionHandler: ^(NSModalResponse rr) { if (rr == NSAlertFirstButtonReturn) kill(p.pid, SIGTERM); else if (rr == NSAlertSecondButtonReturn) kill(p.pid, SIGKILL); }]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"stop", @"info", @"action", NSToolbarFlexibleSpaceItemIdentifier, @"tabs", NSToolbarFlexibleSpaceItemIdentifier, @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"stop"]) { it.image = [NSImage pearSymbol: @"xmark.circle" accessibilityDescription: @"Stop"]; it.target = self; it.action = @selector(quitProcess:); it.label = @"Stop"; }
	else if ([i isEqual: @"info"]) { it.image = [NSImage pearSymbol: @"info.circle" accessibilityDescription: @"Inspect"]; it.label = @"Inspect"; }
	else if ([i isEqual: @"action"]) { NSMenuToolbarItem *m = [[NSMenuToolbarItem alloc] initWithItemIdentifier: i]; m.image = [NSImage pearSymbol: @"ellipsis.circle" accessibilityDescription: @"Action"]; m.menu = [NSMenu new]; m.label = @"Action"; return m; }
	else if ([i isEqual: @"tabs"]) { NSSegmentedControl *s = [NSSegmentedControl segmentedControlWithLabels: @[ @"CPU", @"Memory", @"Energy", @"Disk", @"Network" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tabChanged:)]; s.selectedSegment = 0; it.view = s; it.label = @"View"; }
	else if ([i isEqual: @"search"]) { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 160, 28)]; self.search = sf; sf.delegate = self; sf.placeholderString = @"Search"; [sf.widthAnchor constraintEqualToConstant: 160].active = YES; it.view = sf; it.label = @"Search"; }
	return it;
}
@end

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AMController *c = [AMController new]; app.delegate = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMutableDictionary *act = [@{ @"Quit Process": @"quitProcess:", @"Clear CPU History": @"clearHistory:", @"Filter Processes": @"focusSearch:", @"Inspect Process": @"inspect:", @"Sample Process": @"sample:", @"Run Spindump": @"spindump:", @"Run System Diagnostics…": @"diagnostics:", @"Send Signal to Process…": @"sendSignal:", @"Show Deltas for Process": @"deltas:", @"Activity Monitor Help": @"showHelp:" } mutableCopy];
		NSMutableDictionary *tags = [NSMutableDictionary dictionary]; NSArray *fl = @[ @"All Processes", @"All Processes, Hierarchically", @"My Processes", @"System Processes", @"Other Users’ Processes", @"Active Processes", @"Inactive Processes", @"GPU Processes", @"Windowed Processes" ];
		for (NSUInteger i = 0; i < fl.count; i++) { act[fl[i]] = @"setFilter:"; tags[fl[i]] = @(i + 1); }
		for (NSArray *cc in Catalog()) { act[cc[0]] = @"toggleColumn:"; }
		NSArray *fr = @[ @"Very often (1 sec)", @"Often (2 sec)", @"Normally (5 sec)" ]; for (NSUInteger i = 0; i < fr.count; i++) { act[fr[i]] = @"setPeriod:"; tags[fr[i]] = @(i == 0 ? 1 : i == 1 ? 2 : 5); }
		act[@"Show CPU Usage"] = @"dockIcon:"; act[@"Show CPU History"] = @"dockIcon:"; act[@"Show Network Usage"] = @"dockIcon:"; act[@"Show Disk Activity"] = @"dockIcon:"; act[@"Show Application Icon"] = @"dockIcon:";
		for (NSString *t in @[ @"CPU Usage", @"CPU History", @"Disk Activity", @"Network Usage", @"Activity Monitor" ]) act[t] = @"showAux:";
		NSMenu *bar = MSBuild(kMenuSpec, @"Activity Monitor", act, c, tags); app.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) { NSString *t = mi.title; if ([t isEqual: @"Activity Monitor"]) { for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; } } else if ([t isEqual: @"Window"]) app.windowsMenu = mi.submenu; else if ([t isEqual: @"Help"]) app.helpMenu = mi.submenu; }
		[app run];
	}
	return 0;
}
