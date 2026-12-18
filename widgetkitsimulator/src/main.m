/* WidgetKit Simulator (com.apple.widgetkit.simulator 1.0): at launch one 800 x 500 window "Choose a Widget": a source list headed
 * "Applications" (one row per application that ships a widget, icon and name), a widget list on the right, Cancel and Open below.
 * Layout and texts measured on the Mac VM (macOS 26.7.2, 2026-12-18; the original listed Batteries, Calculator, Calendar ...).
 * Ours reads the applications' own bundles: every .app in /Applications, /System/Applications, /System/Applications/Utilities and
 * ~/Applications whose Contents/PlugIns holds an .appex with NSExtensionPointIdentifier com.apple.widgetkit-extension; the widget
 * list shows the display names of those extensions.  With none installed both lists are empty (the original's state with no widget).
 * Not done: the preview window that Open creates was not measured, so Open stays disabled; widget timelines are not run.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static const char *kMenu =
"MENU \"WidgetKit Simulator\"\n"
"  \"About WidgetKit Simulator\"\n"
"  null\n"
"  \"Hide WidgetKit Simulator\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit WidgetKit Simulator\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Format\"\n"
"  \"Show Fonts\" key=\"T\" mods=0\n"
"  \"Show Colors\" key=\"C\" mods=1\n"
"MENU \"View\"\n"
"  \"Enter Full Screen\" key=\"F\" mods=4\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n";

@interface WKApp : NSObject
@property NSString *name; @property NSImage *icon; @property NSMutableArray<NSString *> *widgets;
@end
@implementation WKApp @end

/* the application's own icon: Resources/<CFBundleIconFile>.icns, else the asset named CFBundleIconName from its Assets.car, else the workspace's icon */
static NSImage *AppIcon(NSString *app) {
	NSBundle *b = [NSBundle bundleWithPath: app]; NSString *f = [b objectForInfoDictionaryKey: @"CFBundleIconFile"], *n = [b objectForInfoDictionaryKey: @"CFBundleIconName"]; NSImage *i = nil;
	if (f.length) { NSString *p = [b pathForResource: f.stringByDeletingPathExtension ofType: f.pathExtension.length ? f.pathExtension : @"icns"]; if (p) i = [[NSImage alloc] initWithContentsOfFile: p]; }
	if (!i && n.length) i = [b imageForResource: n];
	return i ?: [NSWorkspace.sharedWorkspace iconForFile: app];
}

static NSArray<WKApp *> *FindWidgetApps(void) {
	NSMutableArray *out = [NSMutableArray array]; NSFileManager *fm = NSFileManager.defaultManager;
	NSArray *roots = @[@"/Applications", @"/System/Applications", @"/System/Applications/Utilities", @"/System/Library/CoreServices", @"/System/Library/CoreServices/Applications", [NSHomeDirectory() stringByAppendingPathComponent: @"Applications"]];
	for (NSString *root in roots) for (NSString *f in [fm contentsOfDirectoryAtPath: root error: NULL]) {
		if (![f.pathExtension isEqual: @"app"]) continue;
		NSString *app = [root stringByAppendingPathComponent: f], *pl = [app stringByAppendingPathComponent: @"Contents/PlugIns"];
		NSMutableArray *ws = [NSMutableArray array];
		for (NSString *x in [fm contentsOfDirectoryAtPath: pl error: NULL]) {
			if (![x.pathExtension isEqual: @"appex"]) continue;
			NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile: [[pl stringByAppendingPathComponent: x] stringByAppendingPathComponent: @"Contents/Info.plist"]] ?: [NSDictionary dictionaryWithContentsOfFile: [[pl stringByAppendingPathComponent: x] stringByAppendingPathComponent: @"Info.plist"]];
			if (![info[@"NSExtension"][@"NSExtensionPointIdentifier"] isEqual: @"com.apple.widgetkit-extension"]) continue;
			[ws addObject: info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] ?: x.stringByDeletingPathExtension];
		}
		if (!ws.count) continue;
		WKApp *a = [WKApp new]; a.name = [fm displayNameAtPath: app].stringByDeletingPathExtension; a.icon = AppIcon(app); a.widgets = ws; [out addObject: a];
	}
	[out sortUsingComparator: ^NSComparisonResult(WKApp *p, WKApp *q) { return [p.name localizedStandardCompare: q.name]; }];
	return out;
}

