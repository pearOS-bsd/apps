/* The session half of loginwindow: an agent that answers the Apple menu's events and Command-Option-Escape.
 * Built as a library (-DLW_LIBRARY) it installs the same handlers into the process that loads it: the proof on a Mac, where
 * loading it into Apple's loginwindow replaces Apple's handlers with ours (test only, a restart removes it). */
#import "SessionEvents.h"
#include "HotKey.h"
#ifdef LW_LIBRARY
__attribute__((constructor)) static void Load(void) { dispatch_async(dispatch_get_main_queue(), ^{ LWInstallSessionHandlers(); }); }
#else
static void HotKey(void) { dispatch_async(dispatch_get_main_queue(), ^{ LWShowForceQuitPanel(); }); }
int main(void)
{
	@autoreleasepool {
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy: NSApplicationActivationPolicyAccessory];
		LWInstallSessionHandlers();
		if (!LWWatchForceQuitKey(HotKey)) LWLog(@"no event tap: Command-Option-Escape is not seen");
		[NSApp run];
	}
	return 0;
}
#endif
