/* Disk Utility (com.apple.DiskUtility): our version.  READ-ONLY: it lists the disks and volumes and shows their properties; it never formats, partitions, restores,
 * repairs, mounts or unmounts anything (owner rule: no program of ours writes to a disk).  Data: `diskutil list -plist` and `diskutil info -plist` where they exist (a Mac),
 * otherwise statfs(2) over the mounted file systems (pearOS).  Layout and menus follow the program of macOS 26 (docs/development/apps/diskutility.md). */
#import <Cocoa/Cocoa.h>
#include <sys/param.h>
#include <sys/mount.h>

#pragma mark - model

@interface DUNode : NSObject
@property (copy) NSString *name, *ident, *kind, *fs, *mount, *conn, *device, *section; /* section: Internal, External, Disk Images */
@property (assign) unsigned long long size, used, avail;
@property (assign) BOOL isDevice, mounted;
@property (strong) NSMutableArray<DUNode *> *children;
@end
@implementation DUNode
- (instancetype)init { if ((self = [super init])) _children = [NSMutableArray array]; return self; }
@end

static NSDictionary *RunPlist(NSArray *args) {
	NSString *tool = @"/usr/sbin/diskutil";
	if (![[NSFileManager defaultManager] isExecutableFileAtPath: tool]) return nil;
	NSTask *t = [NSTask new]; t.launchPath = tool; t.arguments = args;
	NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = [NSPipe pipe];
	@try { [t launch]; } @catch (id e) { return nil; }
	NSData *d = [[p fileHandleForReading] readDataToEndOfFile]; [t waitUntilExit];
	if (!d.length) return nil;
	id o = [NSPropertyListSerialization propertyListWithData: d options: 0 format: nil error: nil];
	return [o isKindOfClass: [NSDictionary class]] ? o : nil;
}
static NSString *ConnName(NSDictionary *i) {
	NSString *b = i[@"BusProtocol"]; if (!b.length) return i[@"Internal"] ? @"Internal" : @"";
	return b;
}
static NSString *SectionOf(NSDictionary *i) {
	if ([i[@"BusProtocol"] isEqual: @"Disk Image"]) return @"Disk Images";
	return [i[@"Internal"] boolValue] ? @"Internal" : @"External";
}
static DUNode *NodeFromInfo(NSString *ident, BOOL isDevice, NSDictionary **raw) {
	NSDictionary *i = RunPlist(@[ @"info", @"-plist", ident ]); if (raw) *raw = i;
	DUNode *n = [DUNode new]; n.ident = ident; n.isDevice = isDevice;
	if (!i) { n.name = ident; n.kind = @""; return n; }
	NSString *vn = i[@"VolumeName"]; if (!vn.length) vn = i[@"MediaName"]; if (!vn.length) vn = ident;
	n.name = isDevice ? (i[@"MediaName"] ?: vn) : vn;
	n.fs = i[@"FilesystemUserVisibleName"] ?: i[@"FilesystemName"] ?: @"";
	n.mount = i[@"MountPoint"] ?: @""; n.mounted = n.mount.length > 0;
	n.size = [i[@"TotalSize"] ?: i[@"Size"] unsignedLongLongValue];
	n.avail = [i[@"APFSContainerFree"] ?: i[@"FreeSpace"] ?: i[@"VolumeFreeSpace"] unsignedLongLongValue];
	n.used = n.size >= n.avail ? n.size - n.avail : 0;
	if (i[@"CapacityInUse"]) n.used = [i[@"CapacityInUse"] unsignedLongLongValue];
	n.conn = ConnName(i); n.device = i[@"DeviceNode"] ?: [@"/dev/" stringByAppendingString: ident];
	n.section = SectionOf(i);
	if (isDevice) n.kind = [i[@"VirtualOrPhysical"] isEqual: @"Virtual"] ? @"Disk Image" : @"Physical Disk";
	else if ([i[@"APFSVolume"] boolValue] || [n.fs hasPrefix: @"APFS"]) n.kind = @"APFS Volume";
	else n.kind = @"Volume";
	return n;
}

