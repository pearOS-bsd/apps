// SPDX-License-Identifier: BSD-2-Clause
/*
 * System Settings of pearOS (our own application, one Objective-C source on the real AppKit: pearOS and macOS).
 * Milestone 2 of docs/development/SYSTEM-SETTINGS.md: a window with the sidebar of the installed panes (names and order of System Settings'
 * Sidebar.plist), a search field, the title of the selected pane and x-apple.systempreferences: URLs.  The detail side does not host the pane
 * yet (that is ExtensionKit and ViewBridge, milestone 4): it shows what the registry knows about the pane.
 * The panes come from LaunchServices/settings (SPRegistry), the same code as the `settingspanes` tool.
 *
 *   System Settings [-r ROOT] [URL ...]     ROOT is a directory that holds /System and /Applications (a test tree); URLs select a pane
 *   System Settings [-r ROOT] --search TEXT  no window: the panes whose name or search terms contain TEXT
 *   System Settings [-r ROOT] --dump [URL]  no window: prints the sidebar like `settingspanes sidebar` (names, blank line between sections),
 *                                           or, with a URL, "<identifier><TAB><anchor or ->" like `settingspanes resolve`
 *   SETTINGS_SHOT=/path.png                 the window writes its picture there once it is on screen, then the program quits (CI)
 */
#ifdef SS_OPEN_HEADERS
/* pearOS build: the open header tree has no AppKit; the Finder's compat headers declare what it uses, SSAppKit.h the rest of this program */
#import "compat/FCAppKit.h"
#import "compat/FCChrome.h"
#import "compat/FCParity.h"
#import "compat/SSAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#import "SPRegistry.h"
#import "../dock-cocoa/DockIcons.h"

static NSString *gRoot = @"";
static NSString *gSidebarPlist(void) { return [gRoot stringByAppendingString: @"/System/Applications/System Settings.app/Contents/Resources/Sidebar.plist"]; }

/* The sections of the sidebar.  Without Sidebar.plist (it is an Apple file that macdeps fetches) every pane goes into one section, by name. */
static NSArray<NSArray<SPPane *> *> *Sections(NSArray<SPPane *> *panes, BOOL *ordered)
{
	NSArray *s = SPSidebarSectionsInRoot(panes, gSidebarPlist(), gRoot);
	if (ordered) *ordered = s != nil;
	if (s) return s;
	return panes.count ? @[ [panes sortedArrayUsingComparator: ^NSComparisonResult(SPPane *a, SPPane *b) { return [a.name localizedCaseInsensitiveCompare: b.name]; }] ] : @[];
}

static int Dump(NSArray<NSString *> *urls)
{
	NSArray<SPPane *> *panes = SPPanesInDirectories(SPExtensionDirectories(gRoot));
	if (urls.count) {
		NSString *anchor = nil;
		SPPane *p = SPPaneForURL(panes, urls[0], &anchor);
		if (!p) return 1;
		printf("%s\t%s\n", p.identifier.UTF8String, anchor.UTF8String ?: "-");
		return 0;
	}
	NSArray *sections = Sections(panes, NULL);
	for (NSUInteger k = 0; k < sections.count; k++) {
		if (k) printf("\n");
		for (SPPane *p in sections[k]) printf("%s\n", p.name.UTF8String);
	}
	return 0;
}

/* a row: the icon at the left, the name after it, sized to the row */
@interface SSCell : NSTableCellView
@end
@implementation SSCell
- (void)layout
{
	[super layout];
	self.imageView.frame = NSMakeRect(8, 5, 20, 20);
	self.textField.frame = NSMakeRect(36, 6, MAX(20, NSWidth(self.bounds) - 44), 17);
}
@end

@interface SSController : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate, NSWindowDelegate>
@end

@implementation SSController
{
	NSWindow *window; NSTableView *table; NSSearchField *search; NSTextField *heading, *detail, *note;
	NSArray<SPPane *> *panes; NSArray<NSArray<SPPane *> *> *sections;
	NSMutableArray *rows;                        /* SPPane, or NSNull for the gap between two sections */
	NSMutableDictionary<NSString *, NSImage *> *icons;
	NSString *pendingURL, *anchor;
}

