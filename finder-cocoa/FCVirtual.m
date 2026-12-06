#import "FCVirtual.h"
#import "FCEntry.h"
#include <sys/stat.h>

NSString *const FCPathRecents = @"fc:Recents", *const FCPathAirDrop = @"fc:AirDrop", *const FCPathNetwork = @"fc:Network", *const FCPathShared = @"fc:Shared";
BOOL FCIsVirtualPath(NSString *p) { return [p hasPrefix: @"fc:"]; }
NSString *FCSearchPath(NSString *scope, NSString *query) { return [NSString stringWithFormat: @"fc:Search:%@\x1f%@", scope, query]; }
BOOL FCIsSearchPath(NSString *p) { return [p hasPrefix: @"fc:Search:"]; }
void FCSearchParts(NSString *p, NSString **scope, NSString **query) { NSArray *a = [[p substringFromIndex: 10] componentsSeparatedByString: @"\x1f"]; if (scope) *scope = a.firstObject; if (query) *query = a.count > 1 ? a[1] : @""; }
NSString *FCTagPath(NSString *tag) { return [@"fc:Tag:" stringByAppendingString: tag]; }
NSString *FCVirtualTitle(NSString *p)
{
	if (![p hasPrefix: @"fc:"]) return nil; if ([p hasPrefix: @"fc:Tag:"]) return [p substringFromIndex: 7]; if (FCIsSearchPath(p)) { NSString *sc; FCSearchParts(p, &sc, NULL); return [sc isEqualToString: @"*"] ? @"Searching “This Mac”" : [NSString stringWithFormat: @"Searching “%@”", sc.lastPathComponent]; } return [p substringFromIndex: 3];
}

/* a walk of the user's folders: the visible files below `dir` (not into packages or Library), at most `limit` of them, no deeper than `depth` */
static void Walk(NSString *dir, int depth, NSMutableArray *out, NSUInteger limit, BOOL (^want)(NSString *path, struct stat *sb))
{
	if (depth < 0 || out.count >= limit) return; NSFileManager *fm = [NSFileManager defaultManager];
	for (NSString *n in [fm contentsOfDirectoryAtPath: dir error: NULL]) {
		if ([n hasPrefix: @"."] || out.count >= limit) continue; NSString *p = [dir stringByAppendingPathComponent: n]; struct stat sb; if (lstat(p.fileSystemRepresentation, &sb)) continue;
		BOOL isdir = S_ISDIR(sb.st_mode), pkg = isdir && n.pathExtension.length;
		if (isdir && !pkg && !([dir isEqualToString: NSHomeDirectory()] && [n isEqualToString: @"Library"])) Walk(p, depth - 1, out, limit, want);
		if (want(p, &sb)) [out addObject: p];
	}
}
static NSArray<FCEntry *> *EntriesOf(NSArray *paths)
{
	NSMutableArray *a = [NSMutableArray array]; for (NSString *p in paths) { FCEntry *e = [FCEntry new]; e->name = p.lastPathComponent; e->path = p; [e refreshAttributes]; [a addObject: e]; } return a;
}
NSArray<FCEntry *> *FCVirtualEntries(NSString *path)
{
	NSString *home = NSHomeDirectory(); NSMutableArray *found = [NSMutableArray array];
	if ([path isEqualToString: FCPathRecents]) {
		time_t cutoff = time(NULL) - 30 * 86400; for (NSString *r in @[ @"Desktop", @"Documents", @"Downloads", @"Pictures", @"Movies", @"Music" ]) Walk([home stringByAppendingPathComponent: r], 4, found, 400, ^BOOL(NSString *p, struct stat *sb) { return !S_ISDIR(sb->st_mode) && MAX(sb->st_mtime, sb->st_atime) >= cutoff; });
		NSArray *sorted = [found sortedArrayUsingComparator: ^NSComparisonResult(NSString *x, NSString *y) { struct stat a, b; stat(x.fileSystemRepresentation, &a); stat(y.fileSystemRepresentation, &b); time_t ta = MAX(a.st_mtime, a.st_atime), tb = MAX(b.st_mtime, b.st_atime); return ta > tb ? NSOrderedAscending : ta < tb ? NSOrderedDescending : NSOrderedSame; }];
		return EntriesOf(sorted);
	}
	if ([path hasPrefix: @"fc:Tag:"]) {
		NSString *tag = [path substringFromIndex: 7]; Walk(home, 4, found, 500, ^BOOL(NSString *p, struct stat *sb) { NSArray *t = nil; [[NSURL fileURLWithPath: p] getResourceValue: &t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; return [t containsObject: tag]; });
		return EntriesOf(found);
	}
	if (FCIsSearchPath(path)) {
		NSString *scope, *q; FCSearchParts(path, &scope, &q); if (!q.length) return @[]; NSArray *roots = [scope isEqualToString: @"*"] ? @[ home, @"/Applications" ] : @[ scope ];
		for (NSString *r in roots) Walk(r, 8, found, 500, ^BOOL(NSString *p, struct stat *sb) { return [p.lastPathComponent rangeOfString: q options: NSCaseInsensitiveSearch].location != NSNotFound; });
		return EntriesOf(found);
	}
	return @[];      /* AirDrop, Network, Shared: nothing is found without the services behind them */
}