static NSArray<DUNode *> *LoadDisks(void) {
	NSMutableArray *out = [NSMutableArray array];
	NSDictionary *l = RunPlist(@[ @"list", @"-plist" ]);
	if (l) {
		for (NSDictionary *d in l[@"AllDisksAndPartitions"]) {
			NSDictionary *raw = nil; DUNode *dev = NodeFromInfo(d[@"DeviceIdentifier"], YES, &raw);
			dev.size = [d[@"Size"] unsignedLongLongValue];
			for (NSDictionary *p in d[@"APFSVolumes"] ?: @[]) { DUNode *v = NodeFromInfo(p[@"DeviceIdentifier"], NO, NULL); v.section = dev.section; [dev.children addObject: v]; }
			for (NSDictionary *p in d[@"Partitions"] ?: @[]) {
				DUNode *v = NodeFromInfo(p[@"DeviceIdentifier"], NO, NULL); v.section = dev.section;
				if (!p[@"VolumeName"] && !v.mounted) v.name = p[@"Content"] ?: v.ident;
				[dev.children addObject: v];
			}
			[out addObject: dev];
		}
		return out;
	}
	struct statfs *fs; int n = getmntinfo(&fs, MNT_NOWAIT);        /* no diskutil: the mounted file systems, read only */
	for (int i = 0; i < n; i++) {
		NSString *from = @(fs[i].f_mntfromname);
		if (![from hasPrefix: @"/dev/"]) continue;
		DUNode *v = [DUNode new]; v.ident = [from lastPathComponent]; v.device = from; v.mount = @(fs[i].f_mntonname); v.mounted = YES;
		v.name = [v.mount isEqual: @"/"] ? @"Macintosh HD" : [v.mount lastPathComponent]; v.fs = @(fs[i].f_fstypename);
		v.kind = @"Volume"; v.conn = @"Internal"; v.section = @"Internal";
		v.size = (unsigned long long)fs[i].f_blocks * fs[i].f_bsize; v.avail = (unsigned long long)fs[i].f_bavail * fs[i].f_bsize; v.used = v.size - (unsigned long long)fs[i].f_bfree * fs[i].f_bsize;
		[out addObject: v];
	}
	return out;
}
static NSString *Bytes(unsigned long long b) {          /* the program shows decimal units (GB), like Finder */
	if (!b) return @"Zero bytes";
	NSByteCountFormatter *f = [NSByteCountFormatter new]; f.countStyle = NSByteCountFormatterCountStyleFile; return [f stringFromByteCount: (long long)b];
}

#pragma mark - capacity bar

@interface DUBar : NSView
@property (assign) double used;
@end
@implementation DUBar
- (void)drawRect: (NSRect)r {
	NSRect b = NSInsetRect(self.bounds, 0.5, 0.5);
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: b xRadius: 4 yRadius: 4];
	[[NSColor colorWithWhite: 0.5 alpha: 0.18] setFill]; [p fill];
	[NSGraphicsContext saveGraphicsState]; [p addClip];
	[[NSColor controlAccentColor] setFill]; NSRectFill(NSMakeRect(b.origin.x, b.origin.y, b.size.width * MIN(1, MAX(0, self.used)), b.size.height));
	[NSGraphicsContext restoreGraphicsState];
	[[NSColor colorWithWhite: 0.5 alpha: 0.35] setStroke]; [p stroke];
}
@end

#pragma mark - window

@interface DUApp : NSObject <NSApplicationDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSToolbarDelegate>
@property (strong) NSWindow *win;
@property (strong) NSOutlineView *side;
@property (strong) NSView *detail;
@property (strong) NSMutableArray *sections;       /* @[ @{name, items} ] */
@property (strong) NSArray<DUNode *> *disks;
@property (assign) BOOL showAll;
@end

static NSTextField *Label(NSString *s, CGFloat size, NSFontWeight w, NSColor *c) {
	NSTextField *t = [NSTextField labelWithString: s ?: @""]; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c ?: NSColor.labelColor; t.lineBreakMode = NSLineBreakByTruncatingTail; return t;
}

