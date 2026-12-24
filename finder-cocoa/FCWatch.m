/* The folder watcher of the Finder: Apple's FSEvents client (on pearOS against the fseventsd of d/darwin/fseventsd). */
#import "FCCommon.h"
#include <sys/stat.h>

#ifdef FC_OPEN_HEADERS      /* the open header tree of the FreeBSD build has no FSEvents.h: the declarations of the calls used here (public API of CoreServices) */
typedef struct __FSEventStream *FSEventStreamRef; typedef const struct __FSEventStream *ConstFSEventStreamRef;
typedef struct { long version; void *info; const void *(*retain)(const void *); void (*release)(const void *); CFStringRef (*copyDescription)(const void *); } FSEventStreamContext;
typedef void (*FSEventStreamCallback)(ConstFSEventStreamRef, void *, unsigned long, void *, const uint32_t *, const uint64_t *);
extern FSEventStreamRef FSEventStreamCreate(CFAllocatorRef, FSEventStreamCallback, FSEventStreamContext *, CFArrayRef, uint64_t, double, uint32_t);
extern void FSEventStreamSetDispatchQueue(FSEventStreamRef, dispatch_queue_t);
extern unsigned char FSEventStreamStart(FSEventStreamRef);
extern void FSEventStreamStop(FSEventStreamRef), FSEventStreamInvalidate(FSEventStreamRef), FSEventStreamRelease(FSEventStreamRef);
#define kFSEventStreamEventIdSinceNow 0xFFFFFFFFFFFFFFFFULL
#define kFSEventStreamCreateFlagNoDefer 0x2u
#define kFSEventStreamEventFlagMustScanSubDirs 0x1u
#endif

@implementation FCWatch { FSEventStreamRef stream; NSString *path; dispatch_block_t block; }
/* directory level: each path is a directory in which something changed; only the watched one matters (by identity: /tmp and /private/tmp are one) */
static void FCEvents(ConstFSEventStreamRef s, void *info, unsigned long n, void *paths, const uint32_t *flags, const uint64_t *ids)
{
	FCWatch *w = (__bridge FCWatch *)info; struct stat want, st; char **p = paths;
	if (stat(w->path.fileSystemRepresentation, &want)) want.st_ino = 0;
	for (unsigned long i = 0; i < n; i++)
		if ((flags[i] & kFSEventStreamEventFlagMustScanSubDirs) || (!stat(p[i], &st) && st.st_ino == want.st_ino && st.st_dev == want.st_dev)) { FCDebug(@"fsevents: %s changed", p[i]); w->block(); return; }
}
- (instancetype)initWithFolder:(NSString *)folder changed:(dispatch_block_t)changed
{
	if (!(self = [super init]) || !folder.length) return nil;
	path = [folder copy]; block = [changed copy];
	FSEventStreamContext c = { 0, (__bridge void *)self, NULL, NULL, NULL };
	stream = FSEventStreamCreate(NULL, FCEvents, &c, (__bridge CFArrayRef)@[ path ], kFSEventStreamEventIdSinceNow, 0.1, kFSEventStreamCreateFlagNoDefer);
	if (!stream) return nil;
	FSEventStreamSetDispatchQueue(stream, dispatch_get_main_queue());      /* callbacks and -stop on one queue: no callback after -stop */
	if (!FSEventStreamStart(stream)) { FCDebug(@"fsevents: no stream on %@", path); [self stop]; return nil; }
	return self;
}
- (void)stop { if (stream) { FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream); stream = NULL; } }
- (void)dealloc { [self stop]; }
@end