- (void)loadPanes
{
	panes = SPPanesInDirectories(SPExtensionDirectories(gRoot));
	sections = Sections(panes, NULL);
	[self filter: search.stringValue];
}

/* the rows for a search text: the sections with a gap between them, or, while searching, the matching panes in one list */
- (void)filter:(NSString *)text
{
	rows = [NSMutableArray array];
	NSString *t = [text stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
	for (NSArray<SPPane *> *s in sections) {
		NSMutableArray *hit = [NSMutableArray array];
		for (SPPane *p in s) if (SPPaneMatches(p, t)) [hit addObject: p];
		if (!hit.count) continue;
		if (rows.count && !t.length) [rows addObject: [NSNull null]];
		[rows addObjectsFromArray: hit];
	}
	[table reloadData];
}

/* The icon of a pane is the icon of its bundle through IconServices (ISBundleIcon: what ExtensionFoundation's identity.icon is), asked for the way the Dock does (apps/dock-cocoa/DockIcons).
 * IconServices answers a cold request later: the row has no image until then and the table is reloaded once the answers are in. */
- (NSImage *)iconFor:(SPPane *)p
{
	NSImage *i = icons[p.identifier];
	if (i) return i;
	icons[p.identifier] = (NSImage *)[NSNull null];
	NSString *identifier = p.identifier;
	DockLoadBundleIcon(p.path, 20, 2, ^(CGImageRef image) {
		if (!image) return;
		NSImage *n = [[NSImage alloc] initWithCGImage: image size: NSMakeSize(20, 20)];
		dispatch_async(dispatch_get_main_queue(), ^{
			self->icons[identifier] = n;
			for (NSUInteger r = 0; r < self->rows.count; r++) {       /* the row that shows it, if any: no reload (it would drop the selection) */
				id o = self->rows[r];
				if (o == [NSNull null] || ![((SPPane *)o).identifier isEqualToString: identifier]) continue;
				NSTableCellView *v = [self->table viewAtColumn: 0 row: (NSInteger)r makeIfNecessary: NO];
				v.imageView.image = n;
			}
		});
	});
	return (NSImage *)[NSNull null];
}

static NSTextField *Label(NSString *s, CGFloat size, NSFontWeight w, NSColor *c)
{
	NSTextField *f = [NSTextField labelWithString: s];
	f.font = [NSFont systemFontOfSize: size weight: w]; f.textColor = c; f.lineBreakMode = NSLineBreakByTruncatingTail;
	f.translatesAutoresizingMaskIntoConstraints = YES;      /* labelWithString: turns it off; the frames below are the layout */
	return f;
}

- (void)buildWindow
{
	icons = [NSMutableDictionary dictionary];
	window = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 780, 560)
		styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
		backing: NSBackingStoreBuffered defer: NO];
	window.title = @"System Settings"; window.minSize = NSMakeSize(620, 420); window.delegate = self;
	[window setFrameAutosaveName: @"SystemSettingsWindow"];

	NSSplitView *split = [[NSSplitView alloc] initWithFrame: [window.contentView bounds]];
	split.vertical = YES; split.dividerStyle = NSSplitViewDividerStyleThin; split.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;

	/* sidebar: the search field above the list of panes */
	NSVisualEffectView *side = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 230, 560)];
	side.material = NSVisualEffectMaterialSidebar; side.blendingMode = NSVisualEffectBlendingModeBehindWindow; side.state = NSVisualEffectStateFollowsWindowActiveState;
	search = [[NSSearchField alloc] initWithFrame: NSMakeRect(12, 560 - 36, 206, 24)];
	search.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin; search.placeholderString = @"Search"; search.delegate = self;
	NSScrollView *scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 230, 560 - 44)];
	scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO; scroll.autohidesScrollers = YES;
	table = [[NSTableView alloc] initWithFrame: scroll.bounds];
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"pane"]; col.resizingMask = NSTableColumnAutoresizingMask; col.width = 214;      /* the default width is 100: the rows would be clipped at it */
	[table addTableColumn: col]; table.headerView = nil; table.backgroundColor = NSColor.clearColor;
	table.selectionHighlightStyle = NSTableViewSelectionHighlightStyleSourceList; table.rowHeight = 30; table.intercellSpacing = NSMakeSize(0, 2);
	table.columnAutoresizingStyle = (NSTableViewColumnAutoresizingStyle)1 /* uniform */; table.dataSource = self; table.delegate = self; table.allowsEmptySelection = NO;
	scroll.documentView = table;
	[side addSubview: scroll]; [side addSubview: search];

	/* detail: what the registry knows about the selected pane (the pane itself is hosted from milestone 4 on) */
	NSView *right = [[NSView alloc] initWithFrame: NSMakeRect(231, 0, 549, 560)];
	heading = Label(@"", 26, NSFontWeightBold, NSColor.labelColor); heading.frame = NSMakeRect(24, 560 - 90, 500, 34);
	heading.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
	detail = Label(@"", 12, NSFontWeightRegular, NSColor.secondaryLabelColor); detail.frame = NSMakeRect(24, 560 - 190, 500, 90);
	detail.maximumNumberOfLines = 6; detail.lineBreakMode = NSLineBreakByTruncatingMiddle; detail.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
	note = Label(@"", 12, NSFontWeightRegular, NSColor.tertiaryLabelColor); note.frame = NSMakeRect(24, 560 - 230, 500, 34);
	note.maximumNumberOfLines = 2; note.lineBreakMode = NSLineBreakByWordWrapping; note.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
	[right addSubview: heading]; [right addSubview: detail]; [right addSubview: note];

	[split addSubview: side]; [split addSubview: right];
	[split setPosition: 230 ofDividerAtIndex: 0];
	window.contentView = split;
	window.initialFirstResponder = table;
	[window center];
}