@implementation DUApp
- (NSArray *)flat { NSMutableArray *a = [NSMutableArray array]; for (DUNode *d in self.disks) { if (d.children.count) [a addObjectsFromArray: d.children]; else [a addObject: d]; } return a; }
- (void)rebuild {
	self.disks = LoadDisks();
	self.sections = [NSMutableArray array];
	for (NSString *s in @[ @"Internal", @"External", @"Disk Images" ]) {
		NSMutableArray *items = [NSMutableArray array];
		if (self.showAll) { for (DUNode *d in self.disks) if ([d.section isEqual: s] || (!d.section && [s isEqual: @"Internal"])) [items addObject: d]; }
		else for (DUNode *v in [self flat]) if ([v.section isEqual: s] || (!v.section && [s isEqual: @"Internal"])) [items addObject: v];
		if (items.count) [self.sections addObject: @{ @"name": s, @"items": items }];
	}
	[self.side reloadData]; [self.side expandItem: nil expandChildren: YES];
	if (self.side.selectedRow < 0) for (NSInteger r = 0; r < self.side.numberOfRows; r++) if ([[self.side itemAtRow: r] isKindOfClass: [DUNode class]]) { [self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: r] byExtendingSelection: NO]; break; }
	[self showNode: self.side.selectedRow >= 0 ? [self.side itemAtRow: self.side.selectedRow] : nil];
}
#pragma mark outline
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item {
	if (!item) return self.sections.count; if ([item isKindOfClass: [NSDictionary class]]) return [item[@"items"] count]; return self.showAll ? [(DUNode *)item children].count : 0;
}
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item {
	if (!item) return self.sections[i]; if ([item isKindOfClass: [NSDictionary class]]) return item[@"items"][i]; return [(DUNode *)item children][i];
}
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return [item isKindOfClass: [NSDictionary class]] || (self.showAll && [(DUNode *)item children].count); }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (id)item { return [item isKindOfClass: [NSDictionary class]]; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)item { return ![item isKindOfClass: [NSDictionary class]]; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	NSTableCellView *cell = [NSTableCellView new]; NSTextField *t; 
	if ([item isKindOfClass: [NSDictionary class]]) { t = [NSTextField labelWithString: item[@"name"]]; t.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; t.textColor = NSColor.secondaryLabelColor; }
	else {
		DUNode *n = item; t = [NSTextField labelWithString: n.name]; t.font = [NSFont systemFontOfSize: 13];
		NSImageView *iv = [NSImageView new]; iv.translatesAutoresizingMaskIntoConstraints = NO;
		if (@available(macOS 11.0, *)) { iv.image = [NSImage imageWithSystemSymbolName: n.isDevice ? @"internaldrive" : @"externaldrive" accessibilityDescription: nil]; }
		iv.contentTintColor = NSColor.secondaryLabelColor; [cell addSubview: iv]; cell.imageView = iv;
		[NSLayoutConstraint activateConstraints: @[ [iv.leadingAnchor constraintEqualToAnchor: cell.leadingAnchor constant: 2], [iv.centerYAnchor constraintEqualToAnchor: cell.centerYAnchor], [iv.widthAnchor constraintEqualToConstant: 17], [iv.heightAnchor constraintEqualToConstant: 17] ]];
	}
	t.translatesAutoresizingMaskIntoConstraints = NO; [cell addSubview: t]; cell.textField = t;
	[NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: cell.leadingAnchor constant: [item isKindOfClass: [NSDictionary class]] ? 0 : 25], [t.trailingAnchor constraintEqualToAnchor: cell.trailingAnchor], [t.centerYAnchor constraintEqualToAnchor: cell.centerYAnchor] ]];
	return cell;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { id it = self.side.selectedRow >= 0 ? [self.side itemAtRow: self.side.selectedRow] : nil; [self showNode: [it isKindOfClass: [DUNode class]] ? it : nil]; [self.win.toolbar validateVisibleItems]; }
