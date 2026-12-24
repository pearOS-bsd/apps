/*
 * The Finder's crash report must keep the FIRST fault when the program's own dump faults too (FCCrash.m).  A child faults at a known address, its dump faults at another one;
 * the report must hold the first address and the note of the second fault, the lines written after it must be there, and the child must die of the first signal.
 */
#include <fcntl.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
#include "FCCrash.h"

#define	FIRST	((volatile int *)0x1230)
#define	SECOND	((volatile int *)0x4560)

static void bad_extra(int fd, void *ctx) { (void)ctx; (void)!write(fd, "extra: start\n", 13); *SECOND = 1; (void)!write(fd, "extra: not reached\n", 19); }

int main(void)
{
	static char rep[8192];
	const char *path = "crashtest-report.txt";
	int st = 0, fail = 0;
	pid_t c = fork();

	if (c == 0) { FCInstallCrashHandler(path, bad_extra); *FIRST = 1; _exit(0); }
	waitpid(c, &st, 0);
	int fd = open(path, O_RDONLY);
	if (fd < 0 || read(fd, rep, sizeof rep - 1) <= 0) { puts("FAIL no report"); return 1; }
	close(fd); unlink(path);
	if (!strstr(rep, "fault address 0x1230")) { puts("FAIL the first fault is not in the report"); fail = 1; }
	if (!strstr(rep, "extra: start") || !strstr(rep, "second fault while writing this report") || !strstr(rep, "0x4560")) { puts("FAIL the second fault is not noted"); fail = 1; }
	if (strstr(rep, "extra: not reached")) { puts("FAIL the dump went on after its fault"); fail = 1; }
	if (!WIFSIGNALED(st) || WTERMSIG(st) != SIGSEGV) { printf("FAIL the child did not die of the first signal (status %#x)\n", st); fail = 1; }
	if (fail) fputs(rep, stdout); else puts("ok   the first fault stays in the report, the process dies of it");
	return fail;
}
