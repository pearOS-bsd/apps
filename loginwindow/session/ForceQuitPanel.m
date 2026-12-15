/* The Force Quit panel of loginwindow (ProcessPanelController showForceQuitPanel): the applications of the session, "Force Quit"
 * ("Relaunch" for the Finder), a confirmation.  Sizes: the real window's accessibility tree, as in apps/topbar/ForceQuit.m. */
#import "SessionEvents.h"
#include <unistd.h>

@interface LWForceQuit : NSObject <NSTableViewDataSource, NSTableViewDelegate>
@end
@implementation LWForceQuit { NSPanel *win; NSTableView *table; NSButton *button; NSArray<NSRunningApplication *> *apps; NSTimer *timer; }
- (void)scan
{
	NSMutableArray *r = [NSMutableArray array];
	for (NSRunningApplication *a in [[NSWorkspace sharedWorkspace] runningApplications])
		if (a.activationPolicy == NSApplicationActivationPolicyRegular && a.processIdentifier != getpid()) [r addObject: a];
	/* by name, the Finder last (the order of the real panel) */
	[r sortUsingComparator: ^NSComparisonResult(NSRunningApplication *x, NSRunningApplication *y) {
		BOOL fx = [x.bundleIdentifier isEqual: @"com.apple.finder"], fy = [y.bundleIdentifier isEqual: @"com.apple.finder"];
		return fx != fy ? (fx ? NSOrderedDescending : NSOrderedAscending) : [x.localizedName caseInsensitiveCompare: y.localizedName]; }];
	NSInteger row = table.selectedRow;
	pid_t pid = row >= 0 && row < (NSInteger)apps.count ? apps[row].processIdentifier : -1;
	apps = r;
	[table reloadData];
	for (NSUInteger i = 0; i < apps.count; i++) if (apps[i].processIdentifier == pid) [table selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO];
	[self tableViewSelectionDidChange: [NSNotification notificationWithName: NSTableViewSelectionDidChangeNotification object: table]];
}
- (NSTextField *)label:(NSString *)s frame:(NSRect)f
{
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.frame = f; t.font = [NSFont systemFontOfSize: f.origin.x == 19 && f.origin.y > 100 ? 13 : 11]; t.selectable = NO;
	[win.contentView addSubview: t]; return t;
}
- (void)show
{
	if (!win) {
		win = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 370, 288) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO];
		win.title = @"Force Quit Applications"; win.releasedWhenClosed = NO; win.level = NSFloatingWindowLevel; win.hidesOnDeactivate = NO;
		[self label: @"If an app doesn’t respond for a while, select its name and click Force Quit." frame: NSMakeRect(19, 235, 332, 34)];
		NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(20, 60, 330, 168)]; sc.hasVerticalScroller = YES; sc.borderType = NSBezelBorder;
		table = [[NSTableView alloc] initWithFrame: sc.bounds]; table.rowHeight = 22; table.headerView = nil; table.allowsEmptySelection = YES;
		NSTableColumn *c = [[NSTableColumn alloc] initWithIdentifier: @"app"]; c.width = 310; [table addTableColumn: c];
		table.dataSource = self; table.delegate = self; sc.documentView = table; [win.contentView addSubview: sc];
		[self label: @"You can open this window by pressing Command-Option-Escape." frame: NSMakeRect(19, 17, 236, 28)];
		button = [NSButton buttonWithTitle: @"Force Quit" target: self action: @selector(forceQuit:)]; button.frame = NSMakeRect(262, 15, 94, 30); button.keyEquivalent = @"\r";
		[win.contentView addSubview: button];
	}
	NSRunningApplication *front = [NSWorkspace sharedWorkspace].menuBarOwningApplication;
	[self scan];
	if (!win.visible) {	/* the application that was in front is selected */
		for (NSUInteger i = 0; i < apps.count; i++) if (apps[i].processIdentifier == front.processIdentifier) [table selectRowIndexes: [NSIndexSet indexSetWithIndex: i] byExtendingSelection: NO];
		[win center];
	}
	[NSApp activateIgnoringOtherApps: YES];
	[win makeKeyAndOrderFront: nil];
	if (!timer) timer = [NSTimer scheduledTimerWithTimeInterval: 2 target: self selector: @selector(follow:) userInfo: nil repeats: YES];
}
- (void)follow:(NSTimer *)t { if (!win.visible) { [t invalidate]; timer = nil; return; } [self scan]; }
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return apps.count; }
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)r
{
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 22)];
	NSImageView *i = [NSImageView imageViewWithImage: apps[r].icon ?: [NSImage imageNamed: NSImageNameApplicationIcon]]; i.frame = NSMakeRect(2, 2, 18, 18);
	NSTextField *n = [NSTextField labelWithString: apps[r].localizedName ?: @""]; n.frame = NSMakeRect(26, 2, c.width - 28, 17);
	[v addSubview: i]; [v addSubview: n]; return v;
}
- (void)tableViewSelectionDidChange:(NSNotification *)n
{
	NSInteger r = table.selectedRow;
	BOOL finder = r >= 0 && r < (NSInteger)apps.count && [apps[r].bundleIdentifier isEqual: @"com.apple.finder"];
	button.title = finder ? @"Relaunch" : @"Force Quit";
	button.enabled = r >= 0;
}
- (void)forceQuit:(id)sender
{
	NSInteger r = table.selectedRow; if (r < 0 || r >= (NSInteger)apps.count) return;
	NSRunningApplication *app = apps[r];
	BOOL finder = [app.bundleIdentifier isEqual: @"com.apple.finder"];
	NSAlert *a = [[NSAlert alloc] init];
	a.messageText = [NSString stringWithFormat: @"Do you want to force %@ to quit?", app.localizedName];
	a.informativeText = @"You will lose any unsaved changes.";
	[a addButtonWithTitle: finder ? @"Relaunch" : @"Force Quit"];
	[a addButtonWithTitle: @"Cancel"];
	a.window.level = NSModalPanelWindowLevel;
	if ([a runModal] != NSAlertFirstButtonReturn) return;
	LWLog(@"force quit %@ (%d)", app.localizedName, app.processIdentifier);
	[app forceTerminate];	/* the Finder is started again by launchd (KeepAlive) */
	[self performSelector: @selector(scan) withObject: nil afterDelay: 0.5];
}
@end

void LWShowForceQuitPanel(void)
{
	static LWForceQuit *f; if (!f) f = [LWForceQuit new];
	[f show];
}