- (DUNode *)selected { id it = self.side.selectedRow >= 0 ? [self.side itemAtRow: self.side.selectedRow] : nil; return [it isKindOfClass: [DUNode class]] ? it : nil; }
#pragma mark detail
- (NSArray *)rowsFor: (DUNode *)n {
	return @[ @[ @"Mount Point", n.mounted ? n.mount : @"Not mounted" ], @[ @"Type", n.kind ?: @"" ], @[ @"Capacity", Bytes(n.size) ], @[ @"Owners", @"Enabled" ],
		@[ @"Available", Bytes(n.avail) ], @[ @"Connection", n.conn.length ? n.conn : @"-" ], @[ @"Used", Bytes(n.used) ], @[ @"Device", n.ident ?: @"" ] ];
}
- (void)showNode: (DUNode *)n {
	for (NSView *v in [self.detail.subviews copy]) [v removeFromSuperview];
	if (!n) return;
	NSColor *g2 = NSColor.secondaryLabelColor;
	NSTextField *title = Label(n.name, 20, NSFontWeightBold, nil), *sub = Label([NSString stringWithFormat: @"%@%@%@", n.kind, n.fs.length ? @" \u2022 " : @"", n.fs], 13, NSFontWeightRegular, g2);
	NSTextField *cap = Label(Bytes(n.size), 16, NSFontWeightRegular, g2), *shared = Label(@"", 9, NSFontWeightRegular, g2);
	NSBox *capBox = [NSBox new]; capBox.boxType = NSBoxCustom; capBox.cornerRadius = 4; capBox.borderColor = NSColor.separatorColor; capBox.fillColor = NSColor.clearColor; capBox.borderWidth = 1; capBox.titlePosition = NSNoTitle; capBox.contentViewMargins = NSMakeSize(14, 6);
	cap.alignment = NSTextAlignmentCenter; capBox.contentView = cap;
	DUBar *bar = [DUBar new]; bar.used = n.size ? (double)n.used / n.size : 0;
	NSTextField *(^leg)(NSString *, NSString *) = ^NSTextField *(NSString *a, NSString *b) { NSTextField *t = [NSTextField labelWithString: [NSString stringWithFormat: @"%@\n%@", a, b]]; t.font = [NSFont systemFontOfSize: 11]; t.textColor = g2; return t; };
	NSTextField *u = leg(@"Used", Bytes(n.used)), *f = leg(@"Free", Bytes(n.avail));
	NSBox *tbl = [NSBox new]; tbl.boxType = NSBoxCustom; tbl.cornerRadius = 4; tbl.borderColor = NSColor.separatorColor; tbl.fillColor = NSColor.clearColor; tbl.titlePosition = NSNoTitle; tbl.contentViewMargins = NSZeroSize;
	NSGridView *g = [NSGridView gridViewWithNumberOfColumns: 4 rows: 0]; g.columnSpacing = 10; g.rowSpacing = 12; g.translatesAutoresizingMaskIntoConstraints = NO;
	NSArray *rows = [self rowsFor: n];
	for (NSUInteger i = 0; i + 1 < rows.count; i += 2) {
		NSTextField *l1 = Label([rows[i][0] stringByAppendingString: @":"], 12, NSFontWeightRegular, g2), *v1 = Label(rows[i][1], 12, NSFontWeightRegular, nil);
		NSTextField *l2 = Label([rows[i + 1][0] stringByAppendingString: @":"], 12, NSFontWeightRegular, g2), *v2 = Label(rows[i + 1][1], 12, NSFontWeightRegular, nil);
		v1.alignment = v2.alignment = NSTextAlignmentRight; [g addRowWithViews: @[ l1, v1, l2, v2 ]];
	}
	[g columnAtIndex: 1].xPlacement = NSGridCellPlacementTrailing; [g columnAtIndex: 3].xPlacement = NSGridCellPlacementTrailing;
	[tbl.contentView addSubview: g];
	[NSLayoutConstraint activateConstraints: @[ [g.leadingAnchor constraintEqualToAnchor: tbl.contentView.leadingAnchor constant: 10], [g.trailingAnchor constraintEqualToAnchor: tbl.contentView.trailingAnchor constant: -10], [g.topAnchor constraintEqualToAnchor: tbl.contentView.topAnchor constant: 10], [g.bottomAnchor constraintEqualToAnchor: tbl.contentView.bottomAnchor constant: -10] ]];
	NSImageView *ic = [NSImageView new]; ic.translatesAutoresizingMaskIntoConstraints = NO; if (@available(macOS 11.0, *)) { ic.image = [NSImage imageWithSystemSymbolName: n.isDevice ? @"internaldrive.fill" : @"externaldrive.fill" accessibilityDescription: nil]; ic.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 52 weight: NSFontWeightRegular]; } ic.contentTintColor = NSColor.secondaryLabelColor; [self.detail addSubview: ic];
	[NSLayoutConstraint activateConstraints: @[ [ic.leadingAnchor constraintEqualToAnchor: self.detail.leadingAnchor constant: 32], [ic.topAnchor constraintEqualToAnchor: self.detail.topAnchor constant: 68], [ic.widthAnchor constraintEqualToConstant: 64], [ic.heightAnchor constraintEqualToConstant: 64] ]];
	(void)shared;
	for (NSView *v in @[ title, sub, capBox, bar, u, f, tbl ]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.detail addSubview: v]; }
	CGFloat m = 32;
	[NSLayoutConstraint activateConstraints: @[
		[title.topAnchor constraintEqualToAnchor: self.detail.topAnchor constant: 78], [title.leadingAnchor constraintEqualToAnchor: self.detail.leadingAnchor constant: 110], [title.trailingAnchor constraintLessThanOrEqualToAnchor: capBox.leadingAnchor constant: -12],
		[sub.topAnchor constraintEqualToAnchor: title.bottomAnchor constant: 2], [sub.leadingAnchor constraintEqualToAnchor: title.leadingAnchor],
		[capBox.topAnchor constraintEqualToAnchor: self.detail.topAnchor constant: 78], [capBox.trailingAnchor constraintEqualToAnchor: self.detail.trailingAnchor constant: -m],
		[bar.topAnchor constraintEqualToAnchor: self.detail.topAnchor constant: 200], [bar.leadingAnchor constraintEqualToAnchor: self.detail.leadingAnchor constant: m], [bar.trailingAnchor constraintEqualToAnchor: self.detail.trailingAnchor constant: -m], [bar.heightAnchor constraintEqualToConstant: 24],
		[u.topAnchor constraintEqualToAnchor: bar.bottomAnchor constant: 8], [u.leadingAnchor constraintEqualToAnchor: bar.leadingAnchor],
		[f.topAnchor constraintEqualToAnchor: bar.bottomAnchor constant: 8], [f.centerXAnchor constraintEqualToAnchor: bar.centerXAnchor constant: 150],
		[tbl.topAnchor constraintEqualToAnchor: u.bottomAnchor constant: 28], [tbl.leadingAnchor constraintEqualToAnchor: bar.leadingAnchor], [tbl.trailingAnchor constraintEqualToAnchor: bar.trailingAnchor] ]];
}
#pragma mark toolbar
static NSArray *kTool(void) { return @[ @"View", @"Volume", @"First Aid", @"Partition", @"Erase", @"Restore", @"Unmount", @"Info" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [kTool() arrayByAddingObjectsFromArray: @[ NSToolbarFlexibleSpaceItemIdentifier, NSToolbarSpaceItemIdentifier ]]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"View", NSToolbarFlexibleSpaceItemIdentifier, @"Volume", @"First Aid", @"Partition", @"Erase", @"Restore", @"Unmount", @"Info" ]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)ident willBeInsertedIntoToolbar: (BOOL)flag {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident]; it.label = ident; it.paletteLabel = ident; it.toolTip = ident;
	NSDictionary *sym = @{ @"View": @"sidebar.left", @"Volume": @"plus.circle", @"First Aid": @"stethoscope", @"Partition": @"chart.pie", @"Erase": @"eraser", @"Restore": @"arrow.counterclockwise", @"Unmount": @"eject", @"Info": @"info.circle" };
	if (@available(macOS 11.0, *)) it.image = [NSImage imageWithSystemSymbolName: sym[ident] accessibilityDescription: ident];
	it.target = self; it.action = @selector(toolAction:); it.tag = (NSInteger)[kTool() indexOfObject: ident]; return it;
}
- (BOOL)validateToolbarItem: (NSToolbarItem *)it { return [it.itemIdentifier isEqual: @"View"] || [it.itemIdentifier isEqual: @"Info"] ? YES : self.selected != nil && NO; }
- (void)toolAction: (NSToolbarItem *)it {
	if ([it.itemIdentifier isEqual: @"View"]) { [self toggleView: nil]; return; }
	if ([it.itemIdentifier isEqual: @"Info"]) { [self getInfo: nil]; return; }
}
- (void)toggleView: (id)s { self.showAll = !self.showAll; [self rebuild]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m {
	if (m.action == @selector(showOnlyVolumes:)) { m.state = self.showAll ? NSControlStateValueOff : NSControlStateValueOn; return YES; }
	if (m.action == @selector(showAllDevices:)) { m.state = self.showAll ? NSControlStateValueOn : NSControlStateValueOff; return YES; }
	if (m.action == @selector(toggleView:)) return YES;
	if (m.action == @selector(getInfo:)) return self.selected != nil;
	if (m.action == @selector(notAvailable:)) return NO;
	return YES;
}
- (void)notAvailable: (id)s {}
- (void)getInfo: (id)s {
	DUNode *n = self.selected; if (!n) return;
	NSAlert *a = [NSAlert new]; a.messageText = n.name; NSMutableString *t = [NSMutableString string];
	for (NSArray *r in [self rowsFor: n]) [t appendFormat: @"%@: %@\n", r[0], r[1]];
	a.informativeText = t; [a addButtonWithTitle: @"Done"]; [a beginSheetModalForWindow: self.win completionHandler: nil];
}
- (void)refresh: (id)s { [self rebuild]; }
- (void)openImage: (id)s {   /* a disk image is only looked at: nothing is attached */
	NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedContentTypes = @[]; p.message = @"Choose a disk image";
	[p beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse r) {}];
}
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { return YES; }

