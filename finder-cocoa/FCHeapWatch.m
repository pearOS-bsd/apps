/* A debugging aid for the heap corruption after a drag (docs/development/DRAG-AND-DROP.md, "Heap corruption after a drop"): with FC_HEAPWATCH in the environment a thread checks the whole malloc heap
 * (malloc_zone_check) over and over from the start of a drag session until a few seconds after its end.  libmalloc reports (and aborts, or sleeps with MallocCheckHeapStart set) in the check that finds
 * a freed block that was written; the log lines "heapwatch: ..." (with /tmp/finder-debug) name the phase of the drag that the main thread had reached at the last check that passed and at the one that failed. */
#import "FCCommon.h"
#include <pthread.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <dlfcn.h>
#include <mach/mach.h>
/* the SDK stubs of the image build do not declare these two (the build then drops this file and the Finder fails to start on FCHeapPhase) */
#ifndef mach_task_self
extern mach_port_t mach_task_self_;
#define mach_task_self() mach_task_self_
#endif
extern mach_port_t mach_thread_self(void);
#include <time.h>
extern int malloc_zone_check(void *zone);
void FCHeapWatchLeakStart(void);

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
	FCHeapWatchLeakStart();
}

/* The block that was written after its free is the CoreDrag drag info (the dump shows the pointer position at +0x28 and the FourCCs 'null' and 'unkn' at +0x74 and +0x84).  FC_LEAKDRAG=1: the zones' free
 * functions are replaced by ones that recognise such a block, say who frees it (call stack) and leak it; a thread watches its first 16 bytes and, when they change, says when and what the other threads
 * of the Finder are doing (their call stacks by thread_get_state and frame pointers, with dladdr names): the writer of a block that its owner has already freed. */
typedef struct fc_zone {
	void *reserved1, *reserved2;
	size_t (*size)(struct fc_zone *, const void *);
	void *(*malloc_)(struct fc_zone *, size_t);
	void *(*calloc_)(struct fc_zone *, size_t, size_t);
	void *(*valloc_)(struct fc_zone *, size_t);
	void (*free_)(struct fc_zone *, void *);
	void *(*realloc_)(struct fc_zone *, void *, size_t);
	void (*destroy)(struct fc_zone *);
	const char *zone_name;
	void *batch_malloc, *batch_free, *introspect;
	unsigned version;
	void *memalign;
	void (*free_definite_size)(struct fc_zone *, void *, size_t);
	void *pressure_relief, *claimed_address;
	void (*try_free_default)(struct fc_zone *, void *);
} fc_zone;
extern int malloc_get_all_zones(unsigned task, void *reader, uintptr_t **addresses, unsigned *count);
extern int mprotect_x(void *, unsigned long, int) __asm("_mprotect");

#define FC_NZ 16
static struct { fc_zone *z; void (*free_)(fc_zone *, void *); void (*fds)(fc_zone *, void *, size_t); void (*tfd)(fc_zone *, void *); } gZ[FC_NZ];
static int gNZ;
static volatile unsigned long gDrag;
static unsigned long gSnap[2];
static int gLeak;

static int FCStack(char *b, int n, void **fp0, void *pc0)
{
	int l = 0; void *pc = pc0; void **fp = fp0;
	for (int i = 0; i < 24 && l < n - 200; i++) {
		Dl_info d; memset(&d, 0, sizeof d); dladdr(pc, &d);
		l += snprintf(b + l, n - l, "    %2d %p %s %s+%lx\n", i, pc, d.dli_fname ? strrchr(d.dli_fname, '/') ? strrchr(d.dli_fname, '/') + 1 : d.dli_fname : "?", d.dli_sname ? d.dli_sname : "?", d.dli_saddr ? (unsigned long)((char *)pc - (char *)d.dli_saddr) : 0UL);
		if (!fp || (unsigned long)fp < 0x1000 || ((unsigned long)fp & 7)) break;
		pc = fp[1]; fp = (void **)fp[0];
	}
	return l;
}

static int FCIsDrag(fc_zone *z, void *p)
{
	if (!p || (unsigned long)p & 0xf) return 0;
	size_t sz = z->size(z, p); if (sz < 0x90 || sz > 4096) return 0;
	unsigned *w = (unsigned *)p;
	return w[0x74 / 4] == 0x6e756c6c && w[0x80 / 4] == 0x756e6b6e;
}