@interface Chooser : NSObject <NSOutlineViewDataSource, NSOutlineViewDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property NSArray<WKApp *> *apps; @property NSOutlineView *source; @property NSTableView *list; @property NSWindow *win;
@end
@implementation Chooser
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (id)item { return item ? 0 : (NSInteger)_apps.count + 1; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)i ofItem: (id)item { return i == 0 ? @"Applications" : _apps[i - 1]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (id)item { return NO; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (id)item { return ![item isKindOfClass: NSString.class]; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (id)item {
	NSTableCellView *v = [NSTableCellView new]; NSTextField *t = [NSTextField labelWithString: @""]; t.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: t]; v.textField = t;
	if ([item isKindOfClass: NSString.class]) { t.stringValue = item; t.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; [t.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2].active = YES; }
	else { WKApp *a = item; t.stringValue = a.name; NSImageView *iv = [NSImageView imageViewWithImage: a.icon ?: [NSImage pearSymbol: @"app" accessibilityDescription: a.name]]; iv.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: iv];
		[NSLayoutConstraint activateConstraints: @[[iv.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [iv.widthAnchor constraintEqualToConstant: 20], [iv.heightAnchor constraintEqualToConstant: 20], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [t.leadingAnchor constraintEqualToAnchor: iv.trailingAnchor constant: 6]]]; }
	[t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor].active = YES; return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { [_list reloadData]; }
- (NSArray *)current { NSInteger r = _source.selectedRow; id it = r >= 0 ? [_source itemAtRow: r] : nil; return [it isKindOfClass: WKApp.class] ? [(WKApp *)it widgets] : @[]; }
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return (NSInteger)self.current.count; }
- (NSView *)tableView: (NSTableView *)t viewForTableColumn: (NSTableColumn *)c row: (NSInteger)r { NSTextField *f = [NSTextField labelWithString: self.current[r]]; return f; }
- (void)cancel: (id)s { [_win performClose: nil]; }
@end

@interface AppDelegate : NSObject <NSApplicationDelegate> @property Chooser *chooser; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	Chooser *c = [Chooser new]; c.apps = FindWidgetApps(); _chooser = c;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(240, 218, 800, 472) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Choose a Widget"; w.releasedWhenClosed = NO; c.win = w;
	NSOutlineView *ov = [NSOutlineView new]; ov.headerView = nil; ov.style = NSTableViewStyleSourceList; ov.dataSource = c; ov.delegate = c; ov.indentationPerLevel = 0;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; [ov addTableColumn: col]; ov.outlineTableColumn = col; c.source = ov;
	NSScrollView *ss = [NSScrollView new]; ss.documentView = ov; ss.drawsBackground = NO; ss.hasVerticalScroller = YES;
	NSTableView *tv = [NSTableView new]; tv.headerView = nil; tv.dataSource = c; tv.delegate = c; tv.rowHeight = 28; [tv addTableColumn: [[NSTableColumn alloc] initWithIdentifier: @"w"]]; c.list = tv;
	NSScrollView *ls = [NSScrollView new]; ls.documentView = tv; ls.hasVerticalScroller = YES;
	NSSplitViewController *sv = [NSSplitViewController new];
	NSViewController *a = [NSViewController new]; a.view = ss; NSSplitViewItem *ai = [NSSplitViewItem sidebarWithViewController: a]; ai.minimumThickness = 170; ai.maximumThickness = 260;
	NSViewController *b = [NSViewController new]; b.view = ls; [sv addSplitViewItem: ai]; [sv addSplitViewItem: [NSSplitViewItem contentListWithViewController: b]];
	NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 800, 472)];
	sv.view.frame = NSMakeRect(0, 48, 800, 424); sv.view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [root addSubview: sv.view];
	NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(0, 47, 800, 1)]; line.boxType = NSBoxSeparator; line.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [root addSubview: line];
	NSButton *cancel = [NSButton buttonWithTitle: @"Cancel" target: c action: @selector(cancel:)]; cancel.frame = NSMakeRect(653, 10, 66, 28); cancel.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
	NSButton *open = [NSButton buttonWithTitle: @"Open" target: nil action: nil]; open.enabled = NO; open.keyEquivalent = @"\r"; open.frame = NSMakeRect(727, 10, 57, 28); open.autoresizingMask = NSViewMinXMargin | NSViewMaxYMargin;
	[root addSubview: cancel]; [root addSubview: open];
	w.contentView = root; objc_setAssociatedObject(self, "sv", sv, OBJC_ASSOCIATION_RETAIN); [w setFrame: NSMakeRect(240, 218, 800, 500) display: NO];
	[ov reloadData]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		app.mainMenu = MSBuild(kMenu, @"WidgetKit Simulator", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
