/* The list view (columns 310 / 181 / 97 / 131 in a 720 wide list, rows 20 high, as measured on the real Finder): AppKit's NSTableView with the Finder's columns (Name, Date Modified, Size, Kind), sorted by a click on a header. */
#import "FCBrowser.h"
#import "FCEntry.h"

@interface FCListContent () <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate>
@end

@implementation FCListContent
{ NSScrollView *scroll; NSTableView *table; NSMutableArray<FCEntry *> *entries, *all; NSString *filter; NSString *folder; NSString *sortKey; BOOL ascending; NSDateFormatter *dates; }
@synthesize owner;
- (instancetype)initWithFrame:(NSRect)f
{
	if ((self = [super initWithFrame: f])) {
		sortKey = @"name"; ascending = YES; dates = [NSDateFormatter new]; dates.dateStyle = NSDateFormatterMediumStyle; dates.timeStyle = NSDateFormatterShortStyle; dates.doesRelativeDateFormatting = YES;
		scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO;
		table = [[NSTableView alloc] initWithFrame: scroll.bounds]; table.dataSource = self; table.delegate = self; table.allowsMultipleSelection = YES; table.usesAlternatingRowBackgroundColors = YES; table.rowSizeStyle = NSTableViewRowSizeStyleCustom; table.rowHeight = 20; table.intercellSpacing = NSMakeSize(0, 0);
		for (NSArray *c in @[ @[ @"name", @"Name", @310 ], @[ @"modified", @"Date Modified", @181 ], @[ @"size", @"Size", @97 ], @[ @"kind", @"Kind", @131 ] ]) { NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: c[0]]; col.title = c[1]; col.width = [c[2] doubleValue]; col.minWidth = 60; [table addTableColumn: col]; }
		table.target = self; table.doubleAction = @selector(doubleClicked:); scroll.documentView = table; [self addSubview: scroll]; self.accessibilityLabel = @"list view";
	}
	return self;
}
- (void)resortEntries
{
	NSString *k = sortKey; BOOL asc = ascending;
	[entries sortUsingComparator: ^NSComparisonResult(FCEntry *a, FCEntry *b) {
		NSComparisonResult r = NSOrderedSame;
		if ([k isEqualToString: @"modified"]) r = [a->modified compare: b->modified]; else if ([k isEqualToString: @"size"]) r = a->size < b->size ? NSOrderedAscending : a->size > b->size ? NSOrderedDescending : NSOrderedSame;
		else if ([k isEqualToString: @"kind"]) r = [[a kindString] localizedStandardCompare: [b kindString]]; else r = [a->name localizedStandardCompare: b->name];
		if (r == NSOrderedSame) r = [a->name localizedStandardCompare: b->name]; return asc ? r : (NSComparisonResult)-r;
	}];
}
- (void)setFolder:(NSString *)path { folder = [path copy]; entries = nil; [self reload]; }
- (void)reload
{
	NSArray *sel = [self selectedPaths]; all = [[FCEntry entriesOfFolder: folder showHidden: NO] mutableCopy]; entries = all;
	for (FCEntry *e in entries) { __weak FCListContent *w = self; [e loadIconPixels: 16 changed: ^{ FCListContent *s = w; [s->table reloadData]; }]; }
	[self applyFilter]; [self resortEntries]; [table reloadData]; [self selectPaths: sel]; [owner selectionChanged];
}
- (void)applyFilter { if (!filter.length) { entries = [all mutableCopy]; return; } NSMutableArray *a = [NSMutableArray array]; for (FCEntry *e in all) if ([e->name rangeOfString: filter options: NSCaseInsensitiveSearch].location != NSNotFound) [a addObject: e]; entries = a; }
- (void)setFilter:(NSString *)t { filter = [t copy]; [self reload]; }
- (void)setSortKey:(NSString *)k { if ([k isEqualToString: @"none"]) k = @"name"; sortKey = [k copy]; ascending = YES; [self resortEntries]; [table reloadData]; }
- (NSUInteger)itemCount { return entries.count; }
- (NSArray<NSString *> *)selectedPaths { NSMutableArray *a = [NSMutableArray array]; [table.selectedRowIndexes enumerateIndexesUsingBlock: ^(NSUInteger i, BOOL *stop) { if (i < entries.count) [a addObject: entries[i]->path]; }]; return a; }
- (void)selectPaths:(NSArray<NSString *> *)paths { NSMutableIndexSet *s = [NSMutableIndexSet indexSet]; for (NSUInteger i = 0; i < entries.count; i++) if ([paths containsObject: entries[i]->path]) [s addIndex: i]; [table selectRowIndexes: s byExtendingSelection: NO]; }
- (void)selectAll { [table selectAll: nil]; }
- (void)deselectAll { [table deselectAll: nil]; }
- (void)beginRename
{
	NSInteger r = table.selectedRow; if (r < 0) return; NSTableCellView *cv = [table viewAtColumn: 0 row: r makeIfNecessary: YES]; cv.textField.editable = YES; cv.textField.delegate = self; [table editColumn: 0 row: r withEvent: nil select: YES];
}
- (void)controlTextDidEndEditing:(NSNotification *)n
{
	NSTextField *tf = n.object; NSInteger r = [table rowForView: tf]; if (r < 0 || r >= (NSInteger)entries.count) return; FCEntry *e = entries[r]; NSString *to = FCRenamePath(e->path, tf.stringValue); tf.editable = NO; if (to) { e->path = to; e->name = tf.stringValue; }
	[self reload];
}
- (void)doubleClicked:(id)s { NSInteger r = table.clickedRow; if (r >= 0 && r < (NSInteger)entries.count) [owner openItem: entries[r]->path]; }
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return (NSInteger)entries.count; }
- (NSView *)tableView:(NSTableView *)t viewForTableColumn:(NSTableColumn *)c row:(NSInteger)row
{
	FCEntry *e = entries[row]; NSString *id_ = c.identifier; NSTableCellView *cv = [t makeViewWithIdentifier: id_ owner: self];
	if (!cv) {
		cv = [[NSTableCellView alloc] initWithFrame: NSMakeRect(0, 0, c.width, 20)]; cv.identifier = id_; NSTextField *tf = [[NSTextField alloc] initWithFrame: NSZeroRect]; tf.bordered = NO; tf.drawsBackground = NO; tf.editable = NO; tf.font = [NSFont systemFontOfSize: 13]; tf.lineBreakMode = NSLineBreakByTruncatingMiddle;
		if ([id_ isEqualToString: @"name"]) { NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(6, 2, 16, 16)]; [cv addSubview: iv]; cv.imageView = iv; tf.frame = NSMakeRect(28, 1, c.width - 32, 17); } else { tf.frame = NSMakeRect(2, 1, c.width - 12, 17); tf.textColor = NSColor.secondaryLabelColor; if ([id_ isEqualToString: @"size"]) tf.alignment = NSTextAlignmentRight; }
		tf.autoresizingMask = NSViewWidthSizable; [cv addSubview: tf]; cv.textField = tf;
	}
	if ([id_ isEqualToString: @"name"]) { cv.textField.stringValue = e->name; cv.imageView.image = e->icon; }
	else if ([id_ isEqualToString: @"modified"]) cv.textField.stringValue = FCListDateString(e->modified);
	else if ([id_ isEqualToString: @"size"]) cv.textField.stringValue = FCPathIsFolderLike(e->path) ? @"--" : FCByteString(e->size);
	else cv.textField.stringValue = FCListKindString(e->path);
	return cv;
}
- (void)tableView:(NSTableView *)t didClickTableColumn:(NSTableColumn *)c { NSString *k = c.identifier; if ([k isEqualToString: sortKey]) ascending = !ascending; else { sortKey = k; ascending = YES; } NSArray *sel = [self selectedPaths]; [self resortEntries]; [table reloadData]; [self selectPaths: sel]; }
- (void)tableViewSelectionDidChange:(NSNotification *)n { [owner selectionChanged]; }
@end
