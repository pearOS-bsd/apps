/* The list view (columns 310 / 181 / 97 / 131 in a 720 wide list, rows 20 high, as measured on the real Finder): AppKit's NSOutlineView (folders have disclosure triangles) with the Finder's columns (Name, Date Modified, Size, Kind), sorted by a click on a header. */
#import "FCBrowser.h"
#import "FCEntry.h"
#import "FCViewOptions.h"
extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey);

/* a Group By header row of the outline */
@interface FCListGroup : NSObject { @public NSString *title; NSMutableArray<FCEntry *> *items; } @end
@implementation FCListGroup @end

/* the header cell of a list column: the title of the Name column is aligned with the names (20 pt in, past the icon column) and the sorted column's title is semibold with a chevron, as in the Tahoe Finder (measured: Name at x 428 against the name text at 427; the other titles start where their column's text does) */
@interface FCHeaderCell : NSTableHeaderCell { @public CGFloat inset; BOOL sorted; } @end
@implementation FCHeaderCell
- (void)drawInteriorWithFrame:(NSRect)f inView:(NSView *)v { f.origin.x += inset; f.size.width -= inset; [super drawInteriorWithFrame: f inView: v]; }
@end

/* a cell whose text turns white when its row is selected (emphasized): the secondary-colour columns keep their grey otherwise (the Mac's selected row is white across all columns) */
@interface FCListCell : NSTableCellView { @public BOOL secondary; } @end
@implementation FCListCell
- (void)setBackgroundStyle:(NSInteger)s { [super setBackgroundStyle: s]; if (secondary) self.textField.textColor = s == 1 ? NSColor.alternateSelectedControlTextColor : NSColor.secondaryLabelColor; }
@end

@interface FCListContent () <NSOutlineViewDataSource, NSOutlineViewDelegate, NSTextFieldDelegate, NSMenuDelegate>
@end

