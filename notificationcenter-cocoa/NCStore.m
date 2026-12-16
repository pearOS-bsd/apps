#import "NCStore.h"
#if __has_include(<sqlite3.h>)
#include <sqlite3.h>
#else	/* the open header tree of the cross build has no sqlite3.h: the few declarations used (sqlite3.h's own values) */
typedef struct sqlite3 sqlite3; typedef struct sqlite3_stmt sqlite3_stmt;
#define SQLITE_OK 0
#define SQLITE_ROW 100
#define SQLITE_OPEN_READONLY 1
int sqlite3_open_v2(const char *, sqlite3 **, int, const char *); int sqlite3_close(sqlite3 *); int sqlite3_busy_timeout(sqlite3 *, int);
int sqlite3_prepare_v2(sqlite3 *, const char *, int, sqlite3_stmt **, const char **); int sqlite3_step(sqlite3_stmt *); int sqlite3_finalize(sqlite3_stmt *);
const unsigned char *sqlite3_column_text(sqlite3_stmt *, int); const void *sqlite3_column_blob(sqlite3_stmt *, int); int sqlite3_column_bytes(sqlite3_stmt *, int); double sqlite3_column_double(sqlite3_stmt *, int);
#endif

static NSString *appNameOf(NSString *bundle)	/* the display name is not in the store: the last part of the bundle id */
{
	NSString *s = [bundle componentsSeparatedByString: @"."].lastObject ?: bundle;
	return s.length ? [[[s substringToIndex: 1] uppercaseString] stringByAppendingString: [s substringFromIndex: 1]] : bundle;
}

NSArray *NCStoredDelivered(NSString *dir)
{
	if (!dir) dir = [NSHomeDirectory() stringByAppendingPathComponent: @"Library/Group Containers/group.com.apple.usernoted"];
	NSString *path = [dir stringByAppendingPathComponent: @"db2/db"]; NSMutableArray *out = [NSMutableArray array]; sqlite3 *db = NULL; sqlite3_stmt *s = NULL;
	if (![[NSFileManager defaultManager] fileExistsAtPath: path] || sqlite3_open_v2([path fileSystemRepresentation], &db, SQLITE_OPEN_READONLY, NULL) != SQLITE_OK) { if (db) sqlite3_close(db); return out; }
	sqlite3_busy_timeout(db, 500);
	if (sqlite3_prepare_v2(db, "SELECT a.identifier, r.data, r.delivered_date FROM record r JOIN app a ON a.app_id=r.app_id WHERE r.delivered_date IS NOT NULL ORDER BY r.delivered_date DESC, r.rec_id DESC", -1, &s, NULL) == SQLITE_OK) {
		while (sqlite3_step(s) == SQLITE_ROW) {
			const char *ident = (const char *)sqlite3_column_text(s, 0); if (!ident) continue; NSString *b = @(ident);
			NSData *d = [NSData dataWithBytes: sqlite3_column_blob(s, 1) length: sqlite3_column_bytes(s, 1)];
			NSDictionary *rec = [NSPropertyListSerialization propertyListWithData: d options: 0 format: NULL error: NULL]; NSDictionary *req = [rec isKindOfClass: [NSDictionary class]] ? rec[@"req"] : nil;
			if (![req isKindOfClass: [NSDictionary class]]) continue;
			NSString *iden = [req[@"iden"] isKindOfClass: [NSString class]] ? req[@"iden"] : @"";
			NSMutableDictionary *n = [NSMutableDictionary dictionaryWithObjectsAndKeys: b, @"bundle", iden, @"id", [NSString stringWithFormat: @"%@|%@", b, iden], @"uid", appNameOf(b), @"appName", [NSDate dateWithTimeIntervalSinceReferenceDate: sqlite3_column_double(s, 2)], @"date", nil];
			for (NSString *k in @[ @"titl", @"subt", @"body" ]) if ([req[k] isKindOfClass: [NSString class]]) n[@{ @"titl": @"title", @"subt": @"subtitle", @"body": @"body" }[k]] = req[k];
			[out addObject: n];
		}
		sqlite3_finalize(s);
	}
	sqlite3_close(db); return out;
}
