/* WindowManager (Cocoa): window tiling for pearOS, the part of WindowManager.app (macOS 15 / 26) that tiles windows:
 *   - the server of com.apple.windowmanager.server (WMServer.m): AppKit asks it to tile a window (Window > Move & Resize, the green button's popover: WMRequestTilingPositionActionInfo), it answers with a
 *     _WMClientResizeWindowRequest that the application carries out (the same wire as Apple's);
 *   - the drag to the edge of the screen (WMEdgeDrag.m): a translucent tile preview while the window is dragged to an edge or a corner, the tile when the button goes up.
 * The numbers are measured on a Mac (WMTiling.c, docs/development/WINDOW-SNAPPING.md).  Own code, BSD-2-Clause. */
#import "WMPrefix.h"
#include <stdarg.h>

int WMLogging;
void WMLog(NSString *fmt, ...)
{
	if (!WMLogging) return;
	va_list ap; va_start(ap, fmt); NSString *s = [[NSString alloc] initWithFormat: fmt arguments: ap]; va_end(ap);
	struct timespec ts; clock_gettime(CLOCK_REALTIME, &ts);       /* a time on every line: how long a spring takes is the question the log is asked */
	fprintf(stderr, "WindowManager: %ld.%03ld %s\n", (long)ts.tv_sec % 1000, ts.tv_nsec / 1000000, s.UTF8String); fflush(stderr);
}

@interface WMDelegate : NSObject <NSApplicationDelegate> @end
@implementation WMDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	WMLog(@"launched");
	WMDebugStart();
	WMServerStart();
	WMEdgeDragStart();
}
@end

int main(int argc, char **argv)
{
	@autoreleasepool {
		WMLogging = getenv("WM_LOG") != NULL || access("/tmp/wm-debug", F_OK) == 0;       /* the agent of the launchd job has no environment of mine: the file switches the log on */
		NSApplication *a = [NSApplication sharedApplication]; a.activationPolicy = NSApplicationActivationPolicyAccessory;
		static WMDelegate *d; d = [WMDelegate new]; a.delegate = d; [a run];
	}
	return 0;
}
