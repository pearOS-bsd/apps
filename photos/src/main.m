/* Photos (com.apple.Photos): library window with a source list, a grid of pictures grouped by day, the single-picture viewer, albums, favourites, Recently Deleted and import.  The library is a
 * package ~/Pictures/Photos Library.photoslibrary (override with PHOTOS_LIBRARY) with originals/<0-F>/<UUID>.<ext>, resources/derivatives/<0-F>/<UUID>_1_105_c.jpeg and database/Photos.sqlite, whose
 * tables use Apple's names (ZASSET, ZGENERICALBUM, Z_28ASSETS ...) for the columns we fill; Apple's other tables are not created.  No iCloud, no faces, places or memories.  docs/development/apps/photos.md. */
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <sqlite3.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

#define APPLE_EPOCH 978307200.0                                  /* Core Data stores seconds since 2001-01-01 */

@interface Asset : NSObject
@property (assign) sqlite3_int64 pk; @property (copy) NSString *uuid, *filename, *dir; @property (strong) NSDate *date; @property (assign) BOOL fav, trashed, video; @property (assign) int w, h;
@end
@implementation Asset @end

@interface Album : NSObject @property (assign) sqlite3_int64 pk; @property (copy) NSString *title; @end
@implementation Album @end

/* ---- the library ---- */
@interface Library : NSObject
@property (strong) NSURL *url; @property (assign) sqlite3 *db; @property (strong) NSMutableArray<Asset *> *assets; @property (strong) NSMutableArray<Album *> *albums; @property (strong) NSCache *thumbs;
- (void)reload; - (BOOL)importURL: (NSURL *)u; - (NSURL *)originalOf: (Asset *)a; - (NSImage *)thumbOf: (Asset *)a size: (int)px;
- (void)set: (NSString *)col to: (int)v for: (Asset *)a; - (Album *)newAlbum: (NSString *)t; - (void)add: (NSArray<Asset *> *)as to: (Album *)al; - (NSArray<Asset *> *)assetsIn: (Album *)al; - (void)eraseTrashed;
@end
@implementation Library
- (instancetype)init {
	if ((self = [super init])) {
		const char *e = getenv("PHOTOS_LIBRARY"); self.url = e ? [NSURL fileURLWithPath: @(e)] : [[NSURL fileURLWithPath: NSHomeDirectory()] URLByAppendingPathComponent: @"Pictures/Photos Library.photoslibrary" isDirectory: YES];
		NSFileManager *fm = NSFileManager.defaultManager; for (NSString *d in @[@"database", @"originals", @"resources/derivatives", @"private", @"scopes"]) [fm createDirectoryAtURL: [self.url URLByAppendingPathComponent: d] withIntermediateDirectories: YES attributes: nil error: nil];
		sqlite3_open([self.url URLByAppendingPathComponent: @"database/Photos.sqlite"].fileSystemRepresentation, &_db);
		[self exec: @"CREATE TABLE IF NOT EXISTS ZASSET (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZKIND INTEGER, ZTRASHEDSTATE INTEGER, ZFAVORITE INTEGER, ZHIDDEN INTEGER, ZWIDTH INTEGER, ZHEIGHT INTEGER, ZORIGINALFILESIZE INTEGER, ZDATECREATED TIMESTAMP, ZADDEDDATE TIMESTAMP, ZTRASHEDDATE TIMESTAMP, ZDIRECTORY VARCHAR, ZFILENAME VARCHAR, ZORIGINALFILENAME VARCHAR, ZUNIFORMTYPEIDENTIFIER VARCHAR, ZUUID VARCHAR)"];
		[self exec: @"CREATE TABLE IF NOT EXISTS ZGENERICALBUM (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, Z_OPT INTEGER, ZKIND INTEGER, ZTRASHEDSTATE INTEGER, ZCACHEDCOUNT INTEGER, ZTITLE VARCHAR, ZUUID VARCHAR)"];
		[self exec: @"CREATE TABLE IF NOT EXISTS Z_28ASSETS (Z_28ALBUMS INTEGER, Z_3ASSETS INTEGER, PRIMARY KEY (Z_28ALBUMS, Z_3ASSETS))"];
		self.thumbs = [NSCache new]; self.thumbs.countLimit = 2000; [self reload];
	}
	return self;
}
- (BOOL)exec: (NSString *)sql { char *err = NULL; int r = sqlite3_exec(self.db, sql.UTF8String, NULL, NULL, &err); if (err) { NSLog(@"sqlite: %s in %@", err, sql); sqlite3_free(err); } return r == SQLITE_OK; }
- (void)reload {
	self.assets = [NSMutableArray array]; self.albums = [NSMutableArray array]; sqlite3_stmt *s;
	sqlite3_prepare_v2(self.db, "SELECT Z_PK, ZUUID, ZFILENAME, ZDIRECTORY, ZDATECREATED, ZFAVORITE, ZTRASHEDSTATE, ZKIND, ZWIDTH, ZHEIGHT FROM ZASSET ORDER BY ZDATECREATED ASC, Z_PK ASC", -1, &s, NULL);
	while (sqlite3_step(s) == SQLITE_ROW) { Asset *a = [Asset new]; a.pk = sqlite3_column_int64(s, 0); a.uuid = @((const char *)sqlite3_column_text(s, 1) ?: ""); a.filename = @((const char *)sqlite3_column_text(s, 2) ?: ""); a.dir = @((const char *)sqlite3_column_text(s, 3) ?: "0");
		a.date = [NSDate dateWithTimeIntervalSince1970: sqlite3_column_double(s, 4) + APPLE_EPOCH]; a.fav = sqlite3_column_int(s, 5); a.trashed = sqlite3_column_int(s, 6); a.video = sqlite3_column_int(s, 7) == 1; a.w = sqlite3_column_int(s, 8); a.h = sqlite3_column_int(s, 9); [self.assets addObject: a]; }
	sqlite3_finalize(s);
	sqlite3_prepare_v2(self.db, "SELECT Z_PK, ZTITLE FROM ZGENERICALBUM WHERE ZKIND = 2 AND ZTRASHEDSTATE = 0 ORDER BY ZTITLE", -1, &s, NULL);
	while (sqlite3_step(s) == SQLITE_ROW) { Album *al = [Album new]; al.pk = sqlite3_column_int64(s, 0); al.title = @((const char *)sqlite3_column_text(s, 1) ?: ""); [self.albums addObject: al]; }
	sqlite3_finalize(s);
}
- (NSURL *)originalOf: (Asset *)a { return [[[self.url URLByAppendingPathComponent: @"originals"] URLByAppendingPathComponent: a.dir] URLByAppendingPathComponent: a.filename]; }
- (BOOL)importURL: (NSURL *)u {
	CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)u, NULL); if (!src) return NO; NSDictionary *p = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL)); CFRelease(src); if (!p) return NO;
	NSDate *d = nil; NSString *ds = p[(id)kCGImagePropertyExifDictionary][(id)kCGImagePropertyExifDateTimeOriginal]; if (ds) { NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"yyyy:MM:dd HH:mm:ss"; f.locale = [NSLocale localeWithLocaleIdentifier: @"en_US_POSIX"]; d = [f dateFromString: ds]; }
	if (!d) [u getResourceValue: &d forKey: NSURLCreationDateKey error: nil]; if (!d) d = NSDate.date;
	NSString *uuid = NSUUID.UUID.UUIDString, *dir = [uuid substringToIndex: 1], *ext = u.pathExtension.lowercaseString, *fn = [NSString stringWithFormat: @"%@.%@", uuid, ext];
	NSURL *dd = [[self.url URLByAppendingPathComponent: @"originals"] URLByAppendingPathComponent: dir]; [NSFileManager.defaultManager createDirectoryAtURL: dd withIntermediateDirectories: YES attributes: nil error: nil];
	if (![NSFileManager.defaultManager copyItemAtURL: u toURL: [dd URLByAppendingPathComponent: fn] error: nil]) return NO;
	NSNumber *sz; [u getResourceValue: &sz forKey: NSURLFileSizeKey error: nil]; UTType *t = [UTType typeWithFilenameExtension: ext];
	sqlite3_stmt *s; sqlite3_prepare_v2(self.db, "INSERT INTO ZASSET (Z_ENT, Z_OPT, ZKIND, ZTRASHEDSTATE, ZFAVORITE, ZHIDDEN, ZWIDTH, ZHEIGHT, ZORIGINALFILESIZE, ZDATECREATED, ZADDEDDATE, ZDIRECTORY, ZFILENAME, ZORIGINALFILENAME, ZUNIFORMTYPEIDENTIFIER, ZUUID) VALUES (3,1,0,0,0,0,?,?,?,?,?,?,?,?,?,?)", -1, &s, NULL);
	sqlite3_bind_int(s, 1, [p[(id)kCGImagePropertyPixelWidth] intValue]); sqlite3_bind_int(s, 2, [p[(id)kCGImagePropertyPixelHeight] intValue]); sqlite3_bind_int64(s, 3, sz.longLongValue); sqlite3_bind_double(s, 4, d.timeIntervalSince1970 - APPLE_EPOCH); sqlite3_bind_double(s, 5, NSDate.date.timeIntervalSince1970 - APPLE_EPOCH);
	sqlite3_bind_text(s, 6, dir.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 7, fn.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 8, u.lastPathComponent.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 9, t.identifier.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 10, uuid.UTF8String, -1, SQLITE_TRANSIENT);
	int r = sqlite3_step(s); sqlite3_finalize(s); return r == SQLITE_DONE;
}
- (NSImage *)thumbOf: (Asset *)a size: (int)px {
	NSString *key = [NSString stringWithFormat: @"%@/%d", a.uuid, px]; NSImage *c = [self.thumbs objectForKey: key]; if (c) return c;
	NSURL *der = [[[self.url URLByAppendingPathComponent: @"resources/derivatives"] URLByAppendingPathComponent: a.dir] URLByAppendingPathComponent: [NSString stringWithFormat: @"%@_1_105_c.jpeg", a.uuid]];
	CGImageSourceRef src = CGImageSourceCreateWithURL((__bridge CFURLRef)([NSFileManager.defaultManager fileExistsAtPath: der.path] && px <= 256 ? der : [self originalOf: a]), NULL); if (!src) return nil;
	CGImageRef cg = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)@{ (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (id)kCGImageSourceThumbnailMaxPixelSize: @(px), (id)kCGImageSourceCreateThumbnailWithTransform: @YES }); CFRelease(src); if (!cg) return nil;
	if (px <= 512) { size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg), m = MIN(w, h); CGImageRef sq = CGImageCreateWithImageInRect(cg, CGRectMake((w - m) / 2, (h - m) / 2, m, m)); if (sq) { CGImageRelease(cg); cg = sq; } }      /* square, cropped from the middle, as the grid of the original */
	NSImage *im = [[NSImage alloc] initWithCGImage: cg size: NSZeroSize];
	if (px <= 256 && ![NSFileManager.defaultManager fileExistsAtPath: der.path]) { [NSFileManager.defaultManager createDirectoryAtURL: der.URLByDeletingLastPathComponent withIntermediateDirectories: YES attributes: nil error: nil]; CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)der, (__bridge CFStringRef)@"public.jpeg", 1, NULL); if (d) { CGImageDestinationAddImage(d, cg, NULL); CGImageDestinationFinalize(d); CFRelease(d); } }
	CGImageRelease(cg); [self.thumbs setObject: im forKey: key]; return im;
}
- (void)set: (NSString *)col to: (int)v for: (Asset *)a { [self exec: [NSString stringWithFormat: @"UPDATE ZASSET SET %@ = %d%@ WHERE Z_PK = %lld", col, v, [col isEqualToString: @"ZTRASHEDSTATE"] ? [NSString stringWithFormat: @", ZTRASHEDDATE = %f", NSDate.date.timeIntervalSince1970 - APPLE_EPOCH] : @"", a.pk]]; }
- (Album *)newAlbum: (NSString *)t { sqlite3_stmt *s; sqlite3_prepare_v2(self.db, "INSERT INTO ZGENERICALBUM (Z_ENT, Z_OPT, ZKIND, ZTRASHEDSTATE, ZCACHEDCOUNT, ZTITLE, ZUUID) VALUES (28,1,2,0,0,?,?)", -1, &s, NULL); sqlite3_bind_text(s, 1, t.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 2, NSUUID.UUID.UUIDString.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(s); sqlite3_finalize(s); [self reload]; for (Album *a in self.albums) if ([a.title isEqualToString: t]) return a; return nil; }
- (void)add: (NSArray<Asset *> *)as to: (Album *)al { for (Asset *a in as) [self exec: [NSString stringWithFormat: @"INSERT OR IGNORE INTO Z_28ASSETS (Z_28ALBUMS, Z_3ASSETS) VALUES (%lld, %lld)", al.pk, a.pk]]; }
- (NSArray<Asset *> *)assetsIn: (Album *)al { NSMutableSet *pks = [NSMutableSet set]; sqlite3_stmt *s; sqlite3_prepare_v2(self.db, [NSString stringWithFormat: @"SELECT Z_3ASSETS FROM Z_28ASSETS WHERE Z_28ALBUMS = %lld", al.pk].UTF8String, -1, &s, NULL); while (sqlite3_step(s) == SQLITE_ROW) [pks addObject: @(sqlite3_column_int64(s, 0))]; sqlite3_finalize(s);
	NSMutableArray *r = [NSMutableArray array]; for (Asset *a in self.assets) if ([pks containsObject: @(a.pk)] && !a.trashed) [r addObject: a]; return r; }
- (void)eraseTrashed { for (Asset *a in [self.assets copy]) if (a.trashed) { [NSFileManager.defaultManager removeItemAtURL: [self originalOf: a] error: nil]; [self exec: [NSString stringWithFormat: @"DELETE FROM ZASSET WHERE Z_PK = %lld", a.pk]]; [self exec: [NSString stringWithFormat: @"DELETE FROM Z_28ASSETS WHERE Z_3ASSETS = %lld", a.pk]]; } [self reload]; }
@end

/* ---- grid ---- */
@interface Cell : NSCollectionViewItem @end
@implementation Cell
- (void)loadView { NSImageView *v = [NSImageView new]; v.imageScaling = NSImageScaleProportionallyUpOrDown; v.wantsLayer = YES; v.layer.backgroundColor = [NSColor colorWithWhite: .5 alpha: .12].CGColor; v.layer.masksToBounds = YES; self.view = v; self.imageView = v; }
- (void)setSelected: (BOOL)s { [super setSelected: s]; self.view.layer.borderWidth = s ? 3 : 0; self.view.layer.borderColor = NSColor.controlAccentColor.CGColor; }
@end
@interface Header : NSView <NSCollectionViewElement> @property (strong) NSTextField *label; @end
@implementation Header
- (instancetype)initWithFrame: (NSRect)f { if ((self = [super initWithFrame: f])) { self.label = [NSTextField labelWithString: @""]; self.label.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; self.label.frame = NSMakeRect(8, 6, 600, 20); [self addSubview: self.label]; } return self; }
@end

@interface GridView : NSCollectionView @property (copy) void (^onOpen)(NSInteger sec, NSInteger idx); @end
@implementation GridView
- (void)mouseDown: (NSEvent *)e { [super mouseDown: e]; if (e.clickCount == 2) { NSIndexPath *p = self.selectionIndexPaths.anyObject; if (p && self.onOpen) self.onOpen(p.section, p.item); } }
- (void)keyDown: (NSEvent *)e { if (e.keyCode == 36) { NSIndexPath *p = self.selectionIndexPaths.anyObject; if (p && self.onOpen) { self.onOpen(p.section, p.item); return; } } [super keyDown: e]; }
@end

/* the selected row of the original's sidebar is a light grey pill with the accent colour on its icon and text, not the strong accent fill */
@interface PhRow : NSTableRowView @end
@implementation PhRow
- (BOOL)isEmphasized { return NO; }
@end

@interface SideItem : NSObject @property (copy) NSString *title, *symbol; @property (assign) int kind; @property (strong) Album *album; @property (strong) NSArray<SideItem *> *kids; @property (assign) BOOL header; @end   /* kind: 0 library 1 favourites 2 recents 3 videos 4 deleted 5 album 6 empty-state */
@implementation SideItem @end

@interface PApp : NSObject <NSApplicationDelegate, NSWindowDelegate, NSToolbarDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout, NSSplitViewDelegate, NSMenuItemValidation>
@property (strong) Library *lib; @property (strong) NSWindow *win; @property (strong) NSSplitViewController *splitVC; @property (strong) NSOutlineView *side; @property (strong) NSArray<SideItem *> *roots; @property (strong) GridView *grid; @property (strong) NSScrollView *gridScroll; @property (strong) NSView *content;
@property (strong) NSArray<NSArray<Asset *> *> *sections; @property (strong) NSArray *sectionDays; @property (strong) SideItem *cur; @property (assign) int mode; @property (assign) CGFloat cell; @property (copy) NSString *query;
@property (strong) NSView *viewer; @property (strong) NSImageView *big; @property (strong) NSArray<Asset *> *flat; @property (assign) NSInteger viewIdx; @property (strong) NSView *welcome; @property (strong) NSTextField *empty; @property (strong) NSSegmentedControl *seg;
@end
@implementation PApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	self.lib = [Library new]; self.cell = 150; self.mode = 3; [self buildMenus];
	SideItem *(^mk)(NSString *, NSString *, int) = ^SideItem *(NSString *t, NSString *s, int k) { SideItem *i = [SideItem new]; i.title = t; i.symbol = s; i.kind = k; return i; };
	self.roots = [NSArray array]; [self rebuildSide];
	NSRect f = NSMakeRect(0, 0, 1200, 699);      /* the original's window on the Mac VM: 1200 x 699 at 40,30 */ self.win = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Photos"; self.win.delegate = self; self.win.restorable = NO; self.win.releasedWhenClosed = NO; self.win.minSize = NSMakeSize(640, 400); [self.win setFrameAutosaveName: @"PhotosMain"];
	NSScrollView *ss = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 220, f.size.height)]; self.side = [[NSOutlineView alloc] initWithFrame: ss.bounds]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"c"]; [self.side addTableColumn: col]; self.side.outlineTableColumn = col; col.resizingMask = NSTableColumnAutoresizingMask; col.minWidth = 180; col.width = 205; self.side.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle; self.side.headerView = nil; self.side.style = NSTableViewStyleSourceList; self.side.dataSource = self; self.side.delegate = self; ss.documentView = self.side; ss.hasVerticalScroller = YES; ss.drawsBackground = NO;
	ss.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.content = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width - 221, f.size.height)]; self.content.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSCollectionViewFlowLayout *lay = [NSCollectionViewFlowLayout new]; lay.minimumInteritemSpacing = 2; lay.minimumLineSpacing = 2; lay.headerReferenceSize = NSMakeSize(0, 32); lay.sectionInset = NSEdgeInsetsMake(0, 6, 10, 6);
	self.grid = [[GridView alloc] initWithFrame: self.content.bounds]; self.grid.collectionViewLayout = lay; self.grid.dataSource = self; self.grid.delegate = self; self.grid.selectable = YES; self.grid.allowsMultipleSelection = YES; [self.grid registerClass: Cell.class forItemWithIdentifier: @"cell"]; [self.grid registerClass: Header.class forSupplementaryViewOfKind: NSCollectionElementKindSectionHeader withIdentifier: @"head"];
	__weak PApp *w = self; self.grid.onOpen = ^(NSInteger s, NSInteger i) { [w openViewerAt: s item: i]; };
	self.gridScroll = [[NSScrollView alloc] initWithFrame: self.content.bounds]; self.gridScroll.documentView = self.grid; self.gridScroll.hasVerticalScroller = YES; self.gridScroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [self.content addSubview: self.gridScroll];
	self.empty = [NSTextField labelWithString: @""]; self.empty.font = [NSFont systemFontOfSize: 22 weight: NSFontWeightSemibold]; self.empty.textColor = NSColor.secondaryLabelColor; self.empty.alignment = NSTextAlignmentCenter; self.empty.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin | NSViewMaxYMargin; self.empty.frame = NSMakeRect(0, f.size.height / 2 - 20, self.content.bounds.size.width, 60); self.empty.maximumNumberOfLines = 3; [self.content addSubview: self.empty];
	/* the standard AppKit sidebar: the source list is the sidebar item's view; AppKit draws the floating glass panel */
	NSViewController *sideVC = [NSViewController new]; sideVC.view = ss; NSViewController *mainVC = [NSViewController new]; mainVC.view = self.content;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 160; si.maximumThickness = 320; si.preferredThicknessFraction = 208.0 / 1200.0; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	self.splitVC = svc; NSRect keep = self.win.frame; self.win.contentViewController = svc; [self.win setFrame: keep display: NO]; (void)mk;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PhotosToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; self.win.toolbar = tb; self.win.toolbarStyle = NSWindowToolbarStyleUnified;
	[self.win registerForDraggedTypes: @[NSPasteboardTypeFileURL]];
	self.cur = self.roots.firstObject; [self.side expandItem: nil expandChildren: YES]; [self.side selectRowIndexes: [NSIndexSet indexSetWithIndex: 0] byExtendingSelection: NO];
	[self.win setFrameOrigin: NSMakePoint(40, NSScreen.screens.firstObject.frame.size.height - 30 - 699)]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; [self refresh];
	const char *to = getenv("PHOTOS_TEST_OPEN"); if (to && self.flat.count) { self.viewIdx = MIN((NSInteger)atoi(to), (NSInteger)self.flat.count - 1); [self showViewer]; }
	const char *imp = getenv("PHOTOS_IMPORT"); if (imp) { for (NSString *p in [@(imp) componentsSeparatedByString: @":"]) [self importPath: p]; [self.lib reload]; [self refresh]; }
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self importPath: f]; [self.lib reload]; [self refresh]; return YES; }
- (void)rebuildSide {
	SideItem *(^mk)(NSString *, NSString *, int) = ^SideItem *(NSString *t, NSString *s, int k) { SideItem *i = [SideItem new]; i.title = t; i.symbol = s; i.kind = k; return i; };
	/* the rows of the original's sidebar (accessibility tree read on the Mac VM, 2026-12-17): Library, Collections, the Pinned section, then the headers Albums, Utilities, Projects */
	SideItem *lib = mk(@"Library", @"photo.on.rectangle", 0), *col = mk(@"Collections", @"rectangle.stack", 6);
	SideItem *pin = mk(@"Pinned", nil, -1); pin.header = YES; pin.kids = @[mk(@"Favorites", @"heart", 1), mk(@"Recently Saved", @"square.and.arrow.down", 2), mk(@"Map", @"map", 6), mk(@"Videos", @"video", 3), mk(@"Screenshots", @"camera.viewfinder", 6), mk(@"People & Pets", @"person.crop.circle", 6), mk(@"Recently Deleted", @"trash", 4)];
	SideItem *alb = mk(@"Albums", nil, -1); alb.header = YES; NSMutableArray *k = [NSMutableArray array]; for (Album *a in self.lib.albums) { SideItem *i = mk(a.title, @"rectangle.stack", 5); i.album = a; [k addObject: i]; } alb.kids = k;
	SideItem *uti = mk(@"Utilities", nil, -1); uti.header = YES; SideItem *prj = mk(@"Projects", nil, -1); prj.header = YES;
	self.roots = @[lib, col, pin, alb, uti, prj]; [self.side reloadData]; [self.side expandItem: nil expandChildren: YES];
}
- (NSInteger)outlineView: (NSOutlineView *)o numberOfChildrenOfItem: (SideItem *)i { return i ? i.kids.count : self.roots.count; }
- (id)outlineView: (NSOutlineView *)o child: (NSInteger)n ofItem: (SideItem *)i { return i ? i.kids[n] : self.roots[n]; }
- (BOOL)outlineView: (NSOutlineView *)o isItemExpandable: (SideItem *)i { return i.kids.count > 0; }
- (BOOL)outlineView: (NSOutlineView *)o isGroupItem: (SideItem *)i { return i.header; }
- (BOOL)outlineView: (NSOutlineView *)o shouldSelectItem: (SideItem *)i { return !i.header; }
- (CGFloat)outlineView: (NSOutlineView *)o heightOfRowByItem: (SideItem *)i { return i.header ? 19 : 32; }          /* rows of 32 points and section headers of 19, as the original's source list */
- (NSTableRowView *)outlineView: (NSOutlineView *)o rowViewForItem: (SideItem *)i { return i.header ? nil : [PhRow new]; }
- (NSView *)outlineView: (NSOutlineView *)o viewForTableColumn: (NSTableColumn *)c item: (SideItem *)i {
	NSTableCellView *v = [o makeViewWithIdentifier: i.header ? @"h" : @"i" owner: self];
	if (!v) { v = [NSTableCellView new]; v.identifier = i.header ? @"h" : @"i"; NSTextField *t = [NSTextField labelWithString: @""]; t.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: t]; v.textField = t;
		if (!i.header) { NSImageView *im = [NSImageView new]; im.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: im]; v.imageView = im; [NSLayoutConstraint activateConstraints: @[[im.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2], [im.centerYAnchor constraintEqualToAnchor: v.centerYAnchor], [im.widthAnchor constraintEqualToConstant: 18], [t.leadingAnchor constraintEqualToAnchor: im.trailingAnchor constant: 6]]]; }
		else [t.leadingAnchor constraintEqualToAnchor: v.leadingAnchor constant: 2].active = YES; [t.centerYAnchor constraintEqualToAnchor: v.centerYAnchor].active = YES; [t.trailingAnchor constraintLessThanOrEqualToAnchor: v.trailingAnchor].active = YES; }
	v.textField.stringValue = i.title; if (i.header) v.textField.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold], v.textField.textColor = NSColor.secondaryLabelColor; else { v.imageView.image = [NSImage imageWithSystemSymbolName: i.symbol accessibilityDescription: i.title]; v.imageView.contentTintColor = i == self.cur ? NSColor.controlAccentColor : NSColor.labelColor; }
	return v;
}
- (void)outlineViewSelectionDidChange: (NSNotification *)n { SideItem *i = [self.side itemAtRow: self.side.selectedRow]; if (i && !i.header) { self.cur = i; [self.side reloadDataForRowIndexes: [NSIndexSet indexSetWithIndexesInRange: NSMakeRange(0, self.side.numberOfRows)] columnIndexes: [NSIndexSet indexSetWithIndex: 0]]; [self closeViewer]; [self refresh]; } }
- (NSArray<Asset *> *)visible {
	NSMutableArray *r = [NSMutableArray array]; NSArray *src = self.lib.assets;
	if (self.cur.kind == 5) src = [self.lib assetsIn: self.cur.album];
	for (Asset *a in src) { BOOL del = self.cur.kind == 4; if (a.trashed != del) continue; if (self.cur.kind == 1 && !a.fav) continue; if (self.cur.kind == 3 && !a.video) continue; if (self.cur.kind == 6) continue; if (self.query.length && [a.filename rangeOfString: self.query options: NSCaseInsensitiveSearch].location == NSNotFound) continue; [r addObject: a]; }
	if (self.cur.kind == 2) { NSDate *since = [NSDate dateWithTimeIntervalSinceNow: -30 * 86400]; NSMutableArray *x = [NSMutableArray array]; for (Asset *a in r) if ([a.date compare: since] == NSOrderedDescending) [x addObject: a]; r = x; }
	return r;
}
- (void)refresh {
	NSArray *v = [self visible]; NSCalendar *cal = NSCalendar.currentCalendar; NSMutableArray *secs = [NSMutableArray array], *days = [NSMutableArray array]; NSDate *lastKey = nil;
	if (self.mode == 3) { [secs addObject: v]; [days addObject: NSNull.null]; }
	else for (Asset *a in v) { NSDateComponents *c = [cal components: self.mode == 0 ? NSCalendarUnitYear : self.mode == 1 ? (NSCalendarUnitYear | NSCalendarUnitMonth) : (NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay) fromDate: a.date]; NSDate *k = [cal dateFromComponents: c];
		if (!lastKey || ![k isEqualToDate: lastKey]) { [secs addObject: [NSMutableArray array]]; [days addObject: k]; lastKey = k; } [secs.lastObject addObject: a]; }
	self.sections = secs; self.sectionDays = days; self.flat = v; [self.grid reloadData];
	NSString *msg = self.cur.kind == 6 ? [NSString stringWithFormat: @"%@ need the photo analysis services,\nwhich pearOS does not have yet.", self.cur.title] : v.count ? @"" : self.cur.kind == 4 ? @"No Deleted Photos or Videos" : self.cur.kind == 1 ? @"No Favorites" : @"Drag photos here, or choose File > Import";
	BOOL fresh = !v.count && self.cur.kind == 0 && !self.query.length;      /* an empty library shows the original's "Welcome to Photos" page */
	if (fresh && !self.welcome) [self buildWelcome]; self.welcome.hidden = !fresh; if (fresh) msg = @"";
	self.empty.stringValue = msg; self.empty.hidden = msg.length == 0; self.gridScroll.hidden = self.cur.kind == 6 || fresh;
	NSString *t = self.cur.kind == 0 ? @"Photos" : self.cur.title; self.win.title = t; self.win.subtitle = v.count ? [NSString stringWithFormat: @"%lu Photos", (unsigned long)v.count] : @"";
	[self.win.toolbar validateVisibleItems];
}
/* "Welcome to Photos" as the original lays it out (positions read on the Mac VM: heading 328 x 45, one line of 409 x 23, hints 142 x 32 under 60 point icons); of its four hints only the two this program does are shown */
- (void)buildWelcome {
	CGFloat W = NSWidth(self.content.bounds), H = NSHeight(self.content.bounds); NSView *w = [[NSView alloc] initWithFrame: self.content.bounds]; w.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTextField *(^lab)(NSString *, NSFont *, NSColor *, NSRect) = ^NSTextField *(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.alignment = NSTextAlignmentCenter; x.frame = r; x.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; return x; };
	[w addSubview: lab(@"Welcome to Photos", [NSFont systemFontOfSize: 34 weight: NSFontWeightSemibold], NSColor.labelColor, NSMakeRect(W / 2 - 200, H - 280 - 45, 400, 45))];
	[w addSubview: lab(@"To get started with Photos, do any of the following:", [NSFont systemFontOfSize: 17], NSColor.labelColor, NSMakeRect(W / 2 - 230, H - 333 - 23, 460, 23))];
	NSArray *hints = @[ @[@"photo.on.rectangle", @"Drag pictures directly into Photos."], @[@"square.and.arrow.down", @"Choose Import from the File menu."] ];
	for (NSUInteger i = 0; i < hints.count; i++) { CGFloat cx = W / 2 + (i ? 82.5 : -82.5);
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: hints[i][0] ?: @"photo" accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 40 weight: NSFontWeightLight]; iv.contentTintColor = NSColor.tertiaryLabelColor; iv.frame = NSMakeRect(cx - 30, H - 415 - 50, 60, 50); iv.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [w addSubview: iv];
		[w addSubview: lab(hints[i][1], [NSFont systemFontOfSize: 12], NSColor.secondaryLabelColor, NSMakeRect(cx - 71, H - 459 - 32, 142, 32))]; }
	self.welcome = w; [self.content addSubview: w positioned: NSWindowAbove relativeTo: self.gridScroll];
}
- (NSInteger)numberOfSectionsInCollectionView: (NSCollectionView *)c { return self.sections.count; }
- (NSInteger)collectionView: (NSCollectionView *)c numberOfItemsInSection: (NSInteger)s { return self.sections[s].count; }
- (NSCollectionViewItem *)collectionView: (NSCollectionView *)c itemForRepresentedObjectAtIndexPath: (NSIndexPath *)p {
	Cell *i = [c makeItemWithIdentifier: @"cell" forIndexPath: p]; Asset *a = self.sections[p.section][p.item]; i.imageView.image = nil; int px = self.cell > 128 ? 512 : 256;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ NSImage *im = [self.lib thumbOf: a size: px]; dispatch_async(dispatch_get_main_queue(), ^{ NSIndexPath *q = [c indexPathForItem: i]; if (q && [self.sections[q.section][q.item] isEqual: a]) i.imageView.image = im; }); });
	return i;
}
- (NSView *)collectionView: (NSCollectionView *)c viewForSupplementaryElementOfKind: (NSString *)k atIndexPath: (NSIndexPath *)p {
	Header *h = [c makeSupplementaryViewOfKind: k withIdentifier: @"head" forIndexPath: p]; id d = self.sectionDays[p.section]; NSDateFormatter *f = [NSDateFormatter new];
	f.dateFormat = self.mode == 0 ? @"yyyy" : self.mode == 1 ? @"MMMM yyyy" : @"EEEE d MMMM yyyy"; h.label.stringValue = d == NSNull.null ? @"" : [f stringFromDate: d]; return h;
}
- (NSSize)collectionView: (NSCollectionView *)c layout: (NSCollectionViewLayout *)l sizeForItemAtIndexPath: (NSIndexPath *)p { Asset *a = self.sections[p.section][p.item]; (void)a; return NSMakeSize(self.cell, self.cell); }
- (NSSize)collectionView: (NSCollectionView *)c layout: (NSCollectionViewLayout *)l referenceSizeForHeaderInSection: (NSInteger)s { return self.sectionDays[s] == NSNull.null ? NSZeroSize : NSMakeSize(0, 32); }
- (NSArray<Asset *> *)selected { NSMutableArray *r = [NSMutableArray array]; for (NSIndexPath *p in self.grid.selectionIndexPaths) [r addObject: self.sections[p.section][p.item]]; if (self.viewer && self.viewIdx < (NSInteger)self.flat.count) return @[self.flat[self.viewIdx]]; return r; }
/* viewer */
- (void)openViewerAt: (NSInteger)s item: (NSInteger)i { NSInteger idx = 0; for (NSInteger k = 0; k < s; k++) idx += self.sections[k].count; self.viewIdx = idx + i; [self showViewer]; }
- (void)showViewer {
	if (!self.viewer) { self.viewer = [[NSView alloc] initWithFrame: self.content.bounds]; self.viewer.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.viewer.wantsLayer = YES; self.viewer.layer.backgroundColor = NSColor.blackColor.CGColor;
		self.big = [[NSImageView alloc] initWithFrame: self.viewer.bounds]; self.big.imageScaling = NSImageScaleProportionallyUpOrDown; self.big.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [self.viewer addSubview: self.big]; [self.content addSubview: self.viewer]; }
	Asset *a = self.flat[self.viewIdx]; self.big.image = [[NSImage alloc] initWithContentsOfURL: [self.lib originalOf: a]] ?: [self.lib thumbOf: a size: 1024];
	NSDateFormatter *f = [NSDateFormatter new]; f.dateStyle = NSDateFormatterLongStyle; f.timeStyle = NSDateFormatterShortStyle; self.win.title = [f stringFromDate: a.date]; self.win.subtitle = a.filename; [self.win makeFirstResponder: self.win.contentView]; [self.win.toolbar validateVisibleItems];
}
- (void)closeViewer { if (!self.viewer) return; [self.viewer removeFromSuperview]; self.viewer = nil; self.big = nil; [self refresh]; }
- (void)keyDown: (NSEvent *)e {}
- (void)back: (id)s { [self closeViewer]; }
- (void)nextPic: (id)s { if (self.viewer && self.viewIdx + 1 < (NSInteger)self.flat.count) { self.viewIdx++; [self showViewer]; } }
- (void)prevPic: (id)s { if (self.viewer && self.viewIdx > 0) { self.viewIdx--; [self showViewer]; } }
/* actions */
- (void)importPath: (NSString *)p { BOOL d; if ([NSFileManager.defaultManager fileExistsAtPath: p isDirectory: &d] && d) { for (NSString *f in [NSFileManager.defaultManager subpathsAtPath: p]) [self importPath: [p stringByAppendingPathComponent: f]]; return; } [self.lib importURL: [NSURL fileURLWithPath: p]]; }
- (void)importFiles: (id)s { NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowsMultipleSelection = YES; o.canChooseDirectories = YES; o.allowedContentTypes = @[UTTypeImage, UTTypeFolder]; if ([o runModal] == NSModalResponseOK) { for (NSURL *u in o.URLs) [self importPath: u.path]; [self.lib reload]; [self refresh]; } }
- (NSDragOperation)draggingEntered: (id<NSDraggingInfo>)i { return NSDragOperationCopy; }
- (BOOL)performDragOperation: (id<NSDraggingInfo>)i { for (NSURL *u in [i.draggingPasteboard readObjectsForClasses: @[NSURL.class] options: @{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }]) [self importPath: u.path]; [self.lib reload]; [self refresh]; return YES; }
- (void)newAlbum: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"New Album"; NSTextField *t = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 260, 24)]; t.stringValue = @"Untitled Album"; a.accessoryView = t; [a addButtonWithTitle: @"OK"]; [a addButtonWithTitle: @"Cancel"]; a.window.initialFirstResponder = t;
	if ([a runModal] != NSAlertFirstButtonReturn || !t.stringValue.length) return; NSArray *sel = [self selected]; Album *al = [self.lib newAlbum: t.stringValue]; if (al && sel.count) [self.lib add: sel to: al]; [self rebuildSide]; }
