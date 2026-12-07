/* FCAGProbe.m: a test aid for the SwiftUI graph (AttributeGraph) under the Cocoa Finder (docs/development/FINDER-CRASH.md).  Build: FC_EXTRA_SRC=this file sh ../../../build-bsd.sh OUT.
   dyld interposes the deadline and cancel entry points of AttributeGraph; the wrappers call the real ones and, while /tmp/finder-agprobe exists, write one line per call to /var/tmp/finder-agprobe.log:
   "ts" (mach_absolute_time), the call, its arguments and what it returned. */
#import "FCCommon.h"
#include <mach/mach_time.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdarg.h>

extern void AGGraphSetDeadline(void *graph, uint64_t deadline) __attribute__((weak_import));
extern uint64_t AGGraphGetDeadline(void *graph) __attribute__((weak_import));
extern _Bool AGGraphHasDeadlinePassed(void) __attribute__((weak_import));
extern void AGGraphCancelUpdate(void) __attribute__((weak_import));
extern _Bool AGGraphCancelUpdateIfNeeded(void) __attribute__((weak_import));

static void FCAGLog(const char *fmt, ...)
{
	if (access("/tmp/finder-agprobe", F_OK) != 0) return;
	char b[300]; va_list ap; va_start(ap, fmt); int n = vsnprintf(b, sizeof b, fmt, ap); va_end(ap);
	int fd = open("/var/tmp/finder-agprobe.log", O_WRONLY | O_CREAT | O_APPEND, 0666); if (fd < 0) return;
	char t[64]; int m = snprintf(t, sizeof t, "%llu ", (unsigned long long)mach_absolute_time()); write(fd, t, m); write(fd, b, n); write(fd, "\n", 1); close(fd);
}
static void FCAGSetDeadline(void *g, uint64_t d)
{
	FCAGLog("SetDeadline graph %p deadline %llu (in %lld)", g, (unsigned long long)d, (long long)(d - mach_absolute_time()));
	if (access("/tmp/finder-nodeadline", F_OK) == 0 && d != ~0ULL) { FCAGLog("  ignored (/tmp/finder-nodeadline)"); return; }	/* an experiment: no deadline at all */
	AGGraphSetDeadline(g, d);
}
static _Bool FCAGHasDeadlinePassed(void) { _Bool r = AGGraphHasDeadlinePassed(); FCAGLog("HasDeadlinePassed -> %d", r); return r; }
static void FCAGCancelUpdate(void) { FCAGLog("CancelUpdate"); AGGraphCancelUpdate(); }
static _Bool FCAGCancelUpdateIfNeeded(void) { _Bool r = AGGraphCancelUpdateIfNeeded(); FCAGLog("CancelUpdateIfNeeded -> %d", r); return r; }

typedef struct { const void *replacement; const void *replacee; } FCInterpose;
__attribute__((used)) static const FCInterpose fcAGInterpose[] __attribute__((section("__DATA,__interpose"))) = {
	{ (const void *)FCAGSetDeadline, (const void *)AGGraphSetDeadline },
	{ (const void *)FCAGHasDeadlinePassed, (const void *)AGGraphHasDeadlinePassed },
	{ (const void *)FCAGCancelUpdate, (const void *)AGGraphCancelUpdate },
	{ (const void *)FCAGCancelUpdateIfNeeded, (const void *)AGGraphCancelUpdateIfNeeded },
};
