/* System Information (com.apple.SystemProfiler): our version.  Sidebar of reports (Hardware, Network, Software) and a report pane: a list of items (when the report has several) over the
 * details of the selected item as "Name:  value" lines.  Data: where /usr/sbin/system_profiler exists (a Mac) its JSON for the same report types as the original
 * (SPHardwareDataType ...); otherwise native providers (sysctl, statfs, getifaddrs, Info.plist files) that fill the same shapes.  Read only.  See docs/development/apps/systeminformation.md. */
#import <Cocoa/Cocoa.h>
#include <sys/types.h>
#include <sys/sysctl.h>
#include <sys/param.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <arpa/inet.h>
#include <netinet/in.h>

#pragma mark - data

static NSString *SysctlStr(const char *n) { size_t l = 0; if (sysctlbyname(n, NULL, &l, NULL, 0) || !l) return nil; char *b = calloc(1, l + 1); sysctlbyname(n, b, &l, NULL, 0); NSString *s = @(b); free(b); return s; }
static unsigned long long SysctlNum(const char *n) { unsigned long long v = 0; size_t l = sizeof v; if (sysctlbyname(n, &v, &l, NULL, 0)) { unsigned int w = 0; l = sizeof w; if (sysctlbyname(n, &w, &l, NULL, 0)) return 0; return w; } return l == 4 ? (unsigned int)v : v; }
static NSString *Bytes(unsigned long long b) { NSByteCountFormatter *f = [NSByteCountFormatter new]; f.countStyle = NSByteCountFormatterCountStyleBinary; return [f stringFromByteCount: (long long)b]; }

static NSDictionary *SPJSON(NSString *type) {
	NSString *tool = @"/usr/sbin/system_profiler";
	if (![[NSFileManager defaultManager] isExecutableFileAtPath: tool]) return nil;
	NSTask *t = [NSTask new]; t.launchPath = tool; t.arguments = @[ @"-json", @"-detailLevel", @"full", type ];
	NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = [NSPipe pipe];
	@try { [t launch]; } @catch (id e) { return nil; }
	NSData *d = [[p fileHandleForReading] readDataToEndOfFile]; [t waitUntilExit];
	id o = d.length ? [NSJSONSerialization JSONObjectWithData: d options: 0 error: nil] : nil;
	return [o isKindOfClass: [NSDictionary class]] ? o : nil;
}

