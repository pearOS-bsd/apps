/* The Apple events the Apple menu sends to the system process (loginwindow), as -[_NSAppleMenu ...] of AppKit 26.7.2 does
 * (docs/development/APPLE-MENU.md): class 'aevt', target typeProcessSerialNumber { 0, kSystemProcess }. */
#include <stdint.h>
enum {
	kLWAboutThisMac = 'abtm', kLWForceQuitPanel = 'apwn', kLWSleep = 'slep', kLWShowRestartDialog = 'rrst', kLWShowShutDownDialog = 'rsdn',
	kLWRestart = 'rest', kLWShutDown = 'shut', kLWLogOut = 'logo', kLWReallyLogOut = 'rlgo', kLWLockScreen = 'sclk'
};
int LWSendSystemEvent(uint32_t eventID);	/* OSStatus */