@implementation FCListContent
{ NSScrollView *scroll; NSOutlineView *table; NSMutableArray<FCEntry *> *entries, *all; NSString *filter; NSString *folder; NSString *sortKey; BOOL ascending; NSMutableDictionary<NSString *, FCEntry *> *byPath; NSMutableSet<NSString *> *expanded; NSDictionary *vs; BOOL applied; NSMutableArray<FCListGroup *> *groups; NSString *groupKey; BOOL applying; NSMutableDictionary<NSString *, NSNumber *> *folderSizes; CGFloat tsize; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		sortKey = @"name"; ascending = YES; byPath = [NSMutableDictionary dictionary]; expanded = [NSMutableSet set];
		scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.scrollerStyle = NSScrollerStyleOverlay; scroll.drawsBackground = NO;       /* no scroller track: the Mac's list rows run to 10 pt from the window edge */
		table = [[NSOutlineView alloc] initWithFrame: scroll.bounds]; table.style = NSTableViewStyleInset; table.dataSource = self; table.delegate = self; table.allowsMultipleSelection = YES; table.usesAlternatingRowBackgroundColors = YES; table.rowSizeStyle = NSTableViewRowSizeStyleCustom; table.rowHeight = 20; table.intercellSpacing = NSMakeSize(0, 0);
		vs = FCDefaultViewSettings(FCModeList); tsize = 13; folderSizes = [NSMutableDictionary dictionary]; [self rebuildColumns];
		table.target = self; table.doubleAction = @selector(doubleClicked:); table.menu = [NSMenu new]; table.menu.delegate = self; scroll.documentView = table; [self addSubview: scroll]; self.accessibilityLabel = @"list view";
	}
	return self;
}
/* the list has the key focus when it appears (as the icon view does): its selection is drawn in the accent colour, not the grey of an inactive table */
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; if (self.window) [self.window makeFirstResponder: table]; }
/* the list's own sort: the column's key, ascending or descending as the settings say (dates: ascending = oldest first) */
static NSString *ListText(FCEntry *e, NSString *k) { if ([k isEqualToString: @"kind"]) return FCListKindString(e->path); if ([k isEqualToString: @"version"]) return @""; return e->name; }
- (void)sortArray:(NSMutableArray<FCEntry *> *)a
{
	NSString *k = sortKey; BOOL asc = ascending;
	[a sortUsingComparator: ^NSComparisonResult(FCEntry *x, FCEntry *y) {
		NSComparisonResult r = NSOrderedSame;
		if ([k isEqualToString: @"dateModified"]) r = [x->modified compare: y->modified]; else if ([k isEqualToString: @"dateCreated"]) r = [x->created compare: y->created]; else if ([k isEqualToString: @"dateLastOpened"]) r = [x->opened compare: y->opened]; else if ([k isEqualToString: @"dateAdded"]) r = [x->added compare: y->added];
		else if ([k isEqualToString: @"size"]) r = x->size < y->size ? NSOrderedAscending : x->size > y->size ? NSOrderedDescending : NSOrderedSame;
		else if ([k isEqualToString: @"label"]) { NSArray *tx = nil, *ty = nil; [[NSURL fileURLWithPath: x->path] getResourceValue: &tx forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; [[NSURL fileURLWithPath: y->path] getResourceValue: &ty forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; r = [(tx.firstObject ?: @"~") localizedStandardCompare: (ty.firstObject ?: @"~")]; }
		else { if ([k isEqualToString: @"name"] && FCFoldersFirst()) { BOOL dx = FCPathIsFolderLike(x->path), dy = FCPathIsFolderLike(y->path); if (dx != dy) return dx ? NSOrderedAscending : NSOrderedDescending; } r = [ListText(x, k) localizedStandardCompare: ListText(y, k)]; }
		if (r == NSOrderedSame) r = [x->name localizedStandardCompare: y->name]; return asc ? r : (NSComparisonResult)-r;
	}];
	for (FCEntry *e in a) if (e->children) [self sortArray: e->children];
}
/* ---- View Options (FCViewOptions.m): columns, sizes, sort and groups come from the settings ---- */
- (NSArray *)orderedColumnSpecs
{
	NSDictionary *cols = vs[@"columns"]; NSMutableArray *a = [NSMutableArray array]; for (NSDictionary *c in FCListColumnDefaults()) { NSDictionary *x = cols[c[@"identifier"]]; NSMutableDictionary *m = [c mutableCopy]; if (x) { m[@"visible"] = x[@"visible"] ?: c[@"visible"]; m[@"width"] = x[@"width"] ?: c[@"width"]; m[@"index"] = x[@"index"] ?: @99; } else m[@"index"] = @99; [a addObject: m]; }
	[a sortUsingComparator: ^NSComparisonResult(NSDictionary *x, NSDictionary *y) { return [x[@"index"] compare: y[@"index"]]; }]; return a;
}
- (void)rebuildColumns
{
	NSTableColumn *nameCol = nil; for (NSTableColumn *c in [table.tableColumns copy]) { if ([c.identifier isEqualToString: @"name"]) nameCol = c; else [table removeTableColumn: c]; }
	for (NSDictionary *c in [self orderedColumnSpecs]) {
		BOOL isName = [c[@"identifier"] isEqualToString: @"name"]; if (!isName && ![c[@"visible"] boolValue]) continue;
		NSTableColumn *col = isName ? nameCol : nil; if (!col) { col = [[NSTableColumn alloc] initWithIdentifier: c[@"identifier"]]; col.title = c[@"title"]; col.minWidth = 60; [table addTableColumn: col]; }
		col.width = [c[@"width"] doubleValue]; if (isName) table.outlineTableColumn = col;
		FCHeaderCell *hc = [[FCHeaderCell alloc] initTextCell: c[@"title"] ?: @"Name"]; BOOL srt = [c[@"identifier"] isEqualToString: sortKey ?: @"name"]; hc->inset = isName ? 20 : 0; hc.font = [NSFont systemFontOfSize: 11 weight: srt ? NSFontWeightSemibold : NSFontWeightRegular]; hc.textColor = srt ? NSColor.labelColor : NSColor.secondaryLabelColor; hc.attributedStringValue = [[NSAttributedString alloc] initWithString: c[@"title"] ?: @"Name" attributes: @{ NSFontAttributeName: hc.font, NSForegroundColorAttributeName: hc.textColor }]; col.headerCell = hc;       /* the sorted column's title is the strong one (38 in Light, 221 in Dark), the others are secondary (128, 158) */
		[table setIndicatorImage: srt ? FCSymbol(ascending ? @"chevron.up" : @"chevron.down", 9, 110) : nil inTableColumn: col];
	}
}
- (void)applyViewSettings:(NSDictionary *)s
{
	applying = YES; vs = [s copy]; tsize = [s[@"textSize"] doubleValue] ?: 13; BOOL large = [s[@"iconSize"] intValue] >= 32; table.rowHeight = large ? 36 : MAX(20, ceil(tsize * 1.5)); FCDebug(@"list apply: iconSize %@ textSize %@ -> rowHeight %.0f (table says %.0f, style %ld)", s[@"iconSize"], s[@"textSize"], (double)table.rowHeight, (double)table.rowHeight, (long)table.rowSizeStyle); [self rebuildColumns];
	NSString *sc = FCSortKeyName(s[@"sortColumn"] ?: @"name"); sortKey = sc; id asc = s[@"columns"][sc][@"ascending"]; ascending = asc ? [asc boolValue] : YES;
	groupKey = [s[@"groupBy"] isEqual: @"none"] ? nil : s[@"groupBy"]; [folderSizes removeAllObjects]; if (folder) { NSArray *sel = [self selectedPaths]; [self reload]; [self selectPaths: sel]; }
	applying = NO; applied = YES;
}
/* the columns' widths and order are kept in the settings when the user changes them */
- (void)columnsChanged
{
	if (applying || !table.window || !applied) return; NSMutableDictionary *cols = [vs[@"columns"] mutableCopy] ?: [NSMutableDictionary dictionary]; NSUInteger i = 0;
	for (NSTableColumn *c in table.tableColumns) { NSMutableDictionary *x = [cols[c.identifier] mutableCopy] ?: [NSMutableDictionary dictionary]; x[@"width"] = @((int)c.width); x[@"index"] = @(i++); x[@"visible"] = @YES; cols[c.identifier] = x; }
	NSMutableDictionary *n = [vs mutableCopy]; n[@"columns"] = cols; vs = n; [(FCBrowser *)owner viewSettings][@"columns"] = cols; [(FCBrowser *)owner storeViewSettings];
}
- (void)outlineViewColumnDidResize:(NSNotification *)n { [self columnsChanged]; }
- (void)outlineViewColumnDidMove:(NSNotification *)n { [self columnsChanged]; }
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
	[self applyFilter]; [self resortEntries]; [self regroup]; [table reloadData]; if (groups) for (FCListGroup *g in groups) [table expandItem: g];
	/* folders that were open stay open */
	for (NSString *p in [[expanded allObjects] sortedArrayUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { return x.length < y.length ? NSOrderedAscending : x.length > y.length ? NSOrderedDescending : NSOrderedSame; }]) { FCEntry *e = byPath[p]; if (e) [table expandItem: e]; }
	[self selectPaths: sel]; [owner selectionChanged];
}
- (void)regroup
{
	groups = nil; if (!groupKey.length) return; NSString *gk = groupKey; NSArray *gs = FCGroupEntries(entries, gk); if (!gs) return; groups = [NSMutableArray array];
	for (NSDictionary *d in gs) { FCListGroup *g = [FCListGroup new]; g->title = d[@"title"]; g->items = [d[@"entries"] mutableCopy]; [self sortArray: g->items]; [groups addObject: g]; }
}
- (void)applyFilter { if (!filter.length) { entries = [all mutableCopy]; return; } NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in all) if ([e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e]; entries = a; }
- (void)setFilter:(NSString *)t { filter = [t copy]; [self reload]; }
- (void)setSortKey:(NSString *)k { if ([k isEqualToString: @"none"]) k = @"name"; sortKey = FCSortKeyName(k); ascending = YES; [self resortEntries]; [self regroup]; [table reloadData]; }
- (NSUInteger)itemCount { return entries.count; }
- (NSArray<NSString *> *)selectedPaths { NSMutableArray *a = [NSMutableArray array]; [table.selectedRowIndexes enumerateIndexesUsingBlock: ^(NSUInteger i, BOOL *stop) { id e = [table itemAtRow: (NSInteger)i]; if ([e isKindOfClass: [FCEntry class]]) [a addObject: ((FCEntry *)e)->path]; }]; return a; }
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
	NSTextField *tf = n.object; NSInteger r = [table rowForView: tf]; FCEntry *e = r >= 0 ? [table itemAtRow: r] : nil; if (![e isKindOfClass: [FCEntry class]]) return; NSString *to = FCRenamePath(e->path, tf.stringValue); tf.editable = NO; if (to) { e->path = to; e->name = tf.stringValue; }
	[self reload];
}
/* the context menu (FCMenu.m): the row under the pointer, or the window background */
- (void)menuNeedsUpdate:(NSMenu *)m { NSInteger r = table.clickedRow; id e = r >= 0 ? [table itemAtRow: r] : nil; FCFillContextMenu(m, [e isKindOfClass: [FCEntry class]] ? ((FCEntry *)e)->path : nil); }
- (void)doubleClicked:(id)s { NSInteger r = table.clickedRow; id e = r >= 0 ? [table itemAtRow: r] : nil; if ([e isKindOfClass: [FCEntry class]]) [owner openItem: ((FCEntry *)e)->path]; }
/* the outline's data: the items are FCEntry; a folder's children are read when it is first opened */
- (NSInteger)outlineView:(NSOutlineView *)o numberOfChildrenOfItem:(id)item { if (!item) return groups ? (NSInteger)groups.count : (NSInteger)entries.count; if ([item isKindOfClass: [FCListGroup class]]) return (NSInteger)((FCListGroup *)item)->items.count; return (NSInteger)[self childrenOf: item].count; }
- (id)outlineView:(NSOutlineView *)o child:(NSInteger)i ofItem:(id)item { if (!item) return groups ? groups[i] : entries[i]; if ([item isKindOfClass: [FCListGroup class]]) return ((FCListGroup *)item)->items[i]; return [self childrenOf: item][i]; }
- (BOOL)outlineView:(NSOutlineView *)o isItemExpandable:(id)item { if ([item isKindOfClass: [FCListGroup class]]) return YES; return FCPathIsFolderLike(((FCEntry *)item)->path); }
- (NSString *)outlineView:(NSOutlineView *)o typeSelectStringForTableColumn:(NSTableColumn *)c item:(id)item { return [item isKindOfClass: [FCEntry class]] ? ((FCEntry *)item)->name : nil; }
- (BOOL)outlineView:(NSOutlineView *)o isGroupItem:(id)item { return [item isKindOfClass: [FCListGroup class]]; }
- (BOOL)outlineView:(NSOutlineView *)o shouldSelectItem:(id)item { return ![item isKindOfClass: [FCListGroup class]]; }
- (void)outlineViewItemDidExpand:(NSNotification *)n { FCEntry *e = n.userInfo[@"NSObject"]; if ([e isKindOfClass: [FCEntry class]]) [expanded addObject: e->path]; }
- (void)outlineViewItemDidCollapse:(NSNotification *)n { FCEntry *e = n.userInfo[@"NSObject"]; if ([e isKindOfClass: [FCEntry class]]) [expanded removeObject: e->path]; }
static unsigned long long TreeSize(NSString *dir, int depth)
{
	unsigned long long t = 0; NSFileManager *fm = [NSFileManager defaultManager]; for (NSString *n in [fm contentsOfDirectoryAtPath: dir error: NULL]) { NSString *p = [dir stringByAppendingPathComponent: n]; NSDictionary *a = [fm attributesOfItemAtPath: p error: NULL]; if ([a[NSFileType] isEqual: NSFileTypeDirectory]) { if (depth < 12) t += TreeSize(p, depth + 1); } else t += [a[NSFileSize] unsignedLongLongValue]; }
	return t;
}
- (NSString *)sizeStringOf:(FCEntry *)e
{
	if (!FCPathIsFolderLike(e->path)) return FCByteString(e->size); if (![vs[@"calculateAllSizes"] boolValue]) return @"--";
	NSNumber *c = folderSizes[e->path]; if (c) return FCByteString(c.unsignedLongLongValue); folderSizes[e->path] = @(0); __weak FCListContent *w = self; NSString *p = e->path; __weak FCEntry *we = e;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ unsigned long long z = TreeSize(p, 0); dispatch_async(dispatch_get_main_queue(), ^{ FCListContent *s2 = w; FCEntry *x = we; if (!s2 || !x) return; s2->folderSizes[p] = @(z); NSInteger r = [s2->table rowForItem: x]; if (r >= 0) [s2->table reloadDataForRowIndexes: [NSIndexSet indexSetWithIndex: (NSUInteger)r] columnIndexes: [NSIndexSet indexSetWithIndexesInRange: NSMakeRange(0, s2->table.numberOfColumns)]]; }); });
	return @"--";
}
- (NSView *)outlineView:(NSOutlineView *)t viewForTableColumn:(NSTableColumn *)c item:(id)item
{
	if ([item isKindOfClass: [FCListGroup class]]) { NSTextField *tf = [NSTextField labelWithString: [NSString stringWithFormat: @"%@", ((FCListGroup *)item)->title]]; tf.font = [NSFont systemFontOfSize: tsize weight: NSFontWeightSemibold]; return [c.identifier isEqualToString: @"name"] ? tf : nil; }
	FCEntry *e = item; NSString *id_ = c.identifier; BOOL large = [vs[@"iconSize"] intValue] >= 32; CGFloat isz = large ? 32 : 16, rh = NSHeight(NSMakeRect(0, 0, 1, t.rowHeight)); NSTableCellView *cv = [t makeViewWithIdentifier: id_ owner: self];
	if (!cv) {
		cv = [[FCListCell alloc] initWithFrame: NSMakeRect(0, 0, c.width, rh)]; cv.identifier = id_; NSTextField *tf = [[NSTextField alloc] initWithFrame: NSZeroRect]; tf.bordered = NO; tf.drawsBackground = NO; tf.editable = NO; tf.lineBreakMode = NSLineBreakByTruncatingMiddle;
		if ([id_ isEqualToString: @"name"]) { NSImageView *iv = [[NSImageView alloc] initWithFrame: NSZeroRect]; [cv addSubview: iv]; cv.imageView = iv; } else { tf.textColor = NSColor.secondaryLabelColor; ((FCListCell *)cv)->secondary = YES; if ([id_ isEqualToString: @"size"]) tf.alignment = NSTextAlignmentRight; }
		tf.autoresizingMask = NSViewWidthSizable; [cv addSubview: tf]; cv.textField = tf;
	}
	cv.textField.font = [NSFont systemFontOfSize: tsize]; CGFloat th = ceil(tsize * 1.3);
	if ([id_ isEqualToString: @"name"]) { cv.imageView.frame = NSMakeRect(2, floor((rh - isz) / 2), isz, isz); cv.textField.frame = NSMakeRect(isz + 4, floor((rh - th) / 2), c.width - isz - 8, th); cv.textField.stringValue = e->name; cv.imageView.image = e->icon; }
	else { cv.textField.frame = NSMakeRect(0, floor((rh - th) / 2), c.width - 10, th); BOOL rel = !vs[@"useRelativeDates"] || [vs[@"useRelativeDates"] boolValue];
		cv.textField.stringValue = [id_ isEqualToString: @"dateModified"] ? FCListDateStringRelative(e->modified, rel) : [id_ isEqualToString: @"dateCreated"] ? FCListDateStringRelative(e->created, rel) : [id_ isEqualToString: @"dateLastOpened"] ? FCListDateStringRelative(e->opened, rel) : [id_ isEqualToString: @"dateAdded"] ? FCListDateStringRelative(e->added, rel)
			: [id_ isEqualToString: @"size"] ? [self sizeStringOf: e] : [id_ isEqualToString: @"kind"] ? FCListKindString(e->path) : [id_ isEqualToString: @"label"] ? ([self tagsOf: e] ?: @"--") : @"--"; }
	return cv;
}
- (NSString *)tagsOf:(FCEntry *)e { NSArray *tg = nil; [[NSURL fileURLWithPath: e->path] getResourceValue: &tg forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; return tg.count ? [tg componentsJoinedByString: @", "] : nil; }
- (void)outlineView:(NSOutlineView *)o didClickTableColumn:(NSTableColumn *)c { [self tableView: o didClickTableColumn: c]; }
- (void)tableView:(NSTableView *)t didClickTableColumn:(NSTableColumn *)c
{
	NSString *k = c.identifier; if ([k isEqualToString: sortKey]) ascending = !ascending; else { sortKey = k; ascending = [vs[@"columns"][k][@"ascending"] boolValue] || [k isEqualToString: @"name"] || [k isEqualToString: @"kind"]; } NSArray *sel = [self selectedPaths]; [self resortEntries]; [self regroup]; [table reloadData]; if (groups) for (FCListGroup *g in groups) [table expandItem: g]; [self selectPaths: sel];
	NSMutableDictionary *cols = [vs[@"columns"] mutableCopy]; NSMutableDictionary *x = [cols[k] mutableCopy] ?: [NSMutableDictionary dictionary]; x[@"ascending"] = @(ascending); cols[k] = x; [(FCBrowser *)owner changeViewSettings: @{ @"columns": cols, @"sortColumn": k }];
}
- (void)outlineViewSelectionDidChange:(NSNotification *)n { [owner selectionChanged]; }
- (void)tableViewSelectionDidChange:(NSNotification *)n { [owner selectionChanged]; }
@end