static NSArray *NativeItems(NSString *type) {
	struct utsname u; uname(&u);
	if ([type isEqual: @"SPHardwareDataType"]) {
		NSMutableDictionary *d = [NSMutableDictionary dictionary]; d[@"_name"] = @"Hardware Overview";
		d[@"Model Name"] = SysctlStr("hw.model") ?: @(u.machine); d[@"Model Identifier"] = SysctlStr("hw.model") ?: @"";
		d[@"Processor Name"] = SysctlStr("machdep.cpu.brand_string") ?: SysctlStr("hw.model") ?: @(u.machine);
		d[@"Total Number of Cores"] = [NSString stringWithFormat: @"%llu", SysctlNum("hw.ncpu")];
		d[@"Memory"] = Bytes(SysctlNum("hw.memsize") ?: SysctlNum("hw.physmem"));
		NSString *uuid = SysctlStr("kern.hostuuid"); if (uuid) d[@"Hardware UUID"] = uuid;
		return @[ d ];
	}
	if ([type isEqual: @"SPMemoryDataType"]) return @[ @{ @"_name": @"Memory", @"Memory": Bytes(SysctlNum("hw.memsize") ?: SysctlNum("hw.physmem")), @"Type": @"RAM" } ];
	if ([type isEqual: @"SPStorageDataType"] || [type isEqual: @"SPNetworkVolumeDataType"]) {
		NSMutableArray *a = [NSMutableArray array]; struct statfs *fs; int n = getmntinfo(&fs, MNT_NOWAIT);
		for (int i = 0; i < n; i++) {
			NSString *from = @(fs[i].f_mntfromname); BOOL net = ![from hasPrefix: @"/dev/"] && strchr(fs[i].f_mntfromname, ':');
			if ([type isEqual: @"SPStorageDataType"] ? ![from hasPrefix: @"/dev/"] : !net) continue;
			unsigned long long bs = fs[i].f_bsize;
			[a addObject: @{ @"_name": [@(fs[i].f_mntonname) isEqual: @"/"] ? @"Macintosh HD" : [@(fs[i].f_mntonname) lastPathComponent], @"Mount Point": @(fs[i].f_mntonname), @"File System": @(fs[i].f_fstypename),
				@"Capacity": Bytes(fs[i].f_blocks * bs), @"Available": Bytes(fs[i].f_bavail * bs), @"Writable": (fs[i].f_flags & MNT_RDONLY) ? @"No" : @"Yes", @"BSD Name": [from lastPathComponent] }];
		}
		return a;
	}
	if ([type isEqual: @"SPNetworkDataType"]) {
		NSMutableDictionary *m = [NSMutableDictionary dictionary]; struct ifaddrs *ifa, *p;
		if (!getifaddrs(&ifa)) {
			for (p = ifa; p; p = p->ifa_next) {
				NSString *nm = @(p->ifa_name); NSMutableDictionary *d = m[nm]; if (!d) { d = [NSMutableDictionary dictionaryWithObject: nm forKey: @"_name"]; m[nm] = d; d[@"Flags"] = (p->ifa_flags & IFF_UP) ? @"Up" : @"Down"; }
				if (p->ifa_addr && p->ifa_addr->sa_family == AF_INET) { char b[64]; inet_ntop(AF_INET, &((struct sockaddr_in *)p->ifa_addr)->sin_addr, b, sizeof b); d[@"IPv4 Address"] = @(b); }
			}
			freeifaddrs(ifa);
		}
		return [m.allValues sortedArrayUsingComparator: ^NSComparisonResult(id a, id b) { return [a[@"_name"] compare: b[@"_name"]]; }];
	}
	if ([type isEqual: @"SPSoftwareDataType"]) {
		return @[ @{ @"_name": @"System Software Overview", @"System Version": SysctlStr("kern.osproductversion") ?: @(u.release), @"Kernel Version": [NSString stringWithFormat: @"%s %s", u.sysname, u.release],
			@"Computer Name": NSHost.currentHost.localizedName ?: @(u.nodename), @"User Name": NSFullUserName() ?: NSUserName(), @"Time since boot": [NSString stringWithFormat: @"%.0f seconds", NSProcessInfo.processInfo.systemUptime] } ];
	}
	if ([type isEqual: @"SPApplicationsDataType"] || [type isEqual: @"SPFrameworksDataType"]) {
		BOOL app = [type isEqual: @"SPApplicationsDataType"]; NSMutableArray *a = [NSMutableArray array];
		for (NSString *dir in app ? @[ @"/Applications", @"/System/Applications", @"/System/Applications/Utilities", @"/Applications/Utilities" ] : @[ @"/System/Library/Frameworks", @"/Library/Frameworks" ]) {
			for (NSString *f in [[NSFileManager defaultManager] contentsOfDirectoryAtPath: dir error: nil]) {
				if (![f hasSuffix: app ? @".app" : @".framework"]) continue;
				NSString *base = [dir stringByAppendingPathComponent: f]; NSDictionary *ip = [NSDictionary dictionaryWithContentsOfFile: [base stringByAppendingPathComponent: app ? @"Contents/Info.plist" : @"Resources/Info.plist"]] ?: [NSDictionary dictionaryWithContentsOfFile: [base stringByAppendingPathComponent: @"Versions/A/Resources/Info.plist"]];
				[a addObject: @{ @"_name": [f stringByDeletingPathExtension], @"Version": ip[@"CFBundleShortVersionString"] ?: @"", @"Location": base, @"Bundle Identifier": ip[@"CFBundleIdentifier"] ?: @"" }];
			}
		}
		return a;
	}
	return nil;
}