#pragma mark start
typedef struct { const char *title, *key; int flags; const char *sel; } MI;  /* flags: 1 shift, 2 option, 4 control */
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
	NSMenu *app = Sub(bar, @"Disk Utility"), *file = Sub(bar, @"File"), *edit = Sub(bar, @"Edit"), *img = Sub(bar, @"Images"), *view = Sub(bar, @"View"), *win = Sub(bar, @"Window"), *help = Sub(bar, @"Help");
	{ MI a[] = { { "About Disk Utility", "", 0, "orderFrontStandardAboutPanel:" }, { 0 } }; Items(app, a, 2); }
	NSApp.servicesMenu = Sub(app, @"Services");
	{ MI a[] = { { 0 }, { "Hide Disk Utility", "h", 0, "hide:" }, { "Hide Others", "h", 2, "hideOtherApplications:" }, { "Show All", "", 0, "unhideAllApplications:" }, { 0 }, { "Quit Disk Utility", "q", 0, "terminate:" } }; Items(app, a, 6); }
	NSMenu *ni = Sub(file, @"New Image"); { MI a[] = { { "Blank Image\u2026", "n", 0, "notAvailable:" }, { "Image from Folder\u2026", "n", 1, "notAvailable:" } }; Items(ni, a, 2); }
	{ MI a[] = { { "Open Disk Image\u2026", "o", 0, "openImage:" }, { "Close", "w", 0, "performClose:" }, { "Close All", "w", 2, "closeAll:" }, { 0 }, { "Get Info", "i", 0, "getInfo:" }, { "Show in Finder", "", 0, "notAvailable:" }, { 0 }, { "Run First Aid...", "", 0, "notAvailable:" }, { 0 },
		{ "Rename", "", 0, "notAvailable:" }, { "Unmount", "", 0, "notAvailable:" }, { "Eject", "e", 0, "notAvailable:" }, { "Enable Journaling", "j", 0, "notAvailable:" }, { "Change Password...", "", 0, "notAvailable:" }, { 0 },
		{ "RAID Assistant...", "", 0, "notAvailable:" }, { "Restore...", "", 0, "notAvailable:" }, { "Partition...", "", 0, "notAvailable:" }, { "Erase...", "", 0, "notAvailable:" }, { "Convert to APFS\u2026", "", 0, "notAvailable:" }, { 0 }, { "Add APFS Volume\u2026", "", 0, "notAvailable:" }, { "Delete APFS Volume\u2026", "", 0, "notAvailable:" } }; Items(file, a, 23); }
	{ MI a[] = { { "Undo", "z", 0, "undo:" }, { "Redo", "z", 1, "redo:" }, { 0 }, { "Cut", "x", 0, "cut:" }, { "Copy", "c", 0, "copy:" }, { "Paste", "v", 0, "paste:" }, { "Delete", "", 0, "delete:" }, { "Select All", "a", 0, "selectAll:" }, { 0 } }; Items(edit, a, 9); }
	Stub(edit, @"Find", @[ @"Find\u2026", @"Find Next", @"Find Previous" ]); Stub(edit, @"Spelling and Grammar", @[ @"Show Spelling and Grammar", @"Check Document Now" ]); Stub(edit, @"Substitutions", @[ @"Show Substitutions" ]); Stub(edit, @"Transformations", @[ @"Make Upper Case", @"Make Lower Case", @"Capitalize" ]); Stub(edit, @"Speech", @[ @"Start Speaking", @"Stop Speaking" ]);
	{ MI a[] = { { 0 }, { "AutoFill", "", 0, "notAvailable:" }, { "Start Dictation\u2026", "", 0, "notAvailable:" }, { "Emoji & Symbols", "", 0, "orderFrontCharacterPalette:" } }; Items(edit, a, 4); }
	{ MI a[] = { { "Convert...", "", 0, "notAvailable:" }, { "Resize...", "", 0, "notAvailable:" }, { 0 }, { "Scan Image For Restore...", "", 0, "notAvailable:" } }; Items(img, a, 4); }
	{ MI a[] = { { "Show Only Volumes", "", 0, "showOnlyVolumes:" }, { "Show All Devices", "", 0, "showAllDevices:" }, { 0 }, { "Show APFS Snapshots", "", 0, "notAvailable:" }, { 0 }, { "Hide Sidebar", "s", 0, "toggleSidebar:" }, { 0 }, { "Hide Toolbar", "t", 2, "toggleToolbarShown:" }, { "Customize Toolbar\u2026", "", 0, "runToolbarCustomizationPalette:" }, { "Enter Full Screen", "f", 4, "toggleFullScreen:" } }; Items(view, a, 10); }
	{ MI a[] = { { "Minimize", "m", 0, "performMiniaturize:" }, { "Minimize All", "m", 2, "miniaturizeAll:" }, { 0 }, { "Bring All to Front", "", 0, "arrangeInFront:" } }; Items(win, a, 4); }
	NSApp.windowsMenu = win; NSApp.helpMenu = help;
	{ MI a[] = { { "Disk Utility Help", "?", 0, "showHelp:" } }; Items(help, a, 1); }
}
- (void)closeAll: (id)s { for (NSWindow *w in NSApp.windows) [w performClose: nil]; }
- (void)showOnlyVolumes: (id)s { if (self.showAll) [self toggleView: nil]; }
- (void)showAllDevices: (id)s { if (!self.showAll) [self toggleView: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self buildMenus];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 1107, 600) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Disk Utility"; self.win.minSize = NSMakeSize(640, 400); self.win.releasedWhenClosed = NO;
	
	NSSplitViewController *sv = [NSSplitViewController new];
	NSScrollView *sc = [NSScrollView new]; self.side = [NSOutlineView new]; self.side.headerView = nil; self.side.style = NSTableViewStyleSourceList;
	NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"c"]; [self.side addTableColumn: c]; self.side.outlineTableColumn = c;
	self.side.dataSource = self; self.side.delegate = self; self.side.rowHeight = 28; sc.documentView = self.side; sc.hasVerticalScroller = YES; sc.autohidesScrollers = YES; sc.drawsBackground = NO;
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sc;
	NSViewController *detVC = [NSViewController new]; self.detail = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 640, 600)]; detVC.view = self.detail;
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 180; si.maximumThickness = 320;
	[sv addSplitViewItem: si]; [sv addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: detVC]];
	self.win.contentViewController = sv; [self.win setContentSize: NSMakeSize(1107, 600)];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"DiskUtilityToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconAndLabel; self.win.toolbar = tb;
	self.win.toolbarStyle = NSWindowToolbarStyleUnified; [self rebuild]; [self.win center]; [self.win makeKeyAndOrderFront: nil]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ NSRect f = self.win.frame; f.origin.y += f.size.height - 600; f.size = NSMakeSize(1107, 600); [self.win setFrame: f display: YES]; }); [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {       /* CI: the listing works and no disk is touched */
			NSArray *d = LoadDisks(); printf("disks/volumes: %lu\n", (unsigned long)d.count);
			for (DUNode *n in d) printf("%s %s %s %llu\n", n.ident.UTF8String, n.name.UTF8String, n.kind.UTF8String, n.size);
			return d.count ? 0 : 1;
		}
		NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyRegular;
		DUApp *d = [DUApp new]; a.delegate = d; [a run];
	}
	return 0;
}