- (void)select:(SPPane *)p anchor:(NSString *)a
{
	NSUInteger r = [rows indexOfObject: p];
	if (r == NSNotFound) { search.stringValue = @""; [self filter: @""]; r = [rows indexOfObject: p]; }
	anchor = a;
	if (r == NSNotFound) return;
	if ((NSUInteger)table.selectedRow == r) [self showPane: p]; else [table selectRowIndexes: [NSIndexSet indexSetWithIndex: r] byExtendingSelection: NO];
	[table scrollRowToVisible: (NSInteger)r];
}

- (void)showPane:(SPPane *)p
{
	window.title = p.name; heading.stringValue = p.name;
	NSMutableString *d = [NSMutableString stringWithFormat: @"%@\n%@", p.identifier, p.path];
	if (p.legacyIdentifier) [d appendFormat: @"\nlegacy: %@", p.legacyIdentifier];
	if (anchor) [d appendFormat: @"\nanchor: %@", anchor];
	[d appendFormat: @"\nattributes: %@", [[p.attributes.allKeys sortedArrayUsingSelector: @selector(compare:)] componentsJoinedByString: @", "]];
	detail.stringValue = d;
	if (p.isApplication) { note.stringValue = @"This row opens an application."; return; }
	note.stringValue = @"The pane is not hosted yet: ExtensionKit and ViewBridge remote views come with milestone 4 (docs/development/SYSTEM-SETTINGS.md).";
}

- (void)selectURL:(NSString *)url
{
	NSString *a = nil; SPPane *p = SPPaneForURL(panes, url, &a);
	if (p) [self select: p anchor: a];
	else NSLog(@"System Settings: no pane for %@", url);
}