/* the report types of the original's sidebar: title, system_profiler data type (nil: only the native provider) */
static NSArray *Sections(void) {
	return @[ @{ @"name": @"Hardware", @"items": @[ @[ @"Hardware", @"SPHardwareDataType" ], @[ @"ATA", @"SPATADataType" ], @[ @"Apple Pay", @"SPSecureElementDataType" ], @[ @"Audio", @"SPAudioDataType" ], @[ @"Bluetooth", @"SPBluetoothDataType" ], @[ @"Camera", @"SPCameraDataType" ], @[ @"Card Reader", @"SPCardReaderDataType" ], @[ @"Controller", @"SPiBridgeDataType" ], @[ @"Diagnostics", @"SPDiagnosticsDataType" ], @[ @"Disc Burning", @"SPDiscBurningDataType" ], @[ @"Ethernet", @"SPEthernetDataType" ], @[ @"Fibre Channel", @"SPFibreChannelDataType" ], @[ @"Graphics/Displays", @"SPDisplaysDataType" ], @[ @"Memory", @"SPMemoryDataType" ], @[ @"NVMExpress", @"SPNVMeDataType" ], @[ @"PCI", @"SPPCIDataType" ], @[ @"Parallel SCSI", @"SPParallelSCSIDataType" ], @[ @"Power", @"SPPowerDataType" ], @[ @"Printers", @"SPPrintersDataType" ], @[ @"SAS", @"SPSASDataType" ], @[ @"SATA", @"SPSerialATADataType" ], @[ @"SPI", @"SPSPIDataType" ], @[ @"Storage", @"SPStorageDataType" ], @[ @"Thunderbolt/USB4", @"SPThunderboltDataType" ], @[ @"USB", @"SPUSBDataType" ] ] },
		@{ @"name": @"Network", @"items": @[ @[ @"Firewall", @"SPFirewallDataType" ], @[ @"Locations", @"SPNetworkLocationDataType" ], @[ @"Volumes", @"SPNetworkVolumeDataType" ], @[ @"Wi-Fi", @"SPAirPortDataType" ] ] },
		@{ @"name": @"Software", @"items": @[ @[ @"Software", @"SPSoftwareDataType" ], @[ @"Accessibility", @"SPAccessibilityDataType" ], @[ @"Applications", @"SPApplicationsDataType" ], @[ @"Developer", @"SPDeveloperToolsDataType" ], @[ @"Disabled Software", @"SPDisabledSoftwareDataType" ],
		@[ @"Extensions", @"SPExtensionsDataType" ], @[ @"Fonts", @"SPFontsDataType" ], @[ @"Frameworks", @"SPFrameworksDataType" ], @[ @"Installations", @"SPInstallHistoryDataType" ], @[ @"Language & Region", @"SPInternationalDataType" ], @[ @"Legacy Software", @"SPLegacyDataType" ],
		@[ @"Logs", @"SPLogsDataType" ], @[ @"Managed Client", @"SPManagedClientDataType" ], @[ @"Preference Panes", @"SPPrefPaneDataType" ], @[ @"Printer Software", @"SPPrintersSoftwareDataType" ], @[ @"Profiles", @"SPConfigurationProfileDataType" ],
		@[ @"Raw Support", @"SPRawCameraDataType" ], @[ @"SmartCards", @"SPSmartCardsDataType" ], @[ @"Startup Items", @"SPStartupItemDataType" ], @[ @"Sync Services", @"SPSyncServicesDataType" ] ] } ];
}

