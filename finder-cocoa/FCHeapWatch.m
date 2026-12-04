/* A debugging aid for the heap corruption after a drag (docs/development/DRAG-AND-DROP.md, "Heap corruption after a drop"): with FC_HEAPWATCH in the environment a thread checks the whole malloc heap
 * (malloc_zone_check) over and over from the start of a drag session until a few seconds after its end.  libmalloc reports (and aborts, or sleeps with MallocCheckHeapStart set) in the check that finds
 * a freed block that was written; the log lines "heapwatch: ..." (with /tmp/finder-debug) name the phase of the drag that the main thread had reached at the last check that passed and at the one that failed. */
#import "FCCommon.h"
#include <pthread.h>
#include <stdlib.h>
extern int malloc_zone_check(void *zone);

static const char *volatile gPhase = "idle";
static volatile int gRun, gStopAt;
static pthread_t gThread;

void FCHeapPhase(const char *phase)
{
	if (!getenv("FC_HEAPWATCH")) return;
	gPhase = phase; FCDebug(@"heapwatch: phase %s", phase);
}

static void *FCHeapWatchLoop(void *arg)
{
	unsigned n = 0;
	while (gRun) {
		const char *before = gPhase;
		if (gStopAt && (int)time(NULL) >= gStopAt) break;
		FCDebug(@"heapwatch: check %u starts (phase %s)", n, before);
		int ok = malloc_zone_check(NULL);
		FCDebug(@"heapwatch: check %u %s (phase %s -> %s)", n, ok ? "passed" : "FAILED", before, gPhase);
		n++;
		usleep(2000);
	}
	FCDebug(@"heapwatch: stopped after %u checks", n);
	return NULL;
}

void FCHeapWatchStart(void)
{
	if (!getenv("FC_HEAPWATCH") || gRun) return;
	gRun = 1; gStopAt = 0; pthread_create(&gThread, NULL, FCHeapWatchLoop, NULL);
}

void FCHeapWatchStopSoon(int seconds)
{
	if (gRun) gStopAt = (int)time(NULL) + seconds;
}
