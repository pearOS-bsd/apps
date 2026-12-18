/* Bookmarks.plist and History.db in the formats Safari documents/uses.  Written for pearOS, BSD-2-Clause.
 * Bookmarks.plist: root dict {Title "", WebBookmarkType WebBookmarkTypeList, WebBookmarkUUID, Children [BookmarksBar, BookmarksMenu, com.apple.ReadingList]};
 * a leaf is {URIDictionary {title}, URLString, WebBookmarkType WebBookmarkTypeLeaf, WebBookmarkUUID}; a Reading List leaf also has ReadingList {DateAdded, PreviewText}
 * and ReadingListNonSync.  (Safari 26 itself keeps its own copy in Bookmarks.db, a CloudKit-synced database that is not documented; the .plist is the
 * format it still imports and exports.)  History.db: the tables Safari 26 creates (read with sqlite3 .schema on the Mac VM), dates are seconds since 2001-01-01. */
#import "Pafari.h"
#import <sqlite3.h>

NSString *PLibraryDir(void) {
	static NSString *d; static dispatch_once_t once;
	dispatch_once(&once, ^{
		const char *e = getenv("PAFARI_LIBRARY");
		d = e && *e ? @(e) : [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Safari"];
		[NSFileManager.defaultManager createDirectoryAtPath: d withIntermediateDirectories: YES attributes: nil error: nil];
	});
	return d;
}

#pragma mark Bookmarks
@implementation PBookmarks {
	NSMutableDictionary *_root;
}
+ (instancetype)shared { static PBookmarks *b; static dispatch_once_t o; dispatch_once(&o, ^{ b = [PBookmarks new]; }); return b; }
- (NSString *)path { return [PLibraryDir() stringByAppendingPathComponent: @"Bookmarks.plist"]; }
- (NSMutableDictionary *)folder: (NSString *)title {
	return [@{@"Title": title, @"WebBookmarkType": @"WebBookmarkTypeList", @"WebBookmarkUUID": NSUUID.UUID.UUIDString, @"Children": [NSMutableArray array]} mutableCopy];
}
- (NSMutableDictionary *)leaf: (NSString *)title url: (NSString *)url {
	return [@{@"URIDictionary": @{@"title": title ?: @""}, @"URLString": url, @"WebBookmarkType": @"WebBookmarkTypeLeaf", @"WebBookmarkUUID": NSUUID.UUID.UUIDString} mutableCopy];
}
- (instancetype)init {
	if (!(self = [super init])) return nil;
	NSData *d = [NSData dataWithContentsOfFile: [self path]];
	if (d) _root = [NSPropertyListSerialization propertyListWithData: d options: NSPropertyListMutableContainersAndLeaves format: NULL error: nil];
	if (![_root isKindOfClass: NSMutableDictionary.class]) {
		/* a profile that has none: the built-in Favorites of the region (see DefaultFavorites.h), as Safari makes its first Bookmarks */
		_root = [self folder: @""]; _root[@"WebBookmarkUUID"] = @"00000000-0000-0000-0000-000000000000";
		NSMutableDictionary *bar = [self folder: @"BookmarksBar"], *menu = [self folder: @"BookmarksMenu"], *rl = [self folder: @"com.apple.ReadingList"];
		for (NSArray *f in [PBookmarks defaultFavorites]) [bar[@"Children"] addObject: [self leaf: f[0] url: f[1]]];
		[_root[@"Children"] addObjectsFromArray: @[bar, menu, rl]];
		[self save];
	}
	return self;
}
+ (NSArray<NSArray<NSString *> *> *)defaultFavorites {
#include "DefaultFavorites.h"
}
- (NSMutableDictionary *)root { return _root; }
- (NSMutableDictionary *)folderTitled: (NSString *)title {
	for (NSMutableDictionary *c in _root[@"Children"]) if ([c[@"Title"] isEqual: title]) return c;
	NSMutableDictionary *f = [self folder: title]; [_root[@"Children"] addObject: f]; return f;
}
- (NSArray<NSDictionary *> *)favorites { return [self folderTitled: @"BookmarksBar"][@"Children"]; }
- (NSArray<NSDictionary *> *)readingList { return [self folderTitled: @"com.apple.ReadingList"][@"Children"]; }
+ (NSString *)titleOf: (NSDictionary *)item { return item[@"URIDictionary"][@"title"] ?: item[@"Title"] ?: item[@"URLString"]; }
- (void)addBookmark: (NSString *)title url: (NSString *)url toFolder: (NSString *)folder {
	[[self folderTitled: folder ?: @"BookmarksMenu"][@"Children"] addObject: [self leaf: title url: url]]; [self save];
}
- (void)addToReadingList: (NSString *)title url: (NSString *)url {
	NSMutableDictionary *l = [self leaf: title url: url];
	l[@"ReadingList"] = @{@"DateAdded": NSDate.date, @"PreviewText": @""}; l[@"ReadingListNonSync"] = @{@"neverFetchMetadata": @NO};
	[[self folderTitled: @"com.apple.ReadingList"][@"Children"] addObject: l]; [self save];
}
- (BOOL)remove: (NSDictionary *)item from: (NSMutableDictionary *)f {
	NSMutableArray *c = f[@"Children"];
	for (NSDictionary *x in [c copy]) {
		if ([x[@"WebBookmarkUUID"] isEqual: item[@"WebBookmarkUUID"]]) { [c removeObject: x]; return YES; }
		if ([x[@"Children"] isKindOfClass: NSArray.class] && [self remove: item from: (NSMutableDictionary *)x]) return YES;
	}
	return NO;
}
- (void)removeItem: (NSDictionary *)item { if ([self remove: item from: _root]) [self save]; }
- (void)save {
	NSData *d = [NSPropertyListSerialization dataWithPropertyList: _root format: NSPropertyListBinaryFormat_v1_0 options: 0 error: nil];
	[d writeToFile: [self path] atomically: YES];
}
@end

#pragma mark History
@implementation PHistory {
	sqlite3 *_db;
}
+ (instancetype)shared { static PHistory *h; static dispatch_once_t o; dispatch_once(&o, ^{ h = [PHistory new]; }); return h; }
- (instancetype)init {
	if (!(self = [super init])) return nil;
	NSString *p = [PLibraryDir() stringByAppendingPathComponent: @"History.db"];
	if (sqlite3_open(p.fileSystemRepresentation, &_db) != SQLITE_OK) { _db = NULL; return self; }
	sqlite3_exec(_db,
		"PRAGMA foreign_keys = ON;"
		"CREATE TABLE IF NOT EXISTS history_items (id INTEGER PRIMARY KEY AUTOINCREMENT,url TEXT NOT NULL UNIQUE,domain_expansion TEXT NULL,visit_count INTEGER NOT NULL,daily_visit_counts BLOB NOT NULL,weekly_visit_counts BLOB NULL,autocomplete_triggers BLOB NULL,should_recompute_derived_visit_counts INTEGER NOT NULL,visit_count_score INTEGER NOT NULL,status_code INTEGER NOT NULL DEFAULT 0);"
		"CREATE TABLE IF NOT EXISTS history_visits (id INTEGER PRIMARY KEY AUTOINCREMENT,history_item INTEGER NOT NULL REFERENCES history_items(id) ON DELETE CASCADE,visit_time REAL NOT NULL,title TEXT NULL,load_successful BOOLEAN NOT NULL DEFAULT 1,http_non_get BOOLEAN NOT NULL DEFAULT 0,synthesized BOOLEAN NOT NULL DEFAULT 0,redirect_source INTEGER NULL UNIQUE REFERENCES history_visits(id) ON DELETE CASCADE,redirect_destination INTEGER NULL UNIQUE REFERENCES history_visits(id) ON DELETE CASCADE,origin INTEGER NOT NULL DEFAULT 0,generation INTEGER NOT NULL DEFAULT 0,attributes INTEGER NOT NULL DEFAULT 0,score INTEGER NOT NULL DEFAULT 0);"
		"CREATE TABLE IF NOT EXISTS history_tombstones (id INTEGER PRIMARY KEY AUTOINCREMENT,start_time REAL NOT NULL,end_time REAL NOT NULL,url TEXT,generation INTEGER NOT NULL DEFAULT 0,udid TEXT,attributes INTEGER NOT NULL DEFAULT 0);"
		"CREATE TABLE IF NOT EXISTS metadata (key TEXT NOT NULL UNIQUE, value);", NULL, NULL, NULL);
	return self;
}
static double Now(void) { return NSDate.date.timeIntervalSinceReferenceDate; }
- (void)recordVisit: (NSURL *)url title: (NSString *)title {
	if (!_db || !url.absoluteString.length || ![@[@"http", @"https"] containsObject: url.scheme.lowercaseString]) return;
	sqlite3_stmt *s; NSString *u = url.absoluteString;
	sqlite3_prepare_v2(_db, "INSERT INTO history_items (url, domain_expansion, visit_count, daily_visit_counts, should_recompute_derived_visit_counts, visit_count_score) VALUES (?1, ?2, 1, X'', 1, 0) ON CONFLICT(url) DO UPDATE SET visit_count = visit_count + 1, should_recompute_derived_visit_counts = 1", -1, &s, NULL);
	sqlite3_bind_text(s, 1, u.UTF8String, -1, SQLITE_TRANSIENT);
	sqlite3_bind_null(s, 2);    /* domain_expansion: Safari's autocomplete column, not computed here */
	sqlite3_step(s); sqlite3_finalize(s);
	sqlite3_prepare_v2(_db, "INSERT INTO history_visits (history_item, visit_time, title) SELECT id, ?2, ?3 FROM history_items WHERE url = ?1", -1, &s, NULL);
	sqlite3_bind_text(s, 1, u.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_double(s, 2, Now()); sqlite3_bind_text(s, 3, (title ?: @"").UTF8String, -1, SQLITE_TRANSIENT);
	sqlite3_step(s); sqlite3_finalize(s);
}
- (void)updateTitle: (NSString *)title forURL: (NSURL *)url {
	if (!_db || !title.length || !url) return; sqlite3_stmt *s;
	sqlite3_prepare_v2(_db, "UPDATE history_visits SET title = ?2 WHERE id = (SELECT MAX(v.id) FROM history_visits v JOIN history_items i ON i.id = v.history_item WHERE i.url = ?1)", -1, &s, NULL);
	sqlite3_bind_text(s, 1, url.absoluteString.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_bind_text(s, 2, title.UTF8String, -1, SQLITE_TRANSIENT); sqlite3_step(s); sqlite3_finalize(s);
}
- (NSArray<NSDictionary *> *)recent: (int)limit {
	NSMutableArray *r = [NSMutableArray array]; if (!_db) return r; sqlite3_stmt *s;
	sqlite3_prepare_v2(_db, "SELECT i.url, v.title, v.visit_time FROM history_visits v JOIN history_items i ON i.id = v.history_item ORDER BY v.visit_time DESC LIMIT ?1", -1, &s, NULL); sqlite3_bind_int(s, 1, limit);
	while (sqlite3_step(s) == SQLITE_ROW) {
		const char *t = (const char *)sqlite3_column_text(s, 1);
		[r addObject: @{@"url": @((const char *)sqlite3_column_text(s, 0)), @"title": t ? @(t) : @"", @"time": [NSDate dateWithTimeIntervalSinceReferenceDate: sqlite3_column_double(s, 2)]}];
	}
	sqlite3_finalize(s); return r;
}
- (void)clearAll { if (_db) sqlite3_exec(_db, "DELETE FROM history_visits; DELETE FROM history_items;", NULL, NULL, NULL); }
- (void)expire {
	if (!_db) return; NSInteger days = [PPrefs() objectForKey: PKeyHistoryAgeInDaysLimit] ? [PPrefs() integerForKey: PKeyHistoryAgeInDaysLimit] : 365;
	if (days <= 0 || days >= 36500) return; char q[200];
	snprintf(q, sizeof q, "DELETE FROM history_visits WHERE visit_time < %f; DELETE FROM history_items WHERE id NOT IN (SELECT history_item FROM history_visits);", Now() - days * 86400.0);
	sqlite3_exec(_db, q, NULL, NULL, NULL);
}
@end