/* NSTableView */
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return (NSInteger)rows.count; }
- (CGFloat)tableView:(NSTableView *)t heightOfRow:(NSInteger)r { return rows[(NSUInteger)r] == [NSNull null] ? 14 : 30; }
- (BOOL)tableView:(NSTableView *)t shouldSelectRow:(NSInteger)r { return rows[(NSUInteger)r] != [NSNull null]; }
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)r
{
	id o = rows[(NSUInteger)r];
	if (o == [NSNull null]) return [[NSView alloc] initWithFrame: NSZeroRect];
	SPPane *p = o;
	NSTableCellView *v = [t makeViewWithIdentifier: @"pane" owner: self];
	if (!v) {
		CGFloat w = MAX(120, t.bounds.size.width);
		v = [[SSCell alloc] initWithFrame: NSMakeRect(0, 0, w, 30)]; v.identifier = @"pane";
		NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(8, 5, 20, 20)]; [v addSubview: iv]; v.imageView = iv;
		NSTextField *tf = [NSTextField labelWithString: @""]; tf.frame = NSMakeRect(36, 6, w - 44, 17); tf.autoresizingMask = NSViewWidthSizable;
		tf.translatesAutoresizingMaskIntoConstraints = YES; tf.lineBreakMode = NSLineBreakByTruncatingTail; [v addSubview: tf]; v.textField = tf;
	}
	v.textField.stringValue = p.name; NSImage *icon = [self iconFor: p]; v.imageView.image = icon == (NSImage *)[NSNull null] ? nil : icon;
	return v;
}
- (void)tableViewSelectionDidChange:(NSNotification *)n
{
	NSInteger r = table.selectedRow;
	if (r >= 0 && rows[(NSUInteger)r] != [NSNull null]) {
		SPPane *p = rows[(NSUInteger)r];
		[self showPane: p]; if (!pendingURL) anchor = nil;
		/* an application row (Passwords) opens the application when it is clicked, as in the real sidebar */
		/* NSEventType 1 and 2 are left mouse down / up (the open header tree has the names only partly) */
		id ev = [NSApp performSelector: NSSelectorFromString(@"currentEvent")];
		NSUInteger et = ev ? (NSUInteger)(uintptr_t)[ev performSelector: NSSelectorFromString(@"type")] : 0; /* integer result comes back in the same register */
		if (p.isApplication && (et == 1 || et == 2))
			[[NSWorkspace sharedWorkspace] openURL: [NSURL fileURLWithPath: p.path]];
	}
}

/* search */
- (void)controlTextDidChange:(NSNotification *)n
{
	NSInteger keep = table.selectedRow; SPPane *was = keep >= 0 && keep < (NSInteger)rows.count && rows[(NSUInteger)keep] != [NSNull null] ? rows[(NSUInteger)keep] : nil;
	[self filter: search.stringValue];
	NSUInteger r = was ? [rows indexOfObject: was] : NSNotFound;
	if (r == NSNotFound) for (NSUInteger i = 0; i < rows.count; i++) if (rows[i] != [NSNull null]) { r = i; break; }
	if (r != NSNotFound) [table selectRowIndexes: [NSIndexSet indexSetWithIndex: r] byExtendingSelection: NO];
}
- (void)focusSearch:(id)sender { [window makeFirstResponder: search]; }

