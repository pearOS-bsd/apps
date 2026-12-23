/* File search through Spotlight, as the Mac's Finder and Spotlight do it: an MDQuery of Apple's Metadata.framework (CoreServices), answered by mds.  The calls are
 * looked up at run time, so a program that includes this needs no link to CoreServices.  Our own code (BSD-2-Clause). */
#import <Foundation/Foundation.h>
#include <dlfcn.h>

/* a value inside the quotes of a query string: the quote, the backslash and the wildcards are escaped */
static inline NSString *MDSearchEscape(NSString *s)
{
	NSMutableString *m = [NSMutableString stringWithString: s];
	for (NSString *c in @[ @"\\", @"\"", @"*", @"?" ]) [m replaceOccurrencesOfString: c withString: [@"\\" stringByAppendingString: c] options: NSLiteralSearch range: NSMakeRange(0, m.length)];
	return m;
}

/* The paths of the first `limit` results of `query` below `scopes` (paths, or kMDQueryScope* names).  Blocks until the query is done: call it off the main thread,
 * or with a timeout (MDSearchPathsWithin).  nil: Spotlight could not be asked. */
static inline NSArray<NSString *> *MDSearchPaths(NSString *query, NSArray *scopes, NSUInteger limit)
{
	void *h = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_LAZY);
	if (!h) return nil;
	CFTypeRef (*create)(CFAllocatorRef, CFStringRef, CFArrayRef, CFArrayRef) = dlsym(h, "MDQueryCreate");
	void (*setScope)(CFTypeRef, CFArrayRef, uint32_t) = dlsym(h, "MDQuerySetSearchScope");
	void (*setMax)(CFTypeRef, CFIndex) = dlsym(h, "MDQuerySetMaxCount");
	Boolean (*execute)(CFTypeRef, CFOptionFlags) = dlsym(h, "MDQueryExecute");
	CFIndex (*count)(CFTypeRef) = dlsym(h, "MDQueryGetResultCount");
	const void *(*at)(CFTypeRef, CFIndex) = dlsym(h, "MDQueryGetResultAtIndex");
	CFTypeRef (*attribute)(CFTypeRef, CFStringRef) = dlsym(h, "MDItemCopyAttribute");
	if (!create || !setScope || !setMax || !execute || !count || !at || !attribute) return nil;
	CFTypeRef q = create(kCFAllocatorDefault, (__bridge CFStringRef)query, NULL, NULL);
	if (!q) return nil;
	setScope(q, (__bridge CFArrayRef)scopes, 0);
	setMax(q, (CFIndex)limit);
	NSMutableArray *paths = nil;
	if (execute(q, 1 /* kMDQuerySynchronous */)) {
		paths = [NSMutableArray array];
		CFIndex n = count(q);
		for (CFIndex i = 0; i < n && paths.count < limit; i++) {
			NSString *p = CFBridgingRelease(attribute((CFTypeRef)at(q, i), CFSTR("kMDItemPath")));
			if (p) [paths addObject: p];
		}
	}
	CFRelease(q);
	return paths;
}

/* MDSearchPaths for a caller that has to answer now: at most `seconds`, then nil (the query is left to end on its own) */
static inline NSArray<NSString *> *MDSearchPathsWithin(NSString *query, NSArray *scopes, NSUInteger limit, double seconds)
{
	__block NSArray *result = nil;
	dispatch_semaphore_t done = dispatch_semaphore_create(0);
	dispatch_async(dispatch_get_global_queue(0, 0), ^{ result = MDSearchPaths(query, scopes, limit); dispatch_semaphore_signal(done); });
	return dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC))) ? nil : result;
}
