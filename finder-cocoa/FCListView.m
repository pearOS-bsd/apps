/* The list view (columns 310 / 181 / 97 / 131 in a 720 wide list, rows 20 high, as measured on the real Finder): AppKit's NSOutlineView (folders have disclosure triangles) with the Finder's columns (Name, Date Modified, Size, Kind), sorted by a click on a header. */
#import "FCBrowser.h"
#import "FCEntry.h"

@interface FCListContent () <NSOutlineViewDataSource, NSOutlineViewDelegate, NSTextFieldDelegate, NSMenuDelegate>
@end

@implementation FCListContent
{ NSScrollView *scroll; NSOutlineView *table; NSMutableArray<FCEntry *> *entries, *all; NSString *filter; NSString *folder; NSString *sortKey; BOOL ascending; NSMutableDictionary<NSString *, FCEntry *> *byPath; NSMutableSet<NSString *> *expanded; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		sortKey = @"name"; ascending = YES; byPath = [NSMutableDictionary dictionary]; expanded = [NSMutableSet set];
		scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO;
		table = [[NSOutlineView alloc] initWithFrame: scroll.bounds]; table.style = NSTableViewStyleInset; table.dataSource = self; table.delegate = self; table.allowsMultipleSelection = YES; table.usesAlternatingRowBackgroundColors = YES; table.rowSizeStyle = NSTableViewRowSizeStyleCustom; table.rowHeight = 20; table.intercellSpacing = NSMakeSize(0, 0);
		for (NSArray *c in @[ @[ @"name", @"Name", @310 ], @[ @"modified", @"Date Modified", @181 ], @[ @"size", @"Size", @97 ], @[ @"kind", @"Kind", @131 ] ]) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; col.minWidth = 60; [table addTableColumn: col]; if (!table.outlineTableColumn || [c[0] isEqualToString: @"name"]) table.outlineTableColumn = col; }
		table.target = self; table.doubleAction = @selector(doubleClicked:); table.menu = [NSMenu new]; table.menu.delegate = self; scroll.documentView = table; [self addSubview: scroll]; self.accessibilityLabel = @"list view";
	}
	return self;
}
/* the list has the key focus when it appears (as the icon view does): its selection is drawn in the accent colour, not the grey of an inactive table */
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; if (self.window) [self.window makeFirstResponder: table]; }
- (void)sortArray:(NSMutableArray<FCEntry *> *)a
{
	NSString *k = sortKey; BOOL asc = ascending;
	[a sortUsingComparator: ^NSComparisonResult(FCEntry *x, FCEntry *y) {
		NSComparisonResult r = NSOrderedSame;
		if ([k isEqualToString: @"modified"]) r = [x->modified compare: y->modified]; else if ([k isEqualToString: @"size"]) r = x->size < y->size ? NSOrderedAscending : x->size > y->size ? NSOrderedDescending : NSOrderedSame;
		else if ([k isEqualToString: @"kind"]) r = [FCListKindString(x->path) localizedStandardCompare: FCListKindString(y->path)]; else r = [x->name localizedStandardCompare: y->name];
		if (r == NSOrderedSame) r = [x->name localizedStandardCompare: y->name]; return asc ? r : (NSComparisonResult)-r;
	}];
	for (FCEntry *e in a) if (e->children) [self sortArray: e->children];
}
- (void)resortEntries { [self sortArray: entries]; }
/* the icon arrives later, on the main queue: the name cell of its row gets the image (a whole reloadData for every icon re-enters the data source while the table is being built, and
 * the view or the entry may be gone by then: both are weak and checked, and a table that left its window is left alone) */
