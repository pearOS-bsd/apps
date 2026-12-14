/* The sidebar of a Finder window.  Titles, order and symbols are those of the real Finder on macOS 26.7.2 (reference pictures, test/ref): Recents and Shared on top without a title, "Favorites"
 * (Applications, Desktop, Documents, Downloads), "Locations" (iCloud Drive, the home folder, the startup disk, AirDrop, Trash), "Tags" (the colour tags).  Symbols (CoreGlyphs): clock, folder.badge.person.crop,
 * appstore (CoreGlyphsPrivate), menubar.dock.rectangle, doc, arrow.down.circle, icloud, house, internaldrive, airdrop (private), trash, circle.fill.
 * The rows are an NSOutlineView in the source list style; the section titles are group rows. */
#import "FCSidebar.h"
#import "FCVirtual.h"
#import "FCBrowser.h"
#include <unistd.h>

NSString *const FCSidebarChanged = @"FCSidebarChanged";
extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey); extern void FCMarkTemplate(NSImage *im);

/* the Settings > Sidebar entries: key, title, default */
NSArray<NSDictionary *> *FCSidebarSettingsSections(void)
{
	/* the groups and rows of Finder Settings > Sidebar as the real window lists them (Mac VM 26.7.2): key, title, default, symbol */
	return @[
		@{ @"title": @"", @"items": @[ @[ @"Recents", @"Recents", @YES, @"clock" ], @[ @"Shared", @"Shared", @YES, @"folder.badge.person.crop" ] ] },
		@{ @"title": @"Favorites", @"items": @[ @[ @"Applications", @"Applications", @YES, @"appstore" ], @[ @"Desktop", @"Desktop", @YES, @"menubar.dock.rectangle" ], @[ @"Documents", @"Documents", @YES, @"doc" ], @[ @"Downloads", @"Downloads", @YES, @"arrow.down.circle" ],
			@[ @"Movies", @"Movies", @NO, @"film" ], @[ @"Music", @"Music", @NO, @"music.note" ], @[ @"Pictures", @"Pictures", @NO, @"photo" ] ] },
		@{ @"title": @"Locations", @"items": @[ @[ @"iCloudDrive", @"iCloud Drive", @YES, @"icloud" ], @[ @"CloudStorage", @"Cloud Storage", @YES, @"icloud" ], @[ @"Home", NSUserName(), @YES, @"house" ], @[ @"Computer", @"Computer", @NO, @"desktopcomputer" ],
			@[ @"HardDisks", @"Hard disks", @YES, @"internaldrive" ], @[ @"ExternalDisks", @"External disks", @YES, @"externaldrive" ], @[ @"CDs", @"CDs, DVDs, and iOS Devices", @YES, @"opticaldisc" ], @[ @"AirDrop", @"AirDrop", @YES, @"airdrop" ],
			@[ @"Bonjour", @"Bonjour computers", @YES, @"network" ], @[ @"ConnectedServers", @"Connected servers", @YES, @"display" ], @[ @"Trash", @"Trash", @YES, @"trash" ] ] },
		@{ @"title": @"Tags", @"items": @[ @[ @"RecentTags", @"Recent Tags", @YES, @"tag" ] ] } ];
}
BOOL FCSidebarShowsTag(NSString *name) { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)[@"SidebarTag" stringByAppendingString: name], CFSTR("com.apple.finder"))); return v ? [v boolValue] : YES; }
static id PrefValue(NSString *key) { return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)[@"SidebarShow" stringByAppendingString: key], CFSTR("com.apple.finder"))); }
BOOL FCSidebarShows(NSString *key)
{
	id v = PrefValue(key); if (v) return [v boolValue];
	for (NSDictionary *s in FCSidebarSettingsSections()) for (NSArray *i in s[@"items"]) if ([i[0] isEqualToString: key]) return [i[2] boolValue];
	return YES;
}
void FCSidebarSetShows(NSString *key, BOOL on)
{
	CFPreferencesSetAppValue((__bridge CFStringRef)[@"SidebarShow" stringByAppendingString: key], on ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder"));
	[[NSNotificationCenter defaultCenter] postNotificationName: FCSidebarChanged object: nil];
}

/* a row: a group (title and children), an item (title, symbol, path) or a tag (title, colour) */
@interface FCSidebarNode : NSObject
{ @public NSString *title, *symbol, *path; NSColor *tint; NSMutableArray<FCSidebarNode *> *children; BOOL group; }
@end
@implementation FCSidebarNode @end

/* the cell: the symbol at the left, the title after it (the real rows are 32 high, the symbol 16, the title 13 pt) */
/* the glyph is a plain subview, NOT the cell's imageView: AppKit tints the imageView of a source list row with its own sidebar icon colours (an orange clock, a blue house) */
@interface FCSidebarCell : NSTableCellView
@property (strong) NSImageView *iconView;
@end
@implementation FCSidebarCell
- (void)layout
{
	[super layout]; NSRect b = self.bounds; BOOL hasImage = self.iconView != nil;       /* item rows keep the icon column even when a glyph is missing */ CGFloat x = 0;
	if (hasImage) { self.iconView.frame = NSMakeRect(x, floor((NSHeight(b) - 18) / 2), 20, 18); x += 28; }
	self.textField.frame = NSMakeRect(x, floor((NSHeight(b) - 17) / 2), MAX(10, NSWidth(b) - x - 4), 17);
}
@end

/* The selected row of the sidebar is never emphasized: the Finder's sidebar shows a light (Dark: lighter grey) rounded pill with the normal text and glyph colours, also while the sidebar has the key focus.
 * An emphasized row (the table is the first responder after a click) takes the accent material of the selection (a backdrop with a colorMonochrome filter, a softLight tint and a fill) with white text, which
 * pearOS painted as a SOLID BLACK pill (the dark glyph on it was invisible): the glass e2e shots s07-documents and s23-tab.  The grey, unemphasized material is a fill with a plus-lighter layer. */
#if !__has_include(<AppKit/NSTableRowView.h>)
@interface NSTableRowView : NSView      /* not in the open AppKit headers the Finder is built with: the class is AppKit's own, found at run time */
@property (getter=isEmphasized) BOOL emphasized;
@end
#endif
@interface FCSidebarRow : NSTableRowView
@end
@implementation FCSidebarRow
- (BOOL)isEmphasized { return NO; }
- (void)setEmphasized:(BOOL)e { [super setEmphasized: NO]; }
@end

@interface FCSidebarController () <NSOutlineViewDataSource, NSOutlineViewDelegate>
@end
@implementation FCSidebarController
{ NSScrollView *scroll; NSOutlineView *outline; NSMutableArray<FCSidebarNode *> *roots; NSString *current; BOOL syncing; }
@synthesize owner;

static FCSidebarNode *Item(NSString *title, NSString *symbol, NSString *path) { FCSidebarNode *n = [FCSidebarNode new]; n->title = title; n->symbol = symbol; n->path = path; return n; }
static FCSidebarNode *Group(NSString *title) { FCSidebarNode *n = [FCSidebarNode new]; n->title = title; n->group = YES; n->children = [NSMutableArray array]; return n; }

- (void)buildModel
{
	NSString *home = NSHomeDirectory(); NSFileManager *fm = [NSFileManager defaultManager]; roots = [NSMutableArray array];
	if (FCSidebarShows(@"Recents")) [roots addObject: Item(@"Recents", @"clock", FCPathRecents)];
	if (FCSidebarShows(@"Shared")) [roots addObject: Item(@"Shared", @"folder.badge.person.crop", FCPathShared)];
	FCSidebarNode *fav = Group(@"Favorites");
	for (NSArray *r in @[ @[ @"Applications", @"Applications", @"appstore", @"/Applications" ], @[ @"Desktop", @"Desktop", @"menubar.dock.rectangle", [home stringByAppendingPathComponent: @"Desktop"] ], @[ @"Documents", @"Documents", @"doc", [home stringByAppendingPathComponent: @"Documents"] ],
		@[ @"Downloads", @"Downloads", @"arrow.down.circle", [home stringByAppendingPathComponent: @"Downloads"] ], @[ @"Movies", @"Movies", @"film", [home stringByAppendingPathComponent: @"Movies"] ], @[ @"Music", @"Music", @"music.note", [home stringByAppendingPathComponent: @"Music"] ],
		@[ @"Pictures", @"Pictures", @"photo", [home stringByAppendingPathComponent: @"Pictures"] ] ]) if (FCSidebarShows(r[0])) [fav->children addObject: Item(r[1], r[2], r[3])];
	/* the saved searches (~/Library/Saved Searches, "Add To Sidebar") follow the favorites, with the smart folder's gear */
	for (NSString *n in [[fm contentsOfDirectoryAtPath: [home stringByAppendingPathComponent: @"Library/Saved Searches"] error: NULL] sortedArrayUsingSelector: @selector(localizedStandardCompare:)]) if ([n.pathExtension isEqualToString: @"savedSearch"]) [fav->children addObject: Item(n.stringByDeletingPathExtension, @"gearshape", [[home stringByAppendingPathComponent: @"Library/Saved Searches"] stringByAppendingPathComponent: n])];
	if (fav->children.count) [roots addObject: fav];
	FCSidebarNode *loc = Group(@"Locations");
	if (FCSidebarShows(@"iCloudDrive")) { NSString *p = [home stringByAppendingPathComponent: @"Library/Mobile Documents/com~apple~CloudDocs"]; [loc->children addObject: Item(@"iCloud Drive", @"icloud", [fm fileExistsAtPath: p] ? p : nil)]; }
	if (FCSidebarShows(@"Home")) [loc->children addObject: Item(home.lastPathComponent, @"house", home)];
	if (FCSidebarShows(@"HardDisks")) {
		NSString *disk = [fm displayNameAtPath: @"/"]; [loc->children addObject: Item(disk.length ? disk : @"Macintosh HD", @"internaldrive", @"/")];
	}
	if (FCSidebarShows(@"ExternalDisks")) for (NSString *n in [fm contentsOfDirectoryAtPath: @"/Volumes" error: NULL]) {
		if ([n hasPrefix: @"."]) continue; NSString *p = [@"/Volumes" stringByAppendingPathComponent: n]; char link[1024]; ssize_t k = readlink(p.fileSystemRepresentation, link, sizeof link - 1); if (k > 0) continue;       /* the startup disk's symlink */
		[loc->children addObject: Item(n, @"externaldrive", p)];
	}
	if (FCSidebarShows(@"AirDrop")) [loc->children addObject: Item(@"AirDrop", @"airdrop", FCPathAirDrop)];
	if (FCSidebarShows(@"Computer")) [loc->children addObject: Item(@"Computer", @"desktopcomputer", @"/")];
	if (FCSidebarShows(@"Bonjour") && PrefValue(@"Bonjour")) [loc->children addObject: Item(@"Bonjour computers", @"network", FCPathNetwork)];
	if (FCSidebarShows(@"Trash")) [loc->children addObject: Item(@"Trash", @"trash", [home stringByAppendingPathComponent: @".Trash"])];
	if (loc->children.count) [roots addObject: loc];
	if (FCSidebarShows(@"RecentTags")) {
		FCSidebarNode *tags = Group(@"Tags");
		for (NSArray *t in @[ @[ @"Red", [NSColor systemRedColor] ], @[ @"Orange", [NSColor systemOrangeColor] ], @[ @"Yellow", [NSColor systemYellowColor] ], @[ @"Green", [NSColor systemGreenColor] ], @[ @"Blue", [NSColor systemBlueColor] ],
			@[ @"Purple", [NSColor systemPurpleColor] ], @[ @"Gray", [NSColor systemGrayColor] ] ]) { if (!FCSidebarShowsTag(t[0])) continue; FCSidebarNode *n = Item(t[0], @"circle.fill", FCTagPath(t[0])); n->tint = t[1]; [tags->children addObject: n]; }
		[roots addObject: tags];
	}
}

- (void)loadView
{
	[self buildModel];
	scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 192, 436)]; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	outline = [[NSOutlineView alloc] initWithFrame: scroll.bounds]; outline.headerView = nil; outline.style = NSTableViewStyleSourceList; outline.rowSizeStyle = NSTableViewRowSizeStyleCustom; outline.rowHeight = 32;       /* the real window has 32 pt rows; Large (3) left the whole window unpainted on pearOS (2026-12-02), Default gives 28 pt */ outline.floatsGroupRows = NO; outline.backgroundColor = NSColor.clearColor;
	outline.selectionHighlightStyle = NSTableViewSelectionHighlightStyleSourceList; outline.allowsEmptySelection = YES;
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"sidebar"]; col.width = 180; [outline addTableColumn: col]; outline.outlineTableColumn = col;
	outline.dataSource = self; outline.delegate = self; outline.accessibilityLabel = @"sidebar"; scroll.documentView = outline; self.view = scroll;
	for (FCSidebarNode *n in roots) if (n->group) [outline expandItem: n];
	[[NSNotificationCenter defaultCenter] addObserver: self selector: @selector(settingsChanged:) name: FCSidebarChanged object: nil];
}
- (void)settingsChanged:(NSNotification *)n { [self reloadItems]; }
- (void)reloadItems { if (!outline) return; [self buildModel]; syncing = YES; [outline reloadData]; for (FCSidebarNode *n in roots) if (n->group) [outline expandItem: n]; syncing = NO; [self setCurrent: current]; }
- (void)setCurrent:(NSString *)path
{
	current = [path copy]; if (!outline) return; NSInteger best = -1; NSUInteger bestLen = 0;
	for (NSInteger r = 0; r < outline.numberOfRows; r++) {
		FCSidebarNode *n = [outline itemAtRow: r]; if (n->group || !n->path.length || ![current hasPrefix: n->path]) continue; if (![current isEqualToString: n->path]) continue;
		if (n->path.length >= bestLen) { best = r; bestLen = n->path.length; }
	}
	syncing = YES; if (best >= 0) [outline selectRowIndexes: [NSIndexSet indexSetWithIndex: (NSUInteger)best] byExtendingSelection: NO]; else [outline deselectAll: nil]; syncing = NO;
}

