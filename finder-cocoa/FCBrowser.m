/* Finder windows.  Measured on the real Finder (Mac VM 26.7.2, window "Documents"): AXWindow 920 x 436 at 180,96 > AXSplitGroup > AXSplitGroup > AXScrollArea > AXList "icon view" (content),
 * a status bar 28 high under it with a static text "0 items, 235.49 GB available" and a slider "resize icon" (82 x 16); AXToolbar 52 high: the group "Back/Forward" (buttons "back" and "forward", 36 x 36),
 * the radio group of the four views ("icon view", "list view", "column view", "gallery view"), buttons "Share" and "Edit Tags", the group with the button "Search"; the title is a static text.
 * The window, split view, toolbar and controls are AppKit's own, so they look as the system's; the contents (icon view and the lists) are ours. */
#import "FCCommon.h"
#import "FCBrowser.h"
#import "../controlcenter-cocoa/CCSymbols.h"
#include <unistd.h>
#include <fcntl.h>

static NSMutableArray *gBrowsers;
static NSString *const kBack = @"back", *const kViews = @"views", *const kShare = @"share", *const kTags = @"tags", *const kSearch = @"search", *const kTitle = @"title";

@implementation FCBrowser
{ NSWindow *window; NSString *folder; NSMutableArray<NSString *> *back, *forward; NSSegmentedControl *navControl, *viewControl; FCIconContent *icons; NSTextField *status; NSView *container; FCSidebar *sidebar; NSInteger viewMode; dispatch_source_t watch; }
@synthesize window = window, folder = folder;

+ (FCBrowser *)browserForFolder:(NSString *)path
{
	if (!gBrowsers) gBrowsers = [NSMutableArray array];
	FCBrowser *b = [FCBrowser new]; [gBrowsers addObject: b]; [b buildWindow]; [b navigateTo: path history: NO]; [b.window makeKeyAndOrderFront: nil]; if (access("/tmp/finder-debug", F_OK) == 0) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [b dumpLayers]; }); return b;
}
+ (BOOL)hasBrowsers { return gBrowsers.count > 0; }
+ (FCBrowser *)frontBrowser { for (FCBrowser *b in gBrowsers) if (b.window == NSApp.keyWindow) return b; return gBrowsers.lastObject; }

extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey);
- (NSImage *)symbol:(NSString *)n size:(CGFloat)s { NSImage *i = FCSymbol(n, s, 60); [i setTemplate: YES]; return i; }
- (void)buildWindow
{
	NSRect sf = NSScreen.mainScreen.frame; NSRect fr = NSMakeRect(round((sf.size.width - 920) / 2) + 20 * (gBrowsers.count - 1), round(sf.size.height - 96 - 436) - 20 * (gBrowsers.count - 1), 920, 436);
	window = [[NSWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	window.delegate = self; window.releasedWhenClosed = NO; window.minSize = NSMakeSize(300, 200);
	back = [NSMutableArray array]; forward = [NSMutableArray array];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FinderBrowser"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; window.toolbar = tb;
	/* the contents: the sidebar and the folder's view with its status bar */
	NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 920, 436)]; root.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	sidebar = [[FCSidebar alloc] initWithFrame: NSMakeRect(0, 0, 200, 436)]; sidebar.owner = self; sidebar.autoresizingMask = NSViewHeightSizable;
	container = [[NSView alloc] initWithFrame: NSMakeRect(200, 0, 720, 436)]; container.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	icons = [[FCIconContent alloc] initWithFrame: NSMakeRect(0, 28, 720, 408)]; icons.owner = self; icons.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	status = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 5, 720, 18)]; status.alignment = NSTextAlignmentCenter; status.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightRegular]; status.autoresizingMask = NSViewWidthSizable; status.editable = NO; status.bordered = NO; status.drawsBackground = NO; status.textColor = [NSColor secondaryLabelColor];
	[container addSubview: icons]; [container addSubview: status]; [root addSubview: sidebar]; [root addSubview: container]; window.contentView = root;
}

