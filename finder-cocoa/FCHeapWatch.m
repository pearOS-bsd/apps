/* A debugging aid for the heap corruption after a drag (docs/development/DRAG-AND-DROP.md, "Heap corruption after a drop"): with FC_HEAPWATCH in the environment a thread checks the whole malloc heap
 * (malloc_zone_check) over and over from the start of a drag session until a few seconds after its end.  libmalloc reports (and aborts, or sleeps with MallocCheckHeapStart set) in the check that finds
 * a freed block that was written; the log lines "heapwatch: ..." (with /tmp/finder-debug) name the phase of the drag that the main thread had reached at the last check that passed and at the one that failed. */
#import "FCCommon.h"
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <dlfcn.h>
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

/* libmalloc reports a freed block that was written on stderr and then sleeps 100 seconds (MallocCheckHeapStart set): a thread reads stderr through a pipe, passes it on, and when the report names the
 * block ("freed object 0x...") dumps the memory around it with the symbols of the words that point into code or data (the isa or vtable of what the block was, what wrote into it).  Started with
 * FC_HEAPWATCH in the environment, before main. */
static int gRealErr = -1, gPipeR = -1;

static void FCHeapDump(unsigned long x)
{
	char b[600];
	int l = snprintf(b, sizeof b, "heapwatch: block %#lx, memory around it (* = the corrupt free-list entry)\n", x); write(gRealErr, b, l);
	for (unsigned long a = (x & ~0xfUL) - 0x60; a < x + 0x120; a += 16) {
		unsigned long *w = (unsigned long *)a; Dl_info d0, d1; memset(&d0, 0, sizeof d0); memset(&d1, 0, sizeof d1);
		int k = dladdr((void *)w[0], &d0), m = dladdr((void *)w[1], &d1);
		l = snprintf(b, sizeof b, "heapwatch: %#lx%s %016lx %016lx  %s %s\n", a, a == (x & ~0xfUL) ? " *" : "  ", w[0], w[1], k && d0.dli_sname ? d0.dli_sname : "", m && d1.dli_sname ? d1.dli_sname : ""); write(gRealErr, b, l);
	}
}

static void *FCErrPump(void *arg)
{
	char buf[2048];
	for (;;) {
		ssize_t n = read(gPipeR, buf, sizeof buf - 1); if (n <= 0) break;
		write(gRealErr, buf, n); buf[n] = 0;
		char *p = strstr(buf, "freed object 0x"); if (p) { unsigned long x = strtoul(p + 13, NULL, 16); if (x) FCHeapDump(x); }
	}
	return NULL;
}

__attribute__((constructor)) static void FCHeapWatchInit(void)
{
	if (!getenv("FC_HEAPWATCH")) return;
	int fds[2]; if (pipe(fds) != 0) return;
	gRealErr = dup(2); gPipeR = fds[0]; dup2(fds[1], 2); close(fds[1]);
	pthread_t t; pthread_create(&t, NULL, FCErrPump, NULL);
}
