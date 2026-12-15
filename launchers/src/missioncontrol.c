/* Mission Control's launcher (com.apple.exposelauncher): argv[1] 0 all windows (default), 1 show desktop, 2 the windows of the front application (the Dock passes these from its tile menu). */
#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
extern int CoreDockSendNotification(CFStringRef name, int flags);
int main(int argc, char **argv) {
	CFStringRef names[] = { CFSTR("com.apple.expose.awake"), CFSTR("com.apple.showdesktop.awake"), CFSTR("com.apple.expose.front.awake") };
	unsigned what = argc > 1 ? (unsigned)atoi(argv[1]) : 0;
	CoreDockSendNotification(names[what > 2 ? 0 : what], 0);
	return 0;
}