/* ---- data source and delegate ---- */
- (NSInteger)outlineView:(NSOutlineView *)o numberOfChildrenOfItem:(id)item { return item ? (NSInteger)((FCSidebarNode *)item)->children.count : (NSInteger)roots.count; }
- (id)outlineView:(NSOutlineView *)o child:(NSInteger)i ofItem:(id)item { return item ? ((FCSidebarNode *)item)->children[i] : roots[i]; }
- (BOOL)outlineView:(NSOutlineView *)o isItemExpandable:(id)item { return ((FCSidebarNode *)item)->group; }
- (BOOL)outlineView:(NSOutlineView *)o isGroupItem:(id)item { return ((FCSidebarNode *)item)->group; }
- (id)outlineView:(NSOutlineView *)o rowViewForItem:(id)item { return ((FCSidebarNode *)item)->group ? nil : [FCSidebarRow new]; }
- (BOOL)outlineView:(NSOutlineView *)o shouldSelectItem:(id)item { FCSidebarNode *n = item; return !n->group && n->path.length; }
- (BOOL)outlineView:(NSOutlineView *)o shouldShowOutlineCellForItem:(id)item { return NO; }
- (NSView *)outlineView:(NSOutlineView *)o viewForTableColumn:(NSTableColumn *)c item:(id)item
{
	FCSidebarNode *n = item; BOOL g = n->group; NSString *ident = g ? @"group" : @"item"; FCSidebarCell *cv = [o makeViewWithIdentifier: ident owner: self];
	if (!cv) {
		cv = [[FCSidebarCell alloc] initWithFrame: NSMakeRect(0, 0, 180, 32)]; cv.identifier = ident; NSTextField *tf = [[NSTextField alloc] initWithFrame: NSZeroRect]; tf.bordered = NO; tf.drawsBackground = NO; tf.editable = NO; tf.lineBreakMode = NSLineBreakByTruncatingMiddle;
		[cv addSubview: tf]; cv.textField = tf;
		if (!g) { NSImageView *iv = [[NSImageView alloc] initWithFrame: NSZeroRect]; iv.contentTintColor = NSColor.labelColor; [cv addSubview: iv]; cv.iconView = iv; }
	}
	if (g) { cv.textField.stringValue = n->title; cv.textField.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; cv.textField.textColor = NSColor.secondaryLabelColor; }
	else {
		cv.textField.stringValue = n->title; cv.textField.font = [NSFont systemFontOfSize: 13]; cv.textField.textColor = NSColor.labelColor;
		NSImage *im = FCSymbol(n->symbol, 16, 0); if (!im) { NSString *alt = [n->symbol isEqualToString: @"appstore"] ? @"square.grid.2x2" : [n->symbol isEqualToString: @"airdrop"] ? @"dot.radiowaves.left.and.right" : nil; if (alt) im = FCSymbol(alt, 16, 0); }       /* the private glyphs (CoreGlyphsPrivate) are missing on some systems */
		if (n->tint) {      /* a tag: a filled dot of the tag's colour, drawn here (the tint of a template image is not applied on pearOS) */
			NSImage *dot = [[NSImage alloc] initWithSize: NSMakeSize(16, 16)]; [dot lockFocus]; [n->tint setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(3, 3, 10, 10)] fill]; [dot unlockFocus]; im = dot;
		} else FCMarkTemplate(im);
		cv.iconView.image = im; cv.iconView.contentTintColor = n->tint ? nil : NSColor.labelColor;
	}
	return cv;
}
- (void)outlineViewSelectionDidChange:(NSNotification *)n
{
	if (syncing) return; NSInteger r = outline.selectedRow; if (r < 0) return; FCSidebarNode *node = [outline itemAtRow: r]; if (node->path.length) [owner navigateTo: node->path history: YES];
}
@end
