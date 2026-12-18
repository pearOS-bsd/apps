/* Folder Actions Setup (com.apple.FolderActionsSetup 1.2 / 39) on the Mac's AppKit.  Window 480 x 378: the Enable Folder Actions box, the table of
 * folders with actions (On, Folders with Actions) and the table of their scripts (On, Script), the + / - segments, Show Folder and Edit Script:
 * measured on the Mac VM (macOS 26.7.2).  Original strings: "Do you really want to delete this Folder Action and its list of attached scripts?",
 * "Detach Script from Folder Action", "Edit Script"; the store is com.apple.FolderActionsDispatcher (folderActionsEnabled, folderActions), which the
 * program reads and writes through System Events' folder action suite (the same store Apple's program uses), so nothing is kept of our own.
 * Written for pearOS (docs/development/apps/folderactionssetup.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#import "../../common/QuickMenu.h"

static NSAppleEventDescriptor *SE(NSString *body, NSString *err) {
	NSString *src = [NSString stringWithFormat: @"tell application \"System Events\"\n%@\nend tell", body]; NSDictionary *e = nil;
	NSAppleEventDescriptor *d = [[[NSAppleScript alloc] initWithSource: src] executeAndReturnError: &e]; if (!d && err) NSLog(@"%@: %@", err, e[NSAppleScriptErrorMessage]); return d;
}
static NSString *Q(NSString *s) { return [[s stringByReplacingOccurrencesOfString: @"\\" withString: @"\\\\"] stringByReplacingOccurrencesOfString: @"\"" withString: @"\\\""]; }

/* the list and the buttons of the script sheet */
@interface FASheetList : NSObject <NSTableViewDataSource, NSTableViewDelegate> @property (strong) NSArray *names; @property (strong) NSWindow *sheet, *parent; @property (strong) NSTableView *table; @property (copy) void (^done)(NSInteger); @end
@implementation FASheetList
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return self.names.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r { return self.names[r]; }
- (void)end { [self.parent endSheet: self.sheet]; [self.sheet orderOut: nil]; }
- (void)cancel: (id)s { [self end]; }
- (void)attach: (id)s { NSInteger r = self.table.selectedRow; [self end]; if (self.done) self.done(r); }
@end

@interface FAApp : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSWindow *win; @property (strong) NSButton *enable, *show, *edit; @property (strong) NSTableView *fTable, *sTable; @property (strong) NSSegmentedControl *fSeg, *sSeg;
@property (strong) NSMutableArray<NSDictionary *> *folders, *scripts; @property (strong) FASheetList *sheetList;
@end