static NSString *Pretty(NSString *k) {
	static NSDictionary *map; static dispatch_once_t once; dispatch_once(&once, ^{ map = @{ @"machine_name": @"Model Name", @"machine_model": @"Model Identifier", @"model_number": @"Model Number", @"chip_type": @"Chip", @"cpu_type": @"Processor Name", @"current_processor_speed": @"Processor Speed",
		@"number_processors": @"Total Number of Cores", @"physical_memory": @"Memory", @"serial_number": @"Serial Number (system)", @"platform_UUID": @"Hardware UUID", @"provisioning_UDID": @"Provisioning UDID", @"boot_rom_version": @"System Firmware Version",
		@"os_loader_version": @"OS Loader Version", @"activation_lock_status": @"Activation Lock Status", @"os_version": @"System Version", @"kernel_version": @"Kernel Version", @"boot_volume": @"Boot Volume", @"boot_mode": @"Boot Mode", @"local_host_name": @"Computer Name",
		@"user_name": @"User Name", @"secure_vm": @"Secure Virtual Memory", @"system_integrity": @"System Integrity Protection", @"uptime": @"Time since boot", @"size_in_bytes": @"Capacity", @"free_space_in_bytes": @"Available", @"file_system": @"File System",
		@"mount_point": @"Mount Point", @"bsd_name": @"BSD Name", @"writable": @"Writable", @"version": @"Version", @"path": @"Location", @"lastModified": @"Last Modified", @"obtained_from": @"Obtained from", @"arch_kind": @"Kind", @"l2_cache_core": @"L2 Cache (per Core)", @"l3_cache": @"L3 Cache", @"packages": @"Number of Processors", @"has64BitIntelCode": @"64-Bit (Intel)" }; });
	if (map[k]) return map[k];
	if ([k rangeOfString: @" "].length || ([k length] && [[NSCharacterSet uppercaseLetterCharacterSet] characterIsMember: [k characterAtIndex: 0]])) return k;
	NSMutableArray *w = [NSMutableArray array]; for (NSString *p in [k componentsSeparatedByString: @"_"]) if (p.length) [w addObject: [p.capitalizedString isEqual: @""] ? p : [[[p substringToIndex: 1] uppercaseString] stringByAppendingString: [p substringFromIndex: 1]]];
	return [w componentsJoinedByString: @" "];
}
static NSString *Scalar(id v) {
	if ([v isKindOfClass: [NSString class]]) { NSString *s = v; if ([s hasPrefix: @"spctl_"] || [s hasPrefix: @"sppci_"] || [s hasPrefix: @"sp"]) { NSRange r = [s rangeOfString: @"_"]; if (r.length && [s hasPrefix: @"sp"]) return [[s substringFromIndex: NSMaxRange(r)] stringByReplacingOccurrencesOfString: @"_" withString: @" "].capitalizedString; } return s; }
	if ([v isKindOfClass: [NSNumber class]]) return [v description];
	if ([v isKindOfClass: [NSArray class]]) { NSMutableArray *a = [NSMutableArray array]; for (id e in v) if (![e isKindOfClass: [NSDictionary class]] && ![e isKindOfClass: [NSArray class]]) [a addObject: Scalar(e)]; return [a componentsJoinedByString: @", "]; }
	return @"";
}
static NSArray *KeyOrder(void) { return @[ @"machine_name", @"Model Name", @"machine_model", @"Model Identifier", @"cpu_type", @"chip_type", @"Processor Name", @"current_processor_speed", @"packages", @"number_processors", @"Total Number of Cores", @"l2_cache_core", @"l3_cache", @"physical_memory", @"Memory", @"boot_rom_version", @"os_loader_version", @"serial_number", @"platform_UUID", @"Hardware UUID", @"provisioning_UDID" ]; }
/* flatten a dictionary into display rows: @[ key, value, indent ] */
static void Flatten(NSDictionary *d, int ind, NSMutableArray *out) {
	NSArray *ord = KeyOrder(); NSArray *keys = [d.allKeys sortedArrayUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { NSUInteger a = [ord indexOfObject: x], b = [ord indexOfObject: y]; if (a == NSNotFound && b == NSNotFound) return [x compare: y]; if (a == NSNotFound) return NSOrderedDescending; if (b == NSNotFound) return NSOrderedAscending; return a < b ? NSOrderedAscending : NSOrderedDescending; }];
	for (NSString *k in keys) {
		if ([k hasPrefix: @"_"] && ![k isEqual: @"_name"]) continue; if ([k isEqual: @"_name"] && ind == 0) continue;
		id v = d[k];
		if ([v isKindOfClass: [NSDictionary class]]) { [out addObject: @[ Pretty(k), @"", @(ind) ]]; Flatten(v, ind + 1, out); }
		else if ([v isKindOfClass: [NSArray class]] && [v count] && [v[0] isKindOfClass: [NSDictionary class]]) { [out addObject: @[ Pretty(k), @"", @(ind) ]]; for (NSDictionary *e in v) { if (e[@"_name"]) [out addObject: @[ e[@"_name"], @"", @(ind + 1) ]]; Flatten(e, ind + 2, out); } }
		else [out addObject: @[ Pretty(k), Scalar(v), @(ind) ]];
	}
}

#pragma mark - app

@interface SIApp : NSObject <NSApplicationDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSWindow *win;
@property (strong) NSOutlineView *side;
@property (strong) NSTableView *list, *detail;
@property (strong) NSScrollView *listScroll, *detailScroll;
@property (strong) NSView *holder;
@property (strong) NSArray *sections, *items;      /* items: dictionaries of the current report */
@property (strong) NSArray *rows;                  /* detail rows */
@property (strong) NSArray *columns;
@property (strong) NSMutableDictionary *cache;
@property (copy) NSString *reportTitle;
@property (strong) NSTextField *status;
@end

