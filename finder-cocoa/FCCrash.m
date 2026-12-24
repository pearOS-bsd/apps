/*
 * The Finder's crash report: a fatal signal writes the registers and the call stack (frame pointers from the interrupted context, symbols by dladdr) to a file (the kernel log
 * only has the faulting address).
 *
 * The first fault is the one that matters.  The program's own dump (`extra`) reads structures at offsets taken from one macOS build and can fault itself; the handler used to
 * be entered again then, truncated the report and died of the second signal (SIGBUS in the AttributeGraph dump), so the first error was lost.  Now the report is truncated only
 * once, a fault inside `extra` is noted and skipped, and the process dies of the FIRST signal.
 *
 * No Objective-C here: test/crash compiles this file as C.
 */
#ifndef __APPLE__
#define _GNU_SOURCE
#endif
#include <dlfcn.h>
#include <fcntl.h>
#include <setjmp.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#ifdef __APPLE__
#include <sys/ucontext.h>
#else
#include <ucontext.h>
#endif
#include "FCCrash.h"

static const char *report_path;
static void (*report_extra)(int, void *);
static volatile sig_atomic_t in_handler, in_extra;
static sigjmp_buf extra_jmp;

static void put(int fd, const char *s, int l) { if (l > 0) (void)!write(fd, s, (size_t)l); }

static void registers(int fd, void *ctx, void **pc, void ***fp)
{
	char b[512]; ucontext_t *uc = ctx; *pc = NULL; *fp = NULL; int l = 0;
#if defined(__APPLE__) && defined(__x86_64__)
	*fp = (void **)uc->uc_mcontext->__ss.__rbp; *pc = (void *)uc->uc_mcontext->__ss.__rip;
	l = snprintf(b, sizeof b, "rax %llx rbx %llx rcx %llx rdx %llx rsi %llx rdi %llx r8 %llx r9 %llx r10 %llx r11 %llx r12 %llx r13 %llx r14 %llx r15 %llx rsp %llx\n", uc->uc_mcontext->__ss.__rax, uc->uc_mcontext->__ss.__rbx, uc->uc_mcontext->__ss.__rcx, uc->uc_mcontext->__ss.__rdx, uc->uc_mcontext->__ss.__rsi, uc->uc_mcontext->__ss.__rdi, uc->uc_mcontext->__ss.__r8, uc->uc_mcontext->__ss.__r9, uc->uc_mcontext->__ss.__r10, uc->uc_mcontext->__ss.__r11, uc->uc_mcontext->__ss.__r12, uc->uc_mcontext->__ss.__r13, uc->uc_mcontext->__ss.__r14, uc->uc_mcontext->__ss.__r15, uc->uc_mcontext->__ss.__rsp);
#elif defined(__linux__) && defined(__x86_64__)
	*fp = (void **)uc->uc_mcontext.gregs[REG_RBP]; *pc = (void *)uc->uc_mcontext.gregs[REG_RIP];
#else
	(void)uc;
#endif
	put(fd, b, l);
}

static void handler(int sig, siginfo_t *si, void *ctx)
{
	char b[512]; int l;
	if (in_handler) {		/* a fault of the handler itself: the report stays */
		int fd = open(report_path, O_WRONLY | O_APPEND);
		l = snprintf(b, sizeof b, "second fault while writing this report: signal %d fault address %p (the report above is the first fault)\n", sig, si ? si->si_addr : NULL);
		if (fd >= 0) { put(fd, b, l); close(fd); }
		if (in_extra) siglongjmp(extra_jmp, 1);
		_exit(128 + sig);
	}
	in_handler = 1;
	int fd = open(report_path, O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0644); if (fd < 0) _exit(128 + sig);
	void *pc; void **fp;
	l = snprintf(b, sizeof b, "signal %d fault address %p\n", sig, si ? si->si_addr : NULL); put(fd, b, l);
	registers(fd, ctx, &pc, &fp);
	/* the walk of the frames may fault too (a broken chain): the same guard as the program's dump */
	if (sigsetjmp(extra_jmp, 1) == 0) {
		in_extra = 1;
		for (int i = 0; i < 40; i++) {
			Dl_info di; memset(&di, 0, sizeof di); dladdr(pc, &di);
			l = snprintf(b, sizeof b, "%2d %p %s +%lx  %s +%lx\n", i, pc, di.dli_fname ? di.dli_fname : "?", (unsigned long)((char *)pc - (char *)di.dli_fbase), di.dli_sname ? di.dli_sname : "?", di.dli_saddr ? (unsigned long)((char *)pc - (char *)di.dli_saddr) : 0UL); put(fd, b, l);
			if (!fp || (unsigned long)fp < 0x1000 || ((unsigned long)fp & 7)) break;
			pc = fp[1]; fp = (void **)fp[0];
		}
	}
	in_extra = 0;
	if (report_extra && sigsetjmp(extra_jmp, 1) == 0) { in_extra = 1; report_extra(fd, ctx); }
	in_extra = 0;
	close(fd); signal(sig, SIG_DFL); raise(sig);
}

void FCInstallCrashHandler(const char *path, void (*extra)(int, void *))
{
	static char altstack[65536]; stack_t ss = { .ss_sp = altstack, .ss_size = sizeof altstack, .ss_flags = 0 };
	static const int sigs[] = { SIGILL, SIGABRT, SIGSEGV, SIGBUS, SIGTRAP };
	struct sigaction sa;
	report_path = path; report_extra = extra;
	sigaltstack(&ss, NULL);
	memset(&sa, 0, sizeof sa); sa.sa_sigaction = handler; sigemptyset(&sa.sa_mask);
	sa.sa_flags = SA_ONSTACK | SA_SIGINFO | SA_NODEFER;		/* SA_NODEFER: a fault of the same kind inside the handler comes back to it instead of killing without a note */
	for (unsigned i = 0; i < sizeof sigs / sizeof sigs[0]; i++) sigaction(sigs[i], &sa, NULL);
}