/* ---- navigation ---- */
- (void)navigateTo:(NSString *)path history:(BOOL)push
{
	if (push && folder && ![folder isEqualToString: path]) { [back addObject: folder]; [forward removeAllObjects]; }
	folder = [path copy]; window.title = folder.lastPathComponent.length ? folder.lastPathComponent : @"Macintosh HD"; window.representedFilename = folder;
	[icons setFolder: folder]; [sidebar setCurrent: folder]; [self updateStatus]; [self watchFolder]; [self updateNav];
}
- (void)updateNav { [navControl setEnabled: back.count > 0 forSegment: 0]; [navControl setEnabled: forward.count > 0 forSegment: 1]; }
- (void)goBack { if (!back.count) return; NSString *p = back.lastObject; [back removeLastObject]; [forward addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goForward { if (!forward.count) return; NSString *p = forward.lastObject; [forward removeLastObject]; [back addObject: folder]; [self navigateTo: p history: NO]; }
- (void)goEnclosing { NSString *up = folder.stringByDeletingLastPathComponent; if (up.length && ![up isEqualToString: folder]) [self navigateTo: up history: YES]; }
- (void)openItem:(NSString *)path { if (FCPathIsFolderLike(path)) [self navigateTo: path history: YES]; else [[FCController shared] openPath: path]; }
- (void)updateStatus
{
	NSUInteger n = icons.itemCount, sel = [icons selectedPaths].count; NSDictionary *fs = [[NSFileManager defaultManager] attributesOfFileSystemForPath: folder error: NULL]; unsigned long long free = [fs[NSFileSystemFreeSize] unsignedLongLongValue];
	status.stringValue = sel ? [NSString stringWithFormat: @"%lu of %lu selected", (unsigned long)sel, (unsigned long)n] : [NSString stringWithFormat: @"%lu item%@, %@ available", (unsigned long)n, n == 1 ? @"" : @"s", FCSizeString(free)];
}
- (void)selectionChanged { [self updateStatus]; [[FCController shared] contextChanged]; }
- (void)watchFolder
{
	if (watch) { dispatch_source_cancel(watch); watch = nil; } int fd = open(folder.fileSystemRepresentation, O_EVTONLY); if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME, dispatch_get_main_queue());
	__weak FCBrowser *w = self; dispatch_source_set_event_handler(watch, ^{ FCBrowser *s = w; if (s) { [s->icons reload]; [s updateStatus]; } }); dispatch_source_set_cancel_handler(watch, ^{ close(fd); }); dispatch_resume(watch);
}
/* a debugging aid (/tmp/finder-debug): the layer tree of the window's content, to compare what AppKit builds on a Mac and on pearOS */
static void DumpLayer(id layer, int depth)
{
	if (!layer) return; NSMutableString *l = [NSMutableString stringWithFormat: @"layers: %*s%@", depth * 2, "", NSStringFromClass([layer class])];
	for (NSString *k in @[ @"frame", @"bounds", @"position", @"geometryFlipped", @"masksToBounds", @"hidden" ]) @try { [l appendFormat: @" %@=%@", k, [layer valueForKey: k]]; } @catch (id e) {}
	NSLog(@"%@", l); for (id sub in [layer valueForKey: @"sublayers"] ?: @[]) DumpLayer(sub, depth + 1);
}
- (void)dumpLayers { id v = window.contentView; NSLog(@"layers: contentView %@ frame %@ flipped %d", [v class], NSStringFromRect([v frame]), (int)[v isFlipped]); DumpLayer([v valueForKey: @"layer"], 0); NSView *sv = window.contentView; while (sv.superview) sv = sv.superview; NSLog(@"layers: theme frame %@", [sv class]); DumpLayer([sv valueForKey: @"layer"], 0); }
- (void)windowWillClose:(NSNotification *)n { if (watch) dispatch_source_cancel(watch); watch = nil; [gBrowsers removeObject: self]; }
- (void)windowDidBecomeKey:(NSNotification *)n { [[FCController shared] contextChanged]; }

/* ---- the toolbar ---- */
- (NSArray *)toolbarDefaultItemIdentifiers:(NSToolbar *)t { return @[ kBack, kTitle, NSToolbarFlexibleSpaceItemIdentifier, kViews, NSToolbarFlexibleSpaceItemIdentifier, kShare, kTags, kSearch ]; }
- (NSArray *)toolbarAllowedItemIdentifiers:(NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar:(NSToolbar *)t itemForItemIdentifier:(NSString *)ident willBeInsertedIntoToolbar:(BOOL)flag
{
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: ident];
	if ([ident isEqualToString: kBack]) {
		navControl = [NSSegmentedControl segmentedControlWithImages: @[ [self symbol: @"chevron.left" size: 14] ?: [NSImage new], [self symbol: @"chevron.right" size: 14] ?: [NSImage new] ] trackingMode: NSSegmentSwitchTrackingMomentary target: self action: @selector(navClicked:)];
		it.view = navControl; it.label = @"Back/Forward"; [self updateNav];
	} else if ([ident isEqualToString: kViews]) {
		viewControl = [NSSegmentedControl segmentedControlWithImages: @[ [self symbol: @"square.grid.2x2" size: 14] ?: [NSImage new], [self symbol: @"list.bullet" size: 14] ?: [NSImage new], [self symbol: @"rectangle.split.3x1" size: 14] ?: [NSImage new], [self symbol: @"rectangle.on.rectangle" size: 14] ?: [NSImage new] ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(viewClicked:)];
		viewControl.selectedSegment = viewMode; it.view = viewControl; it.label = @"View";
	} else if ([ident isEqualToString: kShare]) { it.label = @"Share"; it.image = [self symbol: @"square.and.arrow.up" size: 15]; it.enabled = NO; }
	else if ([ident isEqualToString: kTags]) { it.label = @"Edit Tags"; it.image = [self symbol: @"tag" size: 15]; it.enabled = NO; }
	else if ([ident isEqualToString: kSearch]) { it.label = @"Search"; it.image = [self symbol: @"magnifyingglass" size: 15]; it.enabled = NO; }
	else if ([ident isEqualToString: kTitle]) { return nil; }
	return it;
}
- (void)navClicked:(NSSegmentedControl *)c { if (c.selectedSegment == 0) [self goBack]; else [self goForward]; }
- (void)viewClicked:(NSSegmentedControl *)c { viewMode = c.selectedSegment; }

/* ---- FCContext ---- */
- (NSArray<NSString *> *)selectedPaths { return [icons selectedPaths]; }
- (NSString *)targetFolder { return folder; }
- (void)selectPaths:(NSArray<NSString *> *)paths { [icons selectPaths: paths]; [self updateStatus]; }
- (void)reloadContents { [icons reload]; [self updateStatus]; }
- (void)beginRename { [icons beginRename]; }
- (void)selectAllItems { [icons selectAll]; [self updateStatus]; }
- (void)deselectAllItems { [icons deselectAll]; [self updateStatus]; }
@end
