#import "FCVirtual.h"
#import "../common/MDSearch.h"
#import "FCEntry.h"
#include <sys/stat.h>

NSString *const FCPathRecents = @"fc:Recents", *const FCPathAirDrop = @"fc:AirDrop", *const FCPathNetwork = @"fc:Network", *const FCPathShared = @"fc:Shared";
BOOL FCIsVirtualPath(NSString *p) { return [p hasPrefix: @"fc:"]; }
NSString *FCSearchPath(NSString *scope, NSString *query) { return [NSString stringWithFormat: @"fc:Search:%@\x1f%@", scope, query]; }
BOOL FCIsSearchPath(NSString *p) { return [p hasPrefix: @"fc:Search:"]; }
void FCSearchParts(NSString *p, NSString **scope, NSString **query) { NSArray *a = [[p substringFromIndex: 10] componentsSeparatedByString: @"\x1f"]; if (scope) *scope = a.firstObject; if (query) *query = a.count > 1 ? a[1] : @""; }
/* search tokens (Mac VM 26.7.2): the query is the typed text, then tokens after a \x1e: kind=Image, content=1 (the text is looked for in the files' contents, not their names) */
NSArray<NSString *> *FCSearchKinds(void) { return @[ @"Folder", @"Image", @"Document", @"Text", @"PDF", @"Movie", @"Music", @"Application", @"Archive" ]; }
BOOL FCKindMatches(NSString *path, NSString *kind)
{
	NSInteger r; NSString *t = FCKindGroupTitle(path, &r); NSString *ext = path.pathExtension.lowercaseString;
	if ([kind isEqualToString: @"Folder"]) return [t isEqualToString: @"Folders"]; if ([kind isEqualToString: @"Image"]) return [t isEqualToString: @"Images"]; if ([kind isEqualToString: @"PDF"]) return [t isEqualToString: @"PDF Documents"];
	if ([kind isEqualToString: @"Movie"]) return [t isEqualToString: @"Movies"]; if ([kind isEqualToString: @"Music"]) return [t isEqualToString: @"Music"]; if ([kind isEqualToString: @"Application"]) return [t isEqualToString: @"Applications"]; if ([kind isEqualToString: @"Archive"]) return [t isEqualToString: @"Archives"];
	if ([kind isEqualToString: @"Text"]) return [@[ @"txt", @"md", @"rtf", @"log", @"csv", @"json", @"xml", @"c", @"h", @"m", @"py", @"sh", @"html", @"htm" ] containsObject: ext];
	if ([kind isEqualToString: @"Document"]) return [t isEqualToString: @"Documents"] || [t isEqualToString: @"PDF Documents"] || [t isEqualToString: @"Spreadsheets"] || [t isEqualToString: @"Presentations"]; return NO;
}
NSString *FCSavedSearchPath(NSString *file) { return [@"fc:Saved:" stringByAppendingString: file]; }
BOOL FCIsSavedSearchPath(NSString *p) { return [p hasPrefix: @"fc:Saved:"]; }
/* a .savedSearch file (Spotlight smart folder, Apple's format: RawQuery, RawQueryDict, SearchCriteria with FXScopeArrayOfPaths and FXCriteriaSlices) as written by Finder's Save button */
NSString *FCWriteSavedSearch(NSString *name, NSString *scope, NSString *query, NSString *dir)
{
	NSArray *parts = [query componentsSeparatedByString: @"\x1e"]; NSString *text = parts[0], *kind = nil; BOOL content = NO; for (NSString *x in [parts subarrayWithRange: NSMakeRange(1, parts.count - 1)]) { if ([x hasPrefix: @"kind="]) kind = [x substringFromIndex: 5]; if ([x isEqualToString: @"content=1"]) content = YES; }
	BOOL all = [scope isEqualToString: @"*"]; NSMutableArray *slices = [NSMutableArray array], *clauses = [NSMutableArray array];
	if (text.length) { NSString *attr = content ? @"kMDItemTextContent" : @"kMDItemDisplayName"; [clauses addObject: [NSString stringWithFormat: @"(%@ = \"%@*\"cdw)", attr, text]]; [slices addObject: @{ @"criteria": @[ attr, @120, @104 ], @"displayValues": @[ content ? @"Contents" : @"Name", @"matches", text ], @"rowType": @0, @"subrows": @[] }]; }
	if (kind.length) { [clauses addObject: [NSString stringWithFormat: @"(kMDItemKind = \"%@\")", kind]]; [slices addObject: @{ @"criteria": @[ @"kMDItemKind", @300, @400 ], @"displayValues": @[ @"Kind", @"is", kind ], @"rowType": @0, @"subrows": @[] }]; }
	NSString *raw = [NSString stringWithFormat: @"(%@)", [clauses componentsJoinedByString: @" && "]]; NSString *scopeKey = all ? @"kMDQueryScopeComputer" : scope;
	NSDictionary *d = @{ @"CompatibleVersion": @1, @"RawQuery": raw, @"RawQueryDict": @{ @"FinderFilesOnly": @NO, @"RawQuery": raw, @"SearchScopes": @[ scopeKey ], @"UserFilesOnly": @YES },
		@"SearchCriteria": @{ @"CurrentFolderPath": @[ all ? NSHomeDirectory() : scope ], @"FXCriteriaSlices": slices, @"FXScope": @(all ? 1396925814 : 1396917107), @"FXScopeArrayOfPaths": @[ scopeKey ] }, @"SuggestedAttributes": @[], @"ViewSettings": @{ @"WindowState": @{ @"ContainerShowSidebar": @YES, @"ShowSidebar": @YES, @"ShowStatusBar": @NO, @"ShowTabView": @NO, @"ShowToolbar": @YES } } };
	[[NSFileManager defaultManager] createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: NULL]; NSString *file = [dir stringByAppendingPathComponent: [name stringByAppendingString: @".savedSearch"]];
	NSData *xml = CFBridgingRelease(CFPropertyListCreateData(NULL, (__bridge CFPropertyListRef)d, kCFPropertyListXMLFormat_v1_0, 0, NULL)); return xml.length && [xml writeToFile: file atomically: YES] ? file : nil;
}
/* (scope, query) of a saved search file */
static BOOL ReadSavedSearch(NSString *file, NSString **scope, NSString **query)
{
	NSData *d = [NSData dataWithContentsOfFile: file]; id o = d ? CFBridgingRelease(CFPropertyListCreateWithData(NULL, (__bridge CFDataRef)d, 0, NULL, NULL)) : nil; if (![o isKindOfClass: [NSDictionary class]]) return NO;
	NSArray *sc = o[@"SearchCriteria"][@"FXScopeArrayOfPaths"] ?: o[@"RawQueryDict"][@"SearchScopes"]; NSString *s0 = [sc.firstObject isKindOfClass: [NSString class]] ? sc.firstObject : @"kMDQueryScopeComputer"; *scope = [s0 hasPrefix: @"kMDQueryScope"] ? @"*" : s0;
	NSMutableString *q = [NSMutableString string]; BOOL content = NO; NSMutableArray *tok = [NSMutableArray array];
	for (NSDictionary *sl in o[@"SearchCriteria"][@"FXCriteriaSlices"]) { NSArray *dv = sl[@"displayValues"], *cr = sl[@"criteria"]; if (dv.count < 3) continue;
		if ([cr.firstObject isEqual: @"kMDItemDisplayName"]) [q setString: dv[2]]; else if ([cr.firstObject isEqual: @"kMDItemTextContent"]) { [q setString: dv[2]]; content = YES; } else if ([cr.firstObject isEqual: @"kMDItemKind"] && ![dv[2] isEqual: @"any"]) [tok addObject: [@"kind=" stringByAppendingString: dv[2]]]; }
	if (content) [tok addObject: @"content=1"]; *query = [[@[ q ] arrayByAddingObjectsFromArray: tok] componentsJoinedByString: @"\x1e"]; return YES;
}
NSString *FCTagPath(NSString *tag) { return [@"fc:Tag:" stringByAppendingString: tag]; }
NSString *FCVirtualTitle(NSString *p)
{
	if (![p hasPrefix: @"fc:"]) return nil; if ([p hasPrefix: @"fc:Tag:"]) return [p substringFromIndex: 7]; if (FCIsSavedSearchPath(p)) return [[p substringFromIndex: 9].lastPathComponent stringByDeletingPathExtension]; if (FCIsSearchPath(p)) { NSString *sc; FCSearchParts(p, &sc, NULL); return [sc isEqualToString: @"*"] ? @"Searching “This Mac”" : [NSString stringWithFormat: @"Searching “%@”", sc.lastPathComponent]; } return [p substringFromIndex: 3];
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
	if (FCIsSavedSearchPath(path)) { NSString *sc = nil, *q = nil; if (!ReadSavedSearch([path substringFromIndex: 9], &sc, &q)) return @[]; return FCVirtualEntries(FCSearchPath(sc, q)); }
	if (FCIsSearchPath(path)) {
		NSString *scope, *query; FCSearchParts(path, &scope, &query); NSArray *tp = [query componentsSeparatedByString: @"\x1e"]; NSString *q = tp[0], *kind = nil; BOOL content = NO; for (NSString *x in tp) { if ([x hasPrefix: @"kind="]) kind = [x substringFromIndex: 5]; if ([x isEqualToString: @"content=1"]) content = YES; }
		if (!q.length && !kind.length) return @[]; NSArray *roots = [scope isEqualToString: @"*"] ? @[ home, @"/Applications" ] : @[ scope ];
		if (q.length && !content) {	/* names: Spotlight, the query of the Mac's "Name Contains" */
			for (NSString *p in MDSearchPathsWithin([NSString stringWithFormat: @"kMDItemDisplayName == \"*%@*\"cd", MDSearchEscape(q)], roots, 500, 5.0)) if (!kind.length || FCKindMatches(p, kind)) [found addObject: p];
			return EntriesOf(found);
		}
		for (NSString *r in roots) Walk(r, 8, found, 500, ^BOOL(NSString *p, struct stat *sb) {
			if (kind.length && !FCKindMatches(p, kind)) return NO; if (!q.length) return YES;
			if (S_ISDIR(sb->st_mode) || sb->st_size > 1000000) return NO; NSData *dd = [NSData dataWithContentsOfFile: p options: NSDataReadingMappedIfSafe error: NULL]; NSString *txt = dd ? [[NSString alloc] initWithData: dd encoding: NSUTF8StringEncoding] : nil; return txt && [txt rangeOfString: q options: NSCaseInsensitiveSearch].location != NSNotFound; });
		return EntriesOf(found);
	}
	return @[];      /* AirDrop, Network, Shared: nothing is found without the services behind them */
}
