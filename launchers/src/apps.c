/* Apps.app (com.apple.apps.launcher): asks the Dock to show or hide the applications grid, as macOS 26.7.2 does (main = one call). */
#include <CoreFoundation/CoreFoundation.h>
extern int CoreDockSendNotification(CFStringRef name, int flags);
int main(void) { CoreDockSendNotification(CFSTR("com.apple.launchpad.toggle"), 0); return 0; }
