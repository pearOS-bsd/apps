/* The session half of loginwindow: an agent that answers the Apple menu's events and Command-Option-Escape.
 * Built as a library (-DLW_LIBRARY) it installs the same handlers into the process that loads it: the proof on a Mac, where
 * loading it into Apple's loginwindow replaces Apple's handlers with ours (test only, a restart removes it). */
#import "SessionEvents.h"
#ifdef LW_LIBRARY
__attribute__((constructor)) static void Load(void) { dispatch_async(dispatch_get_main_queue(), ^{ LWInstallSessionHandlers(); }); }
#else
static CGEventRef Tap(CGEventTapProxy p, CGEventType type, CGEventRef e, void *ctx)
{
	if (type == kCGEventKeyDown && CGEventGetIntegerValueField(e, kCGKeyboardEventKeycode) == 53) {
		CGEventFlags f = CGEventGetFlags(e) & (kCGEventFlagMaskCommand | kCGEventFlagMaskAlternate | kCGEventFlagMaskShift | kCGEventFlagMaskControl);
		if (f == (kCGEventFlagMaskCommand | kCGEventFlagMaskAlternate)) dispatch_async(dispatch_get_main_queue(), ^{ LWShowForceQuitPanel(); });
	}
	return e;
}
int main(void)
{
	@autoreleasepool {
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy: NSApplicationActivationPolicyAccessory];
		LWInstallSessionHandlers();
		CFMachPortRef tap = CGEventTapCreate(kCGSessionEventTap, kCGTailAppendEventTap, kCGEventTapOptionListenOnly, CGEventMaskBit(kCGEventKeyDown), Tap, NULL);
		if (tap) CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(NULL, tap, 0), kCFRunLoopCommonModes);
		else LWLog(@"no event tap: Command-Option-Escape is not seen");
		[NSApp run];
	}
	return 0;
}
#endif