@implementation FAApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Folder Actions Setup", @[ @[ @"File", @"New", @"Open…", @"Open Recent", @"-", @"Close|performClose:|w", @"Close All|closeAll:|~w", @"Save…", @"Save As…", @"-", @"Page Setup…", @"Print…|print:|p" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a" ],
		@[ @"Format", @"Font", @"Text" ], @[ @"View", @"Show Toolbar", @"Customize Toolbar…" ] ], @"Folder Actions Setup Help", self);
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 480, 378) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Folder Actions Setup"; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(480, 300); self.win = w; NSView *c = w.contentView; NSRect cb = c.bounds;
	self.enable = [NSButton checkboxWithTitle: @"Enable Folder Actions" target: self action: @selector(toggleEnable:)]; self.enable.frame = NSMakeRect(20, cb.size.height - 47, 220, 18); self.enable.autoresizingMask = NSViewMinYMargin; [c addSubview: self.enable];
	CGFloat h = cb.size.height - 62 - 48;
	self.fTable = [self tableIn: c frame: NSMakeRect(20, 48, 220, h) cols: @[ @[ @"on", @"On", @(36) ], @[ @"name", @"Folders with Actions", @(170) ] ]]; self.sTable = [self tableIn: c frame: NSMakeRect(246, 48, 214, h) cols: @[ @[ @"on", @"On", @(36) ], @[ @"name", @"Script", @(170) ] ]];
	self.fSeg = [self segIn: c x: 20 action: @selector(fSeg:)]; self.sSeg = [self segIn: c x: 246 action: @selector(sSeg:)];
	self.show = [NSButton buttonWithTitle: @"Show Folder" target: self action: @selector(showFolder:)]; self.show.frame = NSMakeRect(74, 12, 102, 28); self.show.controlSize = NSControlSizeSmall; self.show.font = [NSFont systemFontOfSize: 11]; self.show.autoresizingMask = NSViewMaxYMargin; [c addSubview: self.show];
	self.edit = [NSButton buttonWithTitle: @"Edit Script" target: self action: @selector(editScript:)]; self.edit.frame = NSMakeRect(301, 12, 88, 28); self.edit.font = [NSFont systemFontOfSize: 11]; self.edit.autoresizingMask = NSViewMaxYMargin; [c addSubview: self.edit];
	[self reload]; NSRect sf = NSScreen.screens[0].frame; [w setFrame: NSMakeRect(129, NSMaxY(sf) - 276 - 378, 480, 378) display: YES]; [w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSTableView *)tableIn: (NSView *)c frame: (NSRect)f cols: (NSArray *)cols {
	NSTableView *tv = [NSTableView new]; for (NSArray *k in cols) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: k[0]]; col.title = k[1]; col.width = [k[2] doubleValue]; if (![k[0] isEqual: @"on"]) col.editable = NO; if ([k[0] isEqual: @"on"]) { NSButtonCell *bc = [NSButtonCell new]; bc.buttonType = NSButtonTypeSwitch; bc.title = @""; col.dataCell = bc; col.resizingMask = NSTableColumnNoResizing; } [tv addTableColumn: col]; }
	tv.dataSource = self; tv.delegate = self; tv.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; tv.allowsMultipleSelection = NO;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: f]; sv.documentView = tv; sv.hasVerticalScroller = YES; sv.autohidesScrollers = YES; sv.borderType = NSBezelBorder; sv.autoresizingMask = NSViewHeightSizable | (f.origin.x > 100 ? NSViewMinXMargin | NSViewWidthSizable : NSViewWidthSizable); if (f.origin.x > 100) sv.autoresizingMask = NSViewHeightSizable | NSViewWidthSizable; [c addSubview: sv]; return tv;
}
- (NSSegmentedControl *)segIn: (NSView *)c x: (CGFloat)x action: (SEL)a {
	NSSegmentedControl *s = [NSSegmentedControl segmentedControlWithLabels: @[ @"+", @"−" ] trackingMode: NSSegmentSwitchTrackingMomentary target: self action: a]; s.segmentStyle = NSSegmentStyleSmallSquare; s.frame = NSMakeRect(x, 16, 56, 20); s.autoresizingMask = NSViewMaxYMargin; [c addSubview: s]; return s;
}
- (void)reload {
	NSAppleEventDescriptor *en = SE(@"return folder actions enabled", @"enabled"); self.enable.state = en.booleanValue ? NSControlStateValueOn : NSControlStateValueOff;
	NSMutableArray *fa = [NSMutableArray array]; NSAppleEventDescriptor *d = SE(@"set r to {}\nrepeat with f in folder actions\nset end of r to {name of f, path of f, enabled of f}\nend repeat\nreturn r", @"list");
	for (NSInteger i = 1; i <= d.numberOfItems; i++) { NSAppleEventDescriptor *t = [d descriptorAtIndex: i]; [fa addObject: @{ @"name": [t descriptorAtIndex: 1].stringValue ?: @"", @"path": [t descriptorAtIndex: 2].stringValue ?: @"", @"on": @([t descriptorAtIndex: 3].booleanValue) }]; }
	self.folders = fa; [self.fTable reloadData]; [self loadScripts]; [self updateButtons];
}
- (void)loadScripts {
	NSInteger r = self.fTable.selectedRow; NSMutableArray *sc = [NSMutableArray array];
	if (r >= 0 && r < (NSInteger)self.folders.count) {
		NSAppleEventDescriptor *d = SE([NSString stringWithFormat: @"set r to {}\nrepeat with s in scripts of folder action %ld\nset end of r to {name of s, path of s, enabled of s}\nend repeat\nreturn r", (long)r + 1], @"scripts");
		for (NSInteger i = 1; i <= d.numberOfItems; i++) { NSAppleEventDescriptor *t = [d descriptorAtIndex: i]; [sc addObject: @{ @"name": [t descriptorAtIndex: 1].stringValue ?: @"", @"path": [t descriptorAtIndex: 2].stringValue ?: @"", @"on": @([t descriptorAtIndex: 3].booleanValue) }]; }
	}
	self.scripts = sc; [self.sTable reloadData];
}
- (void)updateButtons { BOOL f = self.fTable.selectedRow >= 0, s = self.sTable.selectedRow >= 0; self.show.enabled = f; [self.fSeg setEnabled: f forSegment: 1]; self.sSeg.enabled = f; [self.sSeg setEnabled: s forSegment: 1]; self.edit.enabled = s; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return t == self.fTable ? self.folders.count : self.scripts.count; }
- (id)tableView: (NSTableView *)t objectValueForTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	NSDictionary *e = (t == self.fTable ? self.folders : self.scripts)[r]; return [c.identifier isEqual: @"on"] ? e[@"on"] : e[@"name"];
}
- (void)tableView: (NSTableView *)t setObjectValue: (id)v forTableColumn: (NSTableColumn *)c row: (NSInteger)r {
	if (![c.identifier isEqual: @"on"]) return; BOOL on = [v boolValue];
	if (t == self.fTable) SE([NSString stringWithFormat: @"set enabled of folder action %ld to %@", (long)r + 1, on ? @"true" : @"false"], @"set"); else SE([NSString stringWithFormat: @"set enabled of script %ld of folder action %ld to %@", (long)r + 1, (long)self.fTable.selectedRow + 1, on ? @"true" : @"false"], @"set");
	[self reload];
}
- (void)tableViewSelectionDidChange: (NSNotification *)n { if (n.object == self.fTable) [self loadScripts]; [self updateButtons]; }
- (void)toggleEnable: (NSButton *)b { SE([NSString stringWithFormat: @"set folder actions enabled to %@", b.state == NSControlStateValueOn ? @"true" : @"false"], @"enable"); }
- (void)fSeg: (NSSegmentedControl *)s {
	if (s.selectedSegment == 0) {
		NSOpenPanel *p = [NSOpenPanel openPanel]; p.canChooseDirectories = YES; p.canChooseFiles = NO; /* measured: a plain open panel sheet, buttons Cancel and Open; the script sheet follows Open at once */
		[p beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse r) { if (r != NSModalResponseOK) return; SE([NSString stringWithFormat: @"make new folder action with properties {path:\"%@\"}", Q(p.URL.path)], @"add folder"); [self reload];
		NSInteger i = self.folders.count; if (i > 0) { [self.fTable selectRowIndexes: [NSIndexSet indexSetWithIndex: i - 1] byExtendingSelection: NO]; dispatch_async(dispatch_get_main_queue(), ^{ [self addScript]; }); } }];
	} else {
		NSInteger r = self.fTable.selectedRow; if (r < 0) return;
		NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleCritical; a.messageText = @"Delete Folder Action"; a.informativeText = @"Do you really want to delete this Folder Action and its list of attached scripts?"; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; /* measured on the original */
		[a beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse resp) { if (resp == NSAlertFirstButtonReturn) { SE([NSString stringWithFormat: @"delete folder action %ld", (long)r + 1], @"delete"); [self reload]; } }];
	}
}
- (void)sSeg: (NSSegmentedControl *)s {
	if (s.selectedSegment == 0) { [self addScript]; return; }
	NSInteger r = self.sTable.selectedRow, f = self.fTable.selectedRow; if (r < 0 || f < 0) return;
	NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleCritical; a.messageText = @"Detach Script from Folder Action"; a.informativeText = @"Do you really want to detach this Script from the Folder Action?"; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; /* measured on the original */
	[a beginSheetModalForWindow: self.win completionHandler: ^(NSModalResponse resp) { if (resp != NSAlertFirstButtonReturn) return; SE([NSString stringWithFormat: @"delete script %ld of folder action %ld", (long)r + 1, (long)f + 1], @"detach"); NSInteger keep = f; [self reload]; [self.fTable selectRowIndexes: [NSIndexSet indexSetWithIndex: keep] byExtendingSelection: NO]; }];
}
- (void)addScript {
	NSInteger f = self.fTable.selectedRow; if (f < 0) return; NSMutableArray *found = [NSMutableArray array];
	for (NSString *dir in @[ @"/Library/Scripts/Folder Action Scripts", [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Scripts/Folder Action Scripts"] ])
		for (NSString *n in [NSFileManager.defaultManager contentsOfDirectoryAtPath: dir error: nil] ?: @[]) if (![n hasPrefix: @"."]) [found addObject: [dir stringByAppendingPathComponent: n]];
	/* measured on the original: a sheet 331 wide, "Choose a Script to Attach:", a bordered list of the script file names (with extension, sorted without regard to case), buttons Cancel and Attach (default) */
	[found sortUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { return [x.lastPathComponent localizedCaseInsensitiveCompare: y.lastPathComponent]; }];
	NSWindow *sh = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 331, 365) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; NSView *c = sh.contentView;
	NSTextField *lb = [NSTextField labelWithString: @"Choose a Script to Attach:"]; lb.frame = NSMakeRect(19, 322, 290, 17); [c addSubview: lb];
	NSTableView *tv = [NSTableView new]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"s"]; col.width = 280; col.editable = NO; [tv addTableColumn: col]; tv.headerView = nil; tv.rowHeight = 19; tv.intercellSpacing = NSMakeSize(0, 0); tv.style = NSTableViewStylePlain; tv.focusRingType = NSFocusRingTypeDefault; tv.usesAlternatingRowBackgroundColors = NO;
	FASheetList *dl = [FASheetList new]; dl.names = [found valueForKey: @"lastPathComponent"]; tv.dataSource = dl; tv.delegate = dl; [tv reloadData]; if (found.count) [tv selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(16, 47, 299, 266)]; sv.documentView = tv; sv.hasVerticalScroller = YES; sv.autohidesScrollers = YES; sv.borderType = NSBezelBorder; [c addSubview: sv];
	NSButton *cancel = [NSButton buttonWithTitle: @"Cancel" target: nil action: nil]; cancel.frame = NSMakeRect(168, 10, 68, 28); cancel.keyEquivalent = @"\033"; NSButton *ok = [NSButton buttonWithTitle: @"Attach" target: nil action: nil]; ok.frame = NSMakeRect(246, 10, 68, 28); ok.keyEquivalent = @"\r"; [c addSubview: cancel]; [c addSubview: ok];
	self.sheetList = dl; dl.sheet = sh; dl.parent = self.win; cancel.target = dl; cancel.action = @selector(cancel:); ok.target = dl; ok.action = @selector(attach:); tv.doubleAction = @selector(attach:); tv.target = dl; dl.table = tv;
	NSInteger f2 = f; dl.done = ^(NSInteger row) { if (row < 0 || row >= (NSInteger)found.count) return; NSString *path = found[row];
	SE([NSString stringWithFormat: @"make new script at end of scripts of folder action %ld with properties {path:((POSIX file \"%@\") as text)}", (long)f2 + 1, Q(path)], @"attach"); [self reload]; [self.fTable selectRowIndexes: [NSIndexSet indexSetWithIndex: f2] byExtendingSelection: NO]; };
	[self.win beginSheet: sh completionHandler: nil];
}
- (void)showFolder: (id)s { NSInteger r = self.fTable.selectedRow; if (r >= 0) [NSWorkspace.sharedWorkspace selectFile: self.folders[r][@"path"] inFileViewerRootedAtPath: @""]; }
- (void)editScript: (id)s { NSInteger r = self.sTable.selectedRow; if (r >= 0) [NSWorkspace.sharedWorkspace openURL: [NSURL fileURLWithPath: self.scripts[r][@"path"]]]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { NSAppleEventDescriptor *d = SE(@"return folder actions enabled", @"selftest"); printf("folder actions enabled: %s\n", d ? (d.booleanValue ? "yes" : "no") : "no answer"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; FAApp *d = [FAApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
