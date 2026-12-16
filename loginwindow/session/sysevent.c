/* sysevent CODE: sends one of the Apple menu's events to the system process (test tool: our caller, the system's loginwindow). */
#include <stdio.h>
#include <string.h>
#include "SystemEvent.h"
int main(int argc, char **argv)
{
	if (argc != 2 || strlen(argv[1]) != 4) { fprintf(stderr, "usage: sysevent abtm|apwn|slep|rrst|rsdn|rest|shut|logo|rlgo|sclk\n"); return 2; }
	const unsigned char *c = (const unsigned char *)argv[1];
	int err = LWSendSystemEvent((uint32_t)c[0] << 24 | c[1] << 16 | c[2] << 8 | c[3]);
	printf("%s: %d\n", argv[1], err);
	return err != 0;
}