- (void)addToAlbum: (NSMenuItem *)i { [self.lib add: [self selected] to: i.representedObject]; }
- (void)toggleFav: (id)s { NSArray<Asset *> *sel = [self selected]; BOOL on = !sel.firstObject.fav; for (Asset *a in sel) { a.fav = on; [self.lib set: @"ZFAVORITE" to: on for: a]; } [self refresh]; if (self.viewer) [self showViewer]; }
- (void)trash: (id)s { NSArray *sel = [self selected]; BOOL restore = self.cur.kind == 4; for (Asset *a in sel) [self.lib set: @"ZTRASHEDSTATE" to: !restore for: a]; [self.lib reload]; if (self.viewer) { [self closeViewer]; return; } [self refresh]; }
- (void)eraseAll: (id)s { [self.lib eraseTrashed]; [self refresh]; }
- (void)chooseMode: (NSSegmentedControl *)c { self.mode = (int[]){0, 1, 3}[c.selectedSegment]; [self refresh]; }      /* the original's segments: Years, Months, All Photos */
- (void)viewMode: (NSMenuItem *)i { self.mode = [i.title isEqual: @"Years"] ? 0 : [i.title isEqual: @"Months"] ? 1 : 3; self.seg.selectedSegment = self.mode == 3 ? 2 : self.mode; [self refresh]; }
- (void)zoom: (NSSlider *)s { self.cell = s.doubleValue; [self.grid.collectionViewLayout invalidateLayout]; }
- (void)search: (NSSearchField *)f { self.query = f.stringValue; [self refresh]; }
- (void)toggleSidebar: (id)s { [self.splitVC toggleSidebar: s]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { if (i.action == @selector(toggleFav:)) { Asset *a = [self selected].firstObject; i.title = a.fav ? @"Remove from Favorites" : @"Add to Favorites"; return a != nil; }
	if (i.action == @selector(viewMode:)) { i.state = [i.title isEqual: @"Years"] ? self.mode == 0 : [i.title isEqual: @"Months"] ? self.mode == 1 : self.mode == 3; return YES; } if (i.action == @selector(trash:)) { i.title = self.cur.kind == 4 ? @"Recover Photo" : @"Delete Photo"; return [self selected].count > 0; } if (i.action == @selector(addToAlbum:)) return [self selected].count > 0; return YES; }
- (BOOL)validateToolbarItem: (NSToolbarItem *)t { return YES; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"back", @"mode", @"zoom", @"fav", @"trash", @"search"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"mode", NSToolbarFlexibleSpaceItemIdentifier, @"search"]; }   /* the toolbar of the original with a library: sidebar button, Years / Months / All Photos, search */
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)ident willBeInsertedIntoToolbar: (BOOL)f {
	NSToolbarItem *i = [[NSToolbarItem alloc] initWithItemIdentifier: ident];
	if ([ident isEqualToString: @"mode"]) { self.seg = [NSSegmentedControl segmentedControlWithLabels: @[@"Years", @"Months", @"All Photos"] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(chooseMode:)]; self.seg.selectedSegment = self.mode == 3 ? 2 : self.mode; i.view = self.seg; i.label = @"View"; }
	else if ([ident isEqualToString: @"zoom"]) { NSSlider *s = [NSSlider sliderWithValue: self.cell minValue: 70 maxValue: 300 target: self action: @selector(zoom:)]; s.frame = NSMakeRect(0, 0, 110, 20); i.view = s; i.label = @"Zoom"; }
	else if ([ident isEqualToString: @"search"]) { NSSearchToolbarItem *s = [[NSSearchToolbarItem alloc] initWithItemIdentifier: ident]; s.searchField.target = self; s.searchField.action = @selector(search:); s.searchField.placeholderString = @"Search"; s.preferredWidthForSearchField = 327; return s; }
	else { NSArray *m = @{ @"back": @[@"chevron.left", @"Back", @"back:"], @"fav": @[@"heart", @"Favorite", @"toggleFav:"], @"trash": @[@"trash", @"Delete", @"trash:"] }[ident]; if (m) { i.image = [NSImage imageWithSystemSymbolName: m[0] accessibilityDescription: m[1]]; i.label = m[1]; i.target = self; i.action = NSSelectorFromString(m[2]); } }
	return i;
}
- (void)buildMenus {
	/* the menu tree of the original (read on the Mac VM, MenuSpecData.h); the items this program implements are bound to its own actions, the rest stay greyed */
	NSMenu *bar = MSBuild(kMenuSpec, @"Photos", @{ @"New Album": @"newAlbum:", @"Import…": @"importFiles:", @"Erase Deleted Items": @"eraseAll:", @"Add to Favorites": @"toggleFav:", @"Delete Photo": @"trash:", @"Years": @"viewMode:", @"Months": @"viewMode:", @"All Photos": @"viewMode:", @"Hide Sidebar": @"toggleSidebar:", @"Show Sidebar": @"toggleSidebar:", @"Zoom In": @"zoomIn:", @"Zoom Out": @"zoomOut:", @"Deselect All": @"deselectAll:", @"Settings…": @"noop:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
}
- (void)noop: (id)s {}
- (void)deselectAll: (id)s { [self.grid deselectAll: nil]; }
- (void)zoomIn: (id)s { self.cell = MIN(300, self.cell + 30); [self.grid.collectionViewLayout invalidateLayout]; }
- (void)zoomOut: (id)s { self.cell = MAX(70, self.cell - 30); [self.grid.collectionViewLayout invalidateLayout]; }
- (NSMenu *)sub: (NSString *)t of: (NSMenu *)bar { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
@end

/* arrow keys and escape in the viewer: handled by a window subclass-free hook */
@interface KeyCatcher : NSObject @end
int main(int argc, const char **argv) { @autoreleasepool { NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PApp *d = [PApp new]; a.delegate = d;
	[NSEvent addLocalMonitorForEventsMatchingMask: NSEventMaskKeyDown handler: ^NSEvent *(NSEvent *e) { if (!d.viewer) return e; if (e.keyCode == 123) { [d prevPic: nil]; return nil; } if (e.keyCode == 124) { [d nextPic: nil]; return nil; } if (e.keyCode == 53) { [d back: nil]; return nil; } return e; }];
	[a run]; } return 0; }
