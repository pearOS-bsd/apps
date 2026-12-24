/* The Finder's crash report (a test aid): plain C, so that test/crash can build it on any POSIX system. */
#include <stddef.h>

/* Writes the report of a fatal signal to `path`; `extra` (may be NULL) adds the program's own state after the call stack.  A fault inside `extra` is noted in the report and
 * does not touch what was written before. */
void FCInstallCrashHandler(const char *path, void (*extra)(int fd, void *ucontext));