/* application */
- (void)application:(NSApplication *)app openURLs:(NSArray<NSURL *> *)urls { for (NSURL *u in urls) { [self selectURL: u.absoluteString]; break; } [window makeKeyAndOrderFront: nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }

static NSMenuItem *Item(NSString *title, SEL action, NSString *key, id target)
{ NSMenuItem *i = [[NSMenuItem alloc] initWithTitle: title action: action keyEquivalent: key]; i.target = target; return i; }

- (void)buildMenus
{
	NSMenu *bar = [NSMenu new];
	NSMenuItem *appItem = [NSMenuItem new]; [bar addItem: appItem];
	NSMenu *am = [[NSMenu alloc] initWithTitle: @"System Settings"]; appItem.submenu = am;
	[am addItem: Item(@"About System Settings", @selector(orderFrontStandardAboutPanel:), @"", NSApp)];
	[am addItem: [NSMenuItem separatorItem]];
	[am addItem: Item(@"Hide System Settings", @selector(hide:), @"h", NSApp)];
	[am addItem: [NSMenuItem separatorItem]];
	[am addItem: Item(@"Quit System Settings", @selector(terminate:), @"q", NSApp)];
	NSMenuItem *editItem = [NSMenuItem new]; [bar addItem: editItem];
	NSMenu *em = [[NSMenu alloc] initWithTitle: @"Edit"]; editItem.submenu = em;
	[em addItem: Item(@"Search", @selector(focusSearch:), @"f", self)];
	NSMenuItem *winItem = [NSMenuItem new]; [bar addItem: winItem];
	NSMenu *wm = [[NSMenu alloc] initWithTitle: @"Window"]; winItem.submenu = wm;
	[wm addItem: Item(@"Minimize", @selector(performMiniaturize:), @"m", nil)];
	[wm addItem: Item(@"Close", @selector(performClose:), @"w", nil)];
	NSApp.mainMenu = bar; NSApp.windowsMenu = wm;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	[self buildMenus]; [self buildWindow]; [self loadPanes];
	NSString *first = pendingURL; pendingURL = nil;
	if (first) [self selectURL: first];
	else for (NSUInteger i = 0; i < rows.count; i++) if (rows[i] != [NSNull null]) { [self select: rows[i] anchor: nil]; break; }
	if (!rows.count) { heading.stringValue = @"No settings panes"; note.stringValue = [NSString stringWithFormat: @"No extension of %@ was found below %@/System/Library/ExtensionKit/Extensions.", SPExtensionPointSettingsUI, gRoot.length ? gRoot : @""]; }
	[window makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
#ifndef SS_OPEN_HEADERS        /* the picture of the window is for the Mac CI; on pearOS the window server takes it */
	const char *shot = getenv("SETTINGS_SHOT");
	if (shot) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		/* the window as the window server composes it (vibrancy, selection colours); the view's own drawing when screencapture is not allowed */
		NSString *out = @(shot);
		NSTask *t = [NSTask launchedTaskWithLaunchPath: @"/usr/sbin/screencapture" arguments: @[ @"-x", @"-o", @"-l", [NSString stringWithFormat: @"%ld", (long)self->window.windowNumber], out ]];
		[t waitUntilExit];
		if (![[NSFileManager defaultManager] fileExistsAtPath: out]) {
			NSView *v = self->window.contentView.superview ?: self->window.contentView;
			NSBitmapImageRep *rep = [v bitmapImageRepForCachingDisplayInRect: v.bounds]; [v cacheDisplayInRect: v.bounds toBitmapImageRep: rep];
			[[rep representationUsingType: NSBitmapImageFileTypePNG properties: @{}] writeToFile: out atomically: YES];
		}
		[NSApp terminate: nil];
	});
#endif
}
- (void)setPendingURL:(NSString *)u { pendingURL = u; }
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		BOOL dump = NO; NSString *url = nil, *searchText = nil; NSMutableArray *urls = [NSMutableArray array];
		for (int i = 1; i < argc; i++) {
			if (!strcmp(argv[i], "-r") && i + 1 < argc) gRoot = @(argv[++i]);
			else if (!strcmp(argv[i], "--dump")) dump = YES;
			else if (!strcmp(argv[i], "--search") && i + 1 < argc) searchText = @(argv[++i]);
			else if (!strncmp(argv[i], "x-apple.systempreferences:", 26)) { [urls addObject: @(argv[i])]; if (!url) url = @(argv[i]); }
		}
		if (searchText) {   /* no window: the panes the search field would list, like `settingspanes search` */
			for (SPPane *p in SPPanesInDirectories(SPExtensionDirectories(gRoot))) if (SPPaneMatches(p, searchText)) printf("%s\n", p.name.UTF8String);
			return 0;
		}
		if (dump) return Dump(urls);
		NSApplication *app = [NSApplication sharedApplication];
		app.activationPolicy = NSApplicationActivationPolicyRegular;
		SSController *c = [SSController new]; [c setPendingURL: url];
		app.delegate = c;
		[app run];
	}
	return 0;
}
