/* The column view: AppKit's NSBrowser (item based: the items are paths), a column per folder and a preview of the file at the end. */
#import "FCBrowser.h"
#import <objc/message.h>
#import "FCEntry.h"

@interface FCColumnContent () <NSBrowserDelegate, NSMenuDelegate>
@end

/* the Finder's column view shows the columns that have a folder selected in the one before and nothing after them; NSBrowser shows empty columns to fill its width, so the browser is as wide as its filled columns (a default column width, no resizing) and the rest of the view stays the window's white */
static const CGFloat kColumnW = 232;       /* the real column pitch: 221 wide and an 11 pt resize handle */
@implementation FCColumnContent
{ NSBrowser *browser; NSString *folder; NSIndexPath *chain; NSUInteger chainCols; NSMutableDictionary<NSString *, NSArray *> *kids; NSMutableDictionary<NSString *, NSImage *> *icons; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		kids = [NSMutableDictionary dictionary]; icons = [NSMutableDictionary dictionary];
		browser = [[NSBrowser alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; browser.autoresizingMask = NSViewHeightSizable; browser.columnResizingType = NSBrowserNoColumnResizing; browser.defaultColumnWidth = kColumnW; browser.delegate = self; browser.allowsMultipleSelection = YES; browser.hasHorizontalScroller = YES;
		browser.target = self; browser.doubleAction = @selector(doubleClicked:); [self addSubview: browser]; self.menu = [NSMenu new]; self.menu.delegate = self; self.accessibilityLabel = @"column view";
	}
	return self;
}
- (void)fitBrowser
{
	NSInteger n = browser.lastColumn + 1; if (n < 1) n = 1; NSInteger fit = MAX(1, (NSInteger)floor(NSWidth(self.bounds) / kColumnW)); CGFloat w = MIN(NSWidth(self.bounds), MIN(n, fit) * kColumnW + 1);       /* whole columns only: the left edge of the first visible column is flush */
	if (fabs(NSWidth(browser.frame) - w) > 0.5 || NSHeight(browser.frame) != NSHeight(self.bounds)) browser.frame = NSMakeRect(0, 0, w, NSHeight(self.bounds));
}
- (void)resizeSubviewsWithOldSize:(NSSize)o { [super resizeSubviewsWithOldSize: o]; [self fitBrowser]; }
/* the real Finder's column view shows the whole path: the columns from the root to the window's folder, the last one the folder's own contents (the browser scrolls to the right end); the index path of the folder in the tree is `chain` */
- (void)buildChain
{
	chain = nil; chainCols = 0; NSString *parent = @"/"; NSIndexPath *ip = nil;
	for (NSString *comp in folder.pathComponents) {
		if ([comp isEqualToString: @"/"]) continue; NSString *p = [parent stringByAppendingPathComponent: comp]; NSUInteger i = [[self childrenOf: parent] indexOfObject: p]; if (i == NSNotFound) break;
		ip = ip ? [ip indexPathByAddingIndex: i] : [NSIndexPath indexPathWithIndex: i]; chainCols++; parent = p;
	}
	chain = ip;
}
/* the browser shows the last column.  NSBrowser's scrollColumnToVisible: moves nothing under the glass AppKit (SDK 26: the clip bounds of the browser's own scroll view stay at 0, measured with the
 * logs below: not at once, not 1.5 s later), so when the column is still not in view the browser's scroll view is moved by hand: the clip view scrolled to the right edge of the last column (the
 * same bounds origin that the classic scrollColumnToVisible: leaves). */
- (id)browserScrollView { id sv = nil; for (id v in [(id)browser valueForKey: @"subviews"]) if ([v isKindOfClass: NSClassFromString(@"NSScrollView")]) sv = v; return sv; }
- (void)logScroll:(NSString *)why
{
	id sv = [self browserScrollView], clip = [sv valueForKey: @"contentView"], doc = [sv valueForKey: @"documentView"];
	FCDebug(@"column view (%@): lastColumn %ld, browser frame %@, scroll view %@ clip bounds %@ document frame %@ visible %@", why, (long)browser.lastColumn, NSStringFromRect(browser.frame), [sv class], NSStringFromRect([[clip valueForKey: @"bounds"] rectValue]), NSStringFromRect([[doc valueForKey: @"frame"] rectValue]), NSStringFromRect([[sv valueForKey: @"documentVisibleRect"] rectValue]));
}
- (void)showLastColumn:(NSString *)why
{
	[browser scrollColumnToVisible: browser.lastColumn];
	id sv = [self browserScrollView], clip = [sv valueForKey: @"contentView"], doc = [sv valueForKey: @"documentView"];
	if (sv && clip && doc && browser.lastColumn >= 0) {
		NSRect cb = [[clip valueForKey: @"bounds"] rectValue], df = [[doc valueForKey: @"frame"] rectValue];
		CGFloat x = MAX(0, NSWidth(df) - NSWidth(cb));				/* the browser's document ends with the last column */
		if (NSMinX(cb) < x - 0.5) {						/* the last column is not (fully) in view */
			((void (*)(id, SEL, NSPoint))objc_msgSend)(clip, NSSelectorFromString(@"scrollToPoint:"), NSMakePoint(x, NSMinY(cb)));
			((void (*)(id, SEL, id))objc_msgSend)(sv, NSSelectorFromString(@"reflectScrolledClipView:"), clip);
		}
	}
	if (access("/tmp/finder-debug", F_OK) == 0) { [self logScroll: why]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self logScroll: [why stringByAppendingString: @" +1s"]]; }); }
}
- (void)setFolder:(NSString *)path { folder = [path copy]; [kids removeAllObjects]; [browser loadColumnZero]; [self buildChain]; if (chain) browser.selectionIndexPaths = @[ chain ]; [self fitBrowser]; [self showLastColumn: @"setFolder"]; dispatch_async(dispatch_get_main_queue(), ^{ [self showLastColumn: @"next runloop"]; }); }
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; if (self.window) [self showLastColumn: @"in window"]; }
- (void)reload { NSArray *sel = [self selectedPaths]; [kids removeAllObjects]; [browser reloadColumn: 0]; if (chain) browser.selectionIndexPaths = @[ chain ]; if (sel.count) [self selectPaths: sel]; }
- (NSUInteger)itemCount { return [self childrenOf: folder].count; }
- (NSArray *)childrenOf:(NSString *)dir
{
	NSArray *c = kids[dir]; if (c) return c; NSMutableArray *a = [NSMutableArray array];
	for (NSString *n in [[[NSFileManager defaultManager] contentsOfDirectoryAtPath: dir error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)]) if (![n hasPrefix: @"."]) [a addObject: [dir stringByAppendingPathComponent: n]];
	kids[dir] = a; return a;
}
/* the selection is what the user chose after the path: the selection of the deepest column, unless that is only the path's own folder */
- (NSArray<NSString *> *)selectedPaths
{
	NSMutableArray *a = [NSMutableArray array];
	for (NSIndexPath *ip in browser.selectionIndexPaths) { id item = [browser itemAtIndexPath: ip]; if ([item isKindOfClass: [NSString class]]) [a addObject: item]; }
	if (a.count == 1 && [a[0] isEqualToString: folder]) return @[];
	return a;
}
- (void)selectPaths:(NSArray<NSString *> *)paths
{
	NSMutableArray *ips = [NSMutableArray array];
	for (NSString *p in paths) { if (![p.stringByDeletingLastPathComponent isEqualToString: folder] || !chain) continue; NSUInteger i = [[self childrenOf: folder] indexOfObject: p]; if (i != NSNotFound) [ips addObject: [chain indexPathByAddingIndex: i]]; }
	if (ips.count) { browser.selectionIndexPaths = ips; [self fitBrowser]; }
}
- (NSRect)quickLookWindowRectForPath:(NSString *)p
{
	NSString *parent = p.stringByDeletingLastPathComponent; NSInteger col = (NSInteger)p.pathComponents.count - 2; NSUInteger row = [[self childrenOf: parent] indexOfObject: p]; if (col < 0 || row == NSNotFound || col > browser.lastColumn) return NSZeroRect;
	NSRect rr = [browser frameOfRow: (NSInteger)row inColumn: col]; NSRect ir = NSMakeRect(NSMinX(rr) + 8, NSMidY(rr) - 8, 16, 16); NSRect w = [browser convertRect: ir toView: nil];
	FCDebug(@"column quick look: %@ col %ld row %lu row frame %@ bounds %@ window rect %@", p.lastPathComponent, (long)col, (unsigned long)row, NSStringFromRect(rr), NSStringFromRect(browser.bounds), NSStringFromRect(w));
	return NSIntersectsRect(w, [self convertRect: self.bounds toView: nil]) ? w : NSZeroRect;
}
- (NSImage *)quickLookImageForPath:(NSString *)p { return icons[p]; }
- (void)beginRename { NSArray *sel = [self selectedPaths]; if (sel.count != 1) return; __weak FCColumnContent *w = self; FCShowRenamePanel(sel[0], ^(NSString *to) { FCColumnContent *x = w; if (!x || !to) return; [x reload]; [x selectPaths: @[ to ]]; [x->owner selectionChanged]; }); }
- (void)selectAll { if (!chain) return; NSMutableArray *ips = [NSMutableArray array]; NSUInteger n = [self childrenOf: folder].count; for (NSUInteger i = 0; i < n; i++) [ips addObject: [chain indexPathByAddingIndex: i]]; browser.selectionIndexPaths = ips; [self fitBrowser]; }
- (void)deselectAll { browser.selectionIndexPaths = chain ? @[ chain ] : @[]; [self fitBrowser]; }
/* the context menu (FCMenu.m): the item under the pointer, or the window background */
- (void)menuNeedsUpdate:(NSMenu *)m { NSInteger c = browser.clickedColumn, r = browser.clickedRow; id it = c >= 0 && r >= 0 ? [browser itemAtRow: r inColumn: c] : nil; FCFillContextMenu(m, [it isKindOfClass: [NSString class]] ? it : nil); }
- (void)doubleClicked:(id)s { for (NSString *p in [self selectedPaths]) [owner openItem: p]; }
/* the delegate: the root is the window's folder; a child is a path; a folder is not a leaf */
- (id)rootItemForBrowser:(NSBrowser *)b { return @"/"; }
- (NSInteger)browser:(NSBrowser *)b numberOfChildrenOfItem:(id)item { return (NSInteger)[self childrenOf: item].count; }
- (id)browser:(NSBrowser *)b child:(NSInteger)index ofItem:(id)item { return [self childrenOf: item][index]; }
- (BOOL)browser:(NSBrowser *)b isLeafItem:(id)item { return !FCPathIsFolderLike(item); }
- (id)browser:(NSBrowser *)b objectValueForItem:(id)item { return [item lastPathComponent]; }
- (void)browserSelectionDidChange:(NSBrowser *)b { [self fitBrowser]; [self showLastColumn: @"selection"]; [owner selectionChanged]; }
@end