@implementation SIApp
static NSArray *Report(NSString *type) {
	NSDictionary *j = SPJSON(type); NSArray *a = j[type];
	return a ?: NativeItems(type);
}
- (void)load: (NSString *)title type: (NSString *)type {
	self.reportTitle = title; self.items = @[]; self.rows = @[]; [self.list reloadData]; [self.detail reloadData];
	NSArray *c = self.cache[type];
	if (c) { [self show: c]; return; }
	self.rows = @[ @[ @"Loading…", @"", @0 ] ]; [self.detail reloadData];
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray *r = Report(type) ?: @[];
		dispatch_async(dispatch_get_main_queue(), ^{ self.cache[type] = r; NSInteger sel = self.side.selectedRow; id it = sel >= 0 ? [self.side itemAtRow: sel] : nil; if ([it isKindOfClass: [NSArray class]] && [it[1] isEqual: type]) [self show: r]; });
	});
}
- (void)show: (NSArray *)r {
	NSDictionary *first = r.firstObject; NSString *mn = first[@"machine_name"] ?: first[@"Model Name"]; if (mn.length) self.win.title = mn;
	self.status.stringValue = [NSString stringWithFormat: @"%@ \u203a %@", NSHost.currentHost.localizedName ?: @"Computer", self.reportTitle ?: @""];
	self.items = r; BOOL multi = r.count > 1 || (r.count == 1 && r[0][@"_items"]);
	NSMutableArray *cols = [NSMutableArray array];
	if (multi) {
		NSMutableArray *keys = [NSMutableArray array];
		for (NSDictionary *e in r) for (NSString *k in e) if (![k hasPrefix: @"_"] && ([e[k] isKindOfClass: [NSString class]] || [e[k] isKindOfClass: [NSNumber class]]) && ![keys containsObject: k]) { [keys addObject: k]; if (keys.count >= 5) break; }
		[cols addObject: @"_name"]; [cols addObjectsFromArray: keys];
	}
	self.columns = cols;
	while (self.list.tableColumns.count) [self.list removeTableColumn: self.list.tableColumns.lastObject];
	for (NSString *k in cols) { NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: k]; c.title = [k isEqual: @"_name"] ? @"Name" : Pretty(k); c.width = [k isEqual: @"_name"] ? 220 : 130; c.minWidth = 60; c.resizingMask = NSTableColumnUserResizingMask | NSTableColumnAutoresizingMask; [self.list addTableColumn: c]; }
	self.listScroll.hidden = !multi; [self.list reloadData];
	if (multi) { [self.list selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO]; [self showDetail: 0]; }
	else [self showDetail: r.count ? 0 : -1];
	[self layoutPanes];
}
- (void)showDetail: (NSInteger)i {
	NSMutableArray *out = [NSMutableArray array];
	if (i >= 0 && i < (NSInteger)self.items.count) {
		NSDictionary *e = self.items[i]; NSString *h = e[@"_name"]; if (self.items.count == 1 && h) h = [Pretty(h) stringByAppendingString: @":"]; else if (h) h = [h stringByAppendingString: @":"];
		if (h) [out addObject: @[ h, @"", @-1 ]];
		Flatten(e, 0, out);
	} else [out addObject: @[ @"No information is available.", @"", @0 ]];
	self.rows = out; [self.detail reloadData];
}
- (void)layoutPanes {
	NSRect b = self.holder.bounds;
	CGFloat h = self.listScroll.hidden ? 0 : MIN(260, b.size.height * 0.4), sb = 22;
	self.listScroll.frame = NSMakeRect(0, b.size.height - h, b.size.width, h);
	self.detailScroll.frame = NSMakeRect(0, sb, b.size.width, b.size.height - h - sb);
	self.status.frame = NSMakeRect(8, 2, b.size.width - 16, 16);
}
#pragma mark outline
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { return !item ? self.sections.count : [item isKindOfClass: [NSDictionary class]] ? [item[@"items"] count] : 0; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { return !item ? self.sections[i] : item[@"items"][i]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return [item isKindOfClass: [NSDictionary class]]; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (id)item { return NO; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)item { return [item isKindOfClass: [NSArray class]]; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	BOOL sec = [item isKindOfClass: [NSDictionary class]]; NSTableCellView *cell = [NSTableCellView new];
	NSTextField *t = [NSTextField labelWithString: sec ? item[@"name"] : item[0]]; t.font = sec ? [NSFont boldSystemFontOfSize: 11] : [NSFont systemFontOfSize: 11];
	t.translatesAutoresizingMaskIntoConstraints = NO; [cell addSubview: t]; cell.textField = t;
	[NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: cell.leadingAnchor constant: 2], [t.trailingAnchor constraintEqualToAnchor: cell.trailingAnchor], [t.centerYAnchor constraintEqualToAnchor: cell.centerYAnchor] ]];
	return cell;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { id it = self.side.selectedRow >= 0 ? [self.side itemAtRow: self.side.selectedRow] : nil; if ([it isKindOfClass: [NSArray class]]) [self load: it[0] type: it[1]]; }
#pragma mark tables
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.list ? (NSInteger)self.items.count : (NSInteger)self.rows.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSTextField *f = [NSTextField labelWithString: @""]; f.lineBreakMode = NSLineBreakByTruncatingTail; f.font = [NSFont systemFontOfSize: 12];
	if (t == self.list) { id v = self.items[r][c.identifier]; f.stringValue = Scalar(v); return f; }
	NSArray *row = self.rows[r]; int ind = [row[2] intValue];
	if ([c.identifier isEqual: @"k"]) {
		NSString *pad = ind > 0 ? [@"" stringByPaddingToLength: ind * 3 withString: @" " startingAtIndex: 0] : @"";
		f.stringValue = ind < 0 ? row[0] : [pad stringByAppendingString: [row[0] stringByAppendingString: @":"]];
		f.alignment = NSTextAlignmentLeft; f.font = [NSFont systemFontOfSize: 11 weight: ind < 0 ? NSFontWeightBold : NSFontWeightRegular];
	}
	else { f.stringValue = row[1]; f.selectable = YES; f.font = [NSFont systemFontOfSize: 11]; }
	return f;
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (n.object == self.list) [self showDetail: self.list.selectedRow]; }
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
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	NSMenu *app = Sub(bar, @"System Information"), *file = Sub(bar, @"File"), *edit = Sub(bar, @"Edit"), *win = Sub(bar, @"Window"), *help = Sub(bar, @"Help");
	{ MI a[] = { { "About System Information", "", 0, "orderFrontStandardAboutPanel:" }, { 0 } }; Items(app, a, 2); }
	NSApp.servicesMenu = Sub(app, @"Services");
	{ MI a[] = { { 0 }, { "Hide System Information", "h", 0, "hide:" }, { "Hide Others", "h", 2, "hideOtherApplications:" }, { "Show All", "", 0, "unhideAllApplications:" }, { 0 }, { "Quit System Information", "q", 0, "terminate:" } }; Items(app, a, 6); }
	{ MI a[] = { { "Show System Report", "n", 0, "notAvailable:" }, { "Open\u2026", "o", 0, "notAvailable:" }, { 0 }, { "Close", "w", 0, "performClose:" }, { "Close All", "w", 2, "closeAll:" }, { "Save\u2026", "s", 0, "saveReport:" }, { 0 },
		{ "Refresh Information", "r", 0, "refresh:" }, { "Show Less Information", "", 0, "notAvailable:" }, { 0 }, { "Send to Apple\u2026", "", 0, "notAvailable:" }, { "Speak Serial Number", "4", 0, "notAvailable:" }, { 0 }, { "Print\u2026", "p", 0, "print:" } }; Items(file, a, 14); }
	{ MI a[] = { { "Cut", "x", 0, "cut:" }, { "Copy", "c", 0, "copy:" }, { "Paste", "v", 0, "paste:" }, { "Delete", "", 0, "delete:" }, { "Select All", "a", 0, "selectAll:" }, { 0 }, { "Find", "", 0, "notAvailable:" }, { 0 }, { "AutoFill", "", 0, "notAvailable:" }, { "Start Dictation\u2026", "", 0, "notAvailable:" }, { "Emoji & Symbols", "", 0, "orderFrontCharacterPalette:" } }; Items(edit, a, 11); }
	{ MI a[] = { { "Minimize", "m", 0, "performMiniaturize:" }, { "Minimize All", "m", 2, "miniaturizeAll:" }, { "Zoom", "", 0, "performZoom:" }, { "Fill", "", 0, "notAvailable:" }, { "Center", "", 0, "notAvailable:" }, { "Enter Full Screen", "f", 4, "toggleFullScreen:" }, { 0 }, { "About This Mac", "i", 0, "notAvailable:" }, { 0 }, { "Bring All to Front", "", 0, "arrangeInFront:" } }; Items(win, a, 10); }
	NSApp.windowsMenu = win; NSApp.helpMenu = help;
	{ MI a[] = { { "System Information Help", "", 0, "showHelp:" } }; Items(help, a, 1); }
}
- (void)closeAll: (id)s { for (NSWindow *w in NSApp.windows) [w performClose: nil]; }
- (void)notAvailable: (id)s {}
- (BOOL)validateMenuItem: (NSMenuItem *)m { return m.action != @selector(notAvailable:); }
- (void)refresh: (id)s { [self.cache removeAllObjects]; [self outlineViewSelectionDidChange: nil]; }
- (void)saveReport: (id)s {
	NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = [self.reportTitle ?: @"Report" stringByAppendingString: @".txt"];
	[p beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse r) {
		if (r != NSModalResponseOK) return; NSMutableString *t = [NSMutableString string];
		for (NSArray *row in self.rows) [t appendFormat: @"%*s%@%@\n", [row[2] intValue] > 0 ? [row[2] intValue] * 4 : 0, "", row[0], [row[1] length] ? [@" " stringByAppendingString: row[1]] : @""];
		[t writeToURL: p.URL atomically: YES encoding: NSUTF8StringEncoding error: nil];
	}];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.cache = [NSMutableDictionary dictionary]; self.sections = Sections(); [self buildMenus];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 910, 570) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"System Information"; self.win.minSize = NSMakeSize(640, 400); self.win.releasedWhenClosed = NO; 
	NSSplitViewController *sv = [NSSplitViewController new];
	NSScrollView *sc = [NSScrollView new]; self.side = [NSOutlineView new]; self.side.headerView = nil; self.side.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; [self.side addTableColumn: c]; self.side.outlineTableColumn = c; self.side.dataSource = self; self.side.delegate = self; sc.documentView = self.side; sc.hasVerticalScroller = YES;
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sc;
	self.list = [NSTableView new]; self.list.dataSource = self; self.list.delegate = self; self.list.usesAlternatingRowBackgroundColors = YES; self.list.columnAutoresizingStyle = NSTableViewUniformColumnAutoresizingStyle;
	self.listScroll = [NSScrollView new]; self.listScroll.documentView = self.list; self.listScroll.hasVerticalScroller = YES; self.listScroll.hidden = YES;
	self.detail = [NSTableView new]; self.detail.headerView = nil; self.detail.dataSource = self; self.detail.delegate = self; self.detail.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone; self.detail.rowHeight = 13; self.detail.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
	NSTableColumn *k = [[NSTableColumn alloc] initWithIdentifier: @"k"]; k.width = 150; [self.detail addTableColumn: k]; NSTableColumn *v = [[NSTableColumn alloc] initWithIdentifier: @"v"]; v.width = 300; [self.detail addTableColumn: v];
	self.detailScroll = [NSScrollView new]; self.detailScroll.documentView = self.detail; self.detailScroll.hasVerticalScroller = YES; self.detailScroll.drawsBackground = NO;
	NSView *holder = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 680, 600)]; self.holder = holder;
	self.status = [NSTextField labelWithString: @""]; self.status.font = [NSFont systemFontOfSize: 11]; self.status.textColor = NSColor.secondaryLabelColor; [holder addSubview: self.status]; [holder addSubview: self.listScroll]; [holder addSubview: self.detailScroll]; holder.autoresizesSubviews = YES; self.listScroll.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; self.detailScroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.status.autoresizingMask = NSViewWidthSizable;
	NSViewController *detVC = [NSViewController new]; detVC.view = holder;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 180; si.maximumThickness = 320;
	[sv addSplitViewItem: si]; [sv addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: detVC]];
	self.win.contentViewController = sv; [self.win setContentSize: NSMakeSize(910, 570)]; [self.win center];
	[self.side reloadData]; [self.side expandItem: nil expandChildren: YES]; [self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: 1] byExtendingSelection: NO];
	[self.win makeKeyAndOrderFront: nil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ NSRect f = self.win.frame; f.origin.y += f.size.height - 602; f.size = NSMakeSize(910, 602); [self.win setFrame: f display: YES]; }); [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {
			int bad = 0; for (NSString *t in @[ @"SPHardwareDataType", @"SPStorageDataType", @"SPSoftwareDataType" ]) { NSArray *r = Report(t); printf("%s: %lu item(s)\n", t.UTF8String, (unsigned long)r.count); if (!r.count) bad++; }
			return bad;
		}
		NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyRegular;
		SIApp *d = [SIApp new]; a.delegate = d; [a run];
	}
	return 0;
}
