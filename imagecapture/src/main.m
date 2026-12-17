/* Image Capture (com.apple.Image_Capture) as a program on the Mac's AppKit.  The original: a window of 800 x 480 (measured on the Mac VM, macOS
 * 26.7.2) with a source list on the left (sections DEVICES and SHARED, 240 points wide) and, on the right, the content of the selected camera or
 * scanner; with none selected it says "No camera or scanner selected." (the string of its storyboard).  Ours lists the devices ImageCaptureCore
 * reports (ICDeviceBrowser: local and shared cameras and scanners, the original's four browsing keys) and shows that sentence until one is
 * selected.  A device's pictures, the scan and the download controls are not written: the right pane then shows the device's name only.
 * Written for pearOS (docs/development/apps/imagecapture.md). */
#import <Cocoa/Cocoa.h>
#import <ImageCaptureCore/ImageCaptureCore.h>

static NSMenu *Sub(NSMenu *bar, NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
static NSMenuItem *Item(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f; return i; }
#define CMD NSEventModifierFlagCommand

@interface ICApp : NSObject <NSApplicationDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, ICDeviceBrowserDelegate>
@property (strong) NSWindow *win; @property (strong) NSSplitViewController *splitVC; @property (strong) NSOutlineView *outline; @property (strong) NSTextField *message;
@property (strong) ICDeviceBrowser *browser; @property (strong) NSMutableArray<ICDevice *> *local, *shared;
@end
@implementation ICApp
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSString *n = @"Image Capture"; NSMenu *a = Sub(bar, n);
	Item(a, [@"About " stringByAppendingString: n], @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
	Item(a, @"Settings…", nil, @",", CMD); [a addItem: NSMenuItem.separatorItem]; NSApp.servicesMenu = Sub(a, @"Services"); [a addItem: NSMenuItem.separatorItem];
	Item(a, [@"Hide " stringByAppendingString: n], @selector(hide:), @"h", CMD); Item(a, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | NSEventModifierFlagOption); Item(a, @"Show All", @selector(unhideAllApplications:), @"", 0);
	[a addItem: NSMenuItem.separatorItem]; Item(a, [@"Quit " stringByAppendingString: n], @selector(terminate:), @"q", CMD);
		NSMenu *e = Sub(bar, @"Edit"); Item(e, @"Undo", @selector(undo:), @"z", CMD); Item(e, @"Redo", @selector(redo:), @"Z", CMD); [e addItem: NSMenuItem.separatorItem];
	Item(e, @"Cut", @selector(cut:), @"x", CMD); Item(e, @"Copy", @selector(copy:), @"c", CMD); Item(e, @"Paste", @selector(paste:), @"v", CMD); Item(e, @"Select All", @selector(selectAll:), @"a", CMD);
	NSMenu *v = Sub(bar, @"View"); Item(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", CMD | NSEventModifierFlagControl);
	NSMenu *w = Sub(bar, @"Window"); Item(w, @"Minimize", @selector(performMiniaturize:), @"m", CMD); Item(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Item(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); NSApp.windowsMenu = w;
	NSMenu *h = Sub(bar, @"Help"); Item(h, [n stringByAppendingString: @" Help"], @selector(showHelp:), @"?", CMD); NSApp.helpMenu = h;
	NSApp.mainMenu = bar;
}
- (NSArray *)sectionRows: (id)section { return [section isEqual: @"DEVICES"] ? self.local : self.shared; }
- (NSInteger)outlineView: (NSOutlineView *)ov numberOfChildrenOfItem: (id)item { return item == nil ? 2 : [item isKindOfClass: NSString.class] ? (NSInteger)[self sectionRows: item].count : 0; }
- (id)outlineView: (NSOutlineView *)ov child: (NSInteger)i ofItem: (id)item { return item == nil ? (i == 0 ? @"DEVICES" : @"SHARED") : [self sectionRows: item][i]; }
- (BOOL)outlineView: (NSOutlineView *)ov isItemExpandable: (id)item { return [item isKindOfClass: NSString.class]; }
- (BOOL)outlineView: (NSOutlineView *)ov isGroupItem: (id)item { return [item isKindOfClass: NSString.class]; }
- (BOOL)outlineView: (NSOutlineView *)ov shouldSelectItem: (id)item { return ![item isKindOfClass: NSString.class]; }
- (NSView *)outlineView: (NSOutlineView *)ov viewForTableColumn: (NSTableColumn *)col item: (id)item {
	NSTextField *t = [NSTextField labelWithString: [item isKindOfClass: NSString.class] ? item : ((ICDevice *)item).name ?: @""];
	if ([item isKindOfClass: NSString.class]) { t.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; t.textColor = NSColor.secondaryLabelColor; }
	if (![item isKindOfClass: NSString.class]) return t;
	NSTableCellView *c = [NSTableCellView new]; NSTextField *n = [NSTextField labelWithString: [NSString stringWithFormat: @"%lu", (unsigned long)[self sectionRows: item].count]]; n.font = [NSFont systemFontOfSize: 10]; n.textColor = NSColor.secondaryLabelColor; n.alignment = NSTextAlignmentCenter; n.wantsLayer = YES; n.layer.borderWidth = 1; n.layer.cornerRadius = 4; n.layer.borderColor = NSColor.tertiaryLabelColor.CGColor;
	t.translatesAutoresizingMaskIntoConstraints = NO; n.translatesAutoresizingMaskIntoConstraints = NO; [c addSubview: t]; [c addSubview: n];
	[NSLayoutConstraint activateConstraints: @[ [t.leadingAnchor constraintEqualToAnchor: c.leadingAnchor], [t.centerYAnchor constraintEqualToAnchor: c.centerYAnchor], [n.trailingAnchor constraintEqualToAnchor: c.trailingAnchor constant: -22], [n.centerYAnchor constraintEqualToAnchor: c.centerYAnchor], [n.widthAnchor constraintEqualToConstant: 20] ]];
	return c;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n {
	id it = [self.outline itemAtRow: self.outline.selectedRow];
	self.message.stringValue = [it isKindOfClass: ICDevice.class] ? ((ICDevice *)it).name ?: @"" : @"No camera or scanner selected.";
}
- (void)deviceBrowser: (ICDeviceBrowser *)b didAddDevice: (ICDevice *)d moreComing: (BOOL)more { [(d.type & ICDeviceLocationTypeMaskRemote ? self.shared : self.local) addObject: d]; if (!more) [self.outline reloadData]; [self.outline expandItem: nil expandChildren: YES]; }
- (void)deviceBrowser: (ICDeviceBrowser *)b didRemoveDevice: (ICDevice *)d moreGoing: (BOOL)more { [self.local removeObject: d]; [self.shared removeObject: d]; if (!more) [self.outline reloadData]; }
- (void)applicationDidFinishLaunching: (NSNotification *)note {
	[self buildMenus]; self.local = [NSMutableArray new]; self.shared = [NSMutableArray new];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 800, 480) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	[self.win setFrame: NSMakeRect(0, 0, 800, 480) display: NO]; self.win.title = @"Image Capture"; self.win.releasedWhenClosed = NO; self.win.minSize = NSMakeSize(450, 300);
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 240, 480)]; sc.hasVerticalScroller = NO; sc.drawsBackground = NO; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.outline = [[NSOutlineView alloc] initWithFrame: sc.bounds]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"d"]; [self.outline addTableColumn: col]; self.outline.outlineTableColumn = col; self.outline.headerView = nil;
	self.outline.style = NSTableViewStyleSourceList; self.outline.backgroundColor = NSColor.clearColor; self.outline.dataSource = self; self.outline.delegate = self; sc.documentView = self.outline;	NSView *right = [[NSView alloc] initWithFrame: NSMakeRect(241, 0, 559, 480)]; self.message = [NSTextField labelWithString: @"No camera or scanner selected."]; self.message.textColor = NSColor.secondaryLabelColor; self.message.alignment = NSTextAlignmentCenter;
	self.message.frame = NSMakeRect(0, 232, 559, 16); self.message.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin; [right addSubview: self.message];
	/* the standard AppKit sidebar: AppKit draws the floating glass panel around the source list */
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sc; NSViewController *mainVC = [NSViewController new]; mainVC.view = right;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 150; si.maximumThickness = 320; si.preferredThicknessFraction = 0.3; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"ICToolbar"]; tb.displayMode = NSToolbarDisplayModeIconOnly; self.win.toolbar = tb; self.win.toolbarStyle = NSWindowToolbarStyleUnified;  /* the unified title bar: the sidebar panel runs up to the top of the window as in the original */
	self.splitVC = svc; self.win.contentViewController = svc; [self.win setContentSize: NSMakeSize(800, 480)]; [self.outline reloadData]; [self.outline expandItem: nil expandChildren: YES];
	[self.win center]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	self.browser = [ICDeviceBrowser new]; self.browser.delegate = self;
	self.browser.browsedDeviceTypeMask = (ICDeviceTypeMask)(ICDeviceTypeMaskCamera | ICDeviceTypeMaskScanner | ICDeviceLocationTypeMaskLocal | ICDeviceLocationTypeMaskRemote); [self.browser start];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; ICApp *d = [ICApp new]; app.delegate = d;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { [d buildMenus]; printf("imagecapture selftest ok: %ld top menus\n", (long)NSApp.mainMenu.numberOfItems); return NSApp.mainMenu.numberOfItems == 5 ? 0 : 1; }
		[app run];
	}
	return 0;
}