static int FCCatch(fc_zone *z, void *p)
{
	if (!FCIsDrag(z, p)) return 0;
	char b[4000]; int l = snprintf(b, sizeof b, "heapwatch: the drag info %p is freed by:\n", p);
	l += FCStack(b + l, sizeof b - l, __builtin_frame_address(0), __builtin_return_address(0)); write(gRealErr, b, l);
	if (!gLeak) return 0;
	gSnap[0] = ((unsigned long *)p)[0]; gSnap[1] = ((unsigned long *)p)[1]; gDrag = (unsigned long)p;
	return 1;
}
static int FCSlot(fc_zone *z) { for (int i = 0; i < gNZ; i++) if (gZ[i].z == z) return i; return -1; }
static void FCFree(fc_zone *z, void *p) { int i = FCSlot(z); if (i >= 0 && FCCatch(z, p)) return; if (i >= 0) gZ[i].free_(z, p); }
static void FCFreeDef(fc_zone *z, void *p, size_t n) { int i = FCSlot(z); if (i >= 0 && FCCatch(z, p)) return; if (i >= 0) gZ[i].fds(z, p, n); }
static void FCTryFree(fc_zone *z, void *p) { int i = FCSlot(z); if (i >= 0 && FCCatch(z, p)) return; if (i >= 0) gZ[i].tfd(z, p); }

static void FCReportWriter(unsigned long now0, unsigned long now1)
{
	struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts);
	char b[4000]; int l = snprintf(b, sizeof b, "heapwatch: the freed drag info %#lx changed at %ld.%09ld: %016lx %016lx -> %016lx %016lx; threads:\n", gDrag, (long)ts.tv_sec, ts.tv_nsec, gSnap[0], gSnap[1], now0, now1);
	write(gRealErr, b, l);
	thread_act_array_t th; mach_msg_type_number_t n = 0;
	if (task_threads(mach_task_self(), &th, &n) != KERN_SUCCESS) return;
	for (unsigned i = 0; i < n; i++) {
		if (th[i] == mach_thread_self()) continue;
		unsigned long st[42]; mach_msg_type_number_t c = 42;
		if (thread_get_state(th[i], 4 /* x86_THREAD_STATE64 */, (thread_state_t)st, &c) != KERN_SUCCESS) { l = snprintf(b, sizeof b, "  thread %u: no state\n", i); write(gRealErr, b, l); continue; }
		l = snprintf(b, sizeof b, "  thread %u (port %#x) rip %#lx rsp %#lx:\n", i, th[i], st[16], st[7]); l += FCStack(b + l, sizeof b - l, (void **)st[6], (void *)st[16]); write(gRealErr, b, l);
	}
}

static void *FCDragWatch(void *arg)
{
	for (;;) {
		usleep(100);
		unsigned long d = gDrag; if (!d) continue;
		unsigned long *w = (unsigned long *)d;
		if (w[0] != gSnap[0] || w[1] != gSnap[1]) { FCReportWriter(w[0], w[1]); gSnap[0] = w[0]; gSnap[1] = w[1]; }
	}
	return NULL;
}

static void FCPatchZones(void)
{
	uintptr_t *zs = NULL; unsigned n = 0;
	if (malloc_get_all_zones(0, NULL, &zs, &n) != 0) return;
	for (unsigned i = 0; i < n && gNZ < FC_NZ; i++) {
		fc_zone *z = (fc_zone *)zs[i]; if (!z) continue;
		unsigned long pg = (unsigned long)z & ~0xfffUL;
		mprotect_x((void *)pg, 0x2000, 3);
		gZ[gNZ].z = z; gZ[gNZ].free_ = z->free_; gZ[gNZ].fds = z->version >= 6 ? z->free_definite_size : NULL; gZ[gNZ].tfd = z->version >= 13 ? z->try_free_default : NULL;
		char b[200]; int l = snprintf(b, sizeof b, "heapwatch: zone %p %s version %u\n", z, z->zone_name ? z->zone_name : "?", z->version); write(gRealErr, b, l);
		if (z->free_) z->free_ = FCFree;
		if (gZ[gNZ].fds) z->free_definite_size = FCFreeDef;
		if (gZ[gNZ].tfd) z->try_free_default = FCTryFree;
		gNZ++;
	}
}

void FCHeapWatchLeakStart(void)
{
	if (!getenv("FC_LEAKDRAG")) return;
	gLeak = 1; FCPatchZones();
	pthread_t t; pthread_create(&t, NULL, FCDragWatch, NULL);
}