- (void)loadIcon:(FCEntry *)e
{
	__weak FCListContent *w = self; __weak FCEntry *we = e;
	[e loadIconPixels: 16 changed: ^{
		FCListContent *s = w; FCEntry *x = we; NSOutlineView *t = s ? s->table : nil; if (!s || !x || !t || !t.window) return;
		NSInteger r = [t rowForItem: x]; if (r < 0) return; NSTableCellView *cv = [t viewAtColumn: 0 row: r makeIfNecessary: NO]; if (cv) cv.imageView.image = x->icon;
	}];
}
- (NSMutableArray<FCEntry *> *)childrenOf:(FCEntry *)e
{
	if (!e->children) { e->children = [[FCEntry entriesOfFolder: e->path showHidden: NO] mutableCopy]; for (FCEntry *c in e->children) { byPath[c->path] = c; [self loadIcon: c]; } [self sortArray: e->children]; }
	return e->children;
}
- (void)setFolder:(NSString *)path { folder = [path copy]; entries = nil; [expanded removeAllObjects]; [self reload]; }
- (void)reload
{
	NSArray *sel = [self selectedPaths]; all = [[FCEntry entriesOfFolder: folder showHidden: NO] mutableCopy]; entries = all; [byPath removeAllObjects];
	for (FCEntry *e in entries) { byPath[e->path] = e; [self loadIcon: e]; }
	[self applyFilter]; [self resortEntries]; [table reloadData];
	/* folders that were open stay open */
	for (NSString *p in [[expanded allObjects] sortedArrayUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { return x.length < y.length ? NSOrderedAscending : x.length > y.length ? NSOrderedDescending : NSOrderedSame; }]) { FCEntry *e = byPath[p]; if (e) [table expandItem: e]; }
	[self selectPaths: sel]; [owner selectionChanged];
}
- (void)applyFilter { if (!filter.length) { entries = [all mutableCopy]; return; } NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in all) if ([e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e]; entries = a; }
- (void)setFilter:(NSString *)t { filter = [t copy]; [self reload]; }
- (void)setSortKey:(NSString *)k { if ([k isEqualToString: @"none"]) k = @"name"; sortKey = [k copy]; ascending = YES; [self resortEntries]; [table reloadData]; }
- (NSUInteger)itemCount { return entries.count; }
- (NSArray<NSString *> *)selectedPaths { NSMutableArray *a = [NSMutableArray array]; [table.selectedRowIndexes enumerateIndexesUsingBlock: ^(NSUInteger i, BOOL *stop) { FCEntry *e = [table itemAtRow: (NSInteger)i]; if (e) [a addObject: e->path]; }]; return a; }
- (void)selectPaths:(NSArray<NSString *> *)paths
{
	NSMutableIndexSet *s = [NSMutableIndexSet indexSet]; for (NSString *p in paths) { FCEntry *e = byPath[p]; NSInteger r = e ? [table rowForItem: e] : -1; if (r >= 0) [s addIndex: (NSUInteger)r]; }
	[table selectRowIndexes: s byExtendingSelection: NO]; if (s.count && table.window && table.window.firstResponder != table) [table.window makeFirstResponder: table];       /* a selection is drawn in the accent colour only while the table has the focus */
	FCDebug(@"list: style %ld first responder %@ window key %d", (long)table.style, table.window.firstResponder, (int)table.window.isKeyWindow);
}
- (NSRect)quickLookWindowRectForPath:(NSString *)p
{
	FCEntry *e = byPath[p]; NSInteger r = e ? [table rowForItem: e] : -1; if (r < 0) return NSZeroRect;
	NSTableCellView *cv = [table viewAtColumn: 0 row: r makeIfNecessary: NO]; NSRect ir = cv.imageView ? [table convertRect: cv.imageView.bounds fromView: cv.imageView] : NSMakeRect(NSMinX([table frameOfCellAtColumn: 0 row: r]) + 2, NSMinY([table rectOfRow: r]) + 2, 16, 16);
	return NSIntersectsRect(ir, table.visibleRect) ? [table convertRect: ir toView: nil] : NSZeroRect;
}
- (NSImage *)quickLookImageForPath:(NSString *)p { return byPath[p]->icon; }
- (void)selectAll { [table selectAll: nil]; }
- (void)deselectAll { [table deselectAll: nil]; }
- (void)beginRename
{
	NSInteger r = table.selectedRow; if (r < 0) return; NSTableCellView *cv = [table viewAtColumn: 0 row: r makeIfNecessary: YES]; cv.textField.editable = YES; cv.textField.delegate = self; [table editColumn: 0 row: r withEvent: nil select: YES];
}
- (void)controlTextDidEndEditing:(NSNotification *)n
{
	NSTextField *tf = n.object; NSInteger r = [table rowForView: tf]; FCEntry *e = r >= 0 ? [table itemAtRow: r] : nil; if (!e) return; NSString *to = FCRenamePath(e->path, tf.stringValue); tf.editable = NO; if (to) { e->path = to; e->name = tf.stringValue; }
	[self reload];
}
/* the context menu (FCMenu.m): the row under the pointer, or the window background */
- (void)menuNeedsUpdate:(NSMenu *)m { NSInteger r = table.clickedRow; FCEntry *e = r >= 0 ? [table itemAtRow: r] : nil; FCFillContextMenu(m, e ? e->path : nil); }
- (void)doubleClicked:(id)s { NSInteger r = table.clickedRow; FCEntry *e = r >= 0 ? [table itemAtRow: r] : nil; if (e) [owner openItem: e->path]; }
/* the outline's data: the items are FCEntry; a folder's children are read when it is first opened */
- (NSInteger)outlineView:(NSOutlineView *)o numberOfChildrenOfItem:(id)item { return item ? (NSInteger)[self childrenOf: item].count : (NSInteger)entries.count; }
- (id)outlineView:(NSOutlineView *)o child:(NSInteger)i ofItem:(id)item { return item ? [self childrenOf: item][i] : entries[i]; }
- (BOOL)outlineView:(NSOutlineView *)o isItemExpandable:(id)item { return FCPathIsFolderLike(((FCEntry *)item)->path); }
- (void)outlineViewItemDidExpand:(NSNotification *)n { FCEntry *e = n.userInfo[@"NSObject"]; if (e) [expanded addObject: e->path]; }
- (void)outlineViewItemDidCollapse:(NSNotification *)n { FCEntry *e = n.userInfo[@"NSObject"]; if (e) [expanded removeObject: e->path]; }
- (NSView *)outlineView:(NSOutlineView *)t viewForTableColumn:(NSTableColumn *)c item:(id)item
{
	FCEntry *e = item; NSString *id_ = c.identifier; NSTableCellView *cv = [t makeViewWithIdentifier: id_ owner: self];
	if (!cv) {
		cv = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 20)]; cv.identifier = id_; NSTextField *tf = [[NSTextField alloc] initWithFrame: NSZeroRect]; tf.bordered = NO; tf.drawsBackground = NO; tf.editable = NO; tf.font = [NSFont systemFontOfSize: 13]; tf.lineBreakMode = NSLineBreakByTruncatingMiddle;
		if ([id_ isEqualToString: @"name"]) { NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(2, 2, 16, 16)]; [cv addSubview: iv]; cv.imageView = iv; tf.frame = NSMakeRect(24, 1, c.width - 28, 17); } else { tf.frame = NSMakeRect(2, 1, c.width - 12, 17); tf.textColor = NSColor.secondaryLabelColor; if ([id_ isEqualToString: @"size"]) tf.alignment = NSTextAlignmentRight; }
		tf.autoresizingMask = NSViewWidthSizable; [cv addSubview: tf]; cv.textField = tf;
	}
	if ([id_ isEqualToString: @"name"]) { cv.textField.stringValue = e->name; cv.imageView.image = e->icon; }
	else if ([id_ isEqualToString: @"modified"]) cv.textField.stringValue = FCListDateString(e->modified);
	else if ([id_ isEqualToString: @"size"]) cv.textField.stringValue = FCPathIsFolderLike(e->path) ? @"--" : FCByteString(e->size);
	else cv.textField.stringValue = FCListKindString(e->path);
	return cv;
}
- (void)outlineView:(NSOutlineView *)o didClickTableColumn:(NSTableColumn *)c { [self tableView: o didClickTableColumn: c]; }
- (void)tableView:(NSTableView *)t didClickTableColumn:(NSTableColumn *)c { NSString *k = c.identifier; if ([k isEqualToString: sortKey]) ascending = !ascending; else { sortKey = k; ascending = YES; } NSArray *sel = [self selectedPaths]; [self resortEntries]; [table reloadData]; [self selectPaths: sel]; }
- (void)outlineViewSelectionDidChange:(NSNotification *)n { [owner selectionChanged]; }
- (void)tableViewSelectionDidChange:(NSNotification *)n { [owner selectionChanged]; }
@end
