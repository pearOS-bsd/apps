/* ControlCenter of pearOS: one source for a real macOS and for pearOS (replaces /System/Library/CoreServices/ControlCenter.app).  Goal and plan: docs/development/CONTROLCENTER-REPLACEMENT.md.
 * Skeleton: same Mach services as the real one at startup (research/cc-trace); status items, panel and behaviour come next. */
#import "CCDraw.h"
#import <Foundation/Foundation.h>
#import "CCBanner.h"
#import "CCServices.h"
#import "CCStatusBar.h"
#import "CCSkyLightStartup.h"
#import "CCPrefs.h"
#import "CCPanel.h"
#import "CCInput.h"
#import "CCControls.h"
#import "CCModuleWindow.h"
#import "CCAppStatusItems.h"
int main(int argc, const char *argv[])
{
	@autoreleasepool {
		[CCModuleWindow startApplication];       /* an AppKit agent like the real one (its panel is an NSWindow with the system's glass); nothing without AppKit */
		[CCServices connectAll];
		CCReadPreferences();
		CCSkyLightStartup();
		CCAppStatusItemsStart();		/* the status-item host first: our own items are scenes for it too (an item made before the listener reconnected, and FrontBoard aborts on a reconnect) */
		CCStatusBar *bar = [CCStatusBar new]; if (!getenv("CC_NO_STATUSBAR")) [bar start];       /* CC_NO_STATUSBAR: the bar already shows the items (pearOS: SystemUIServer draws a strip with the same ones); only the clicks on them are taken */
		CCPanel *panel = [CCPanel new]; CCInput *input = [[CCInput alloc] initWithPanel: panel controlItemFrame: [bar controlItemFrame] statusBar: bar]; (void)input;
		CCBannerStart(bar);       /* the banner of the volume keys (com.apple.SystemBanner) */
		CCNowPlayingStart();
		if (getenv("CC_OPEN")) [NSTimer scheduledTimerWithTimeInterval: 3 repeats: NO block: ^(NSTimer *t) { (void)t; [panel toggle]; }];       /* test switch: open the panel 3 s after the start, from the run loop (before it, its commit did not always reach the render server on pearOS) */
		if (getenv("CC_WINDOW")) { for (double t = 0; t < atof(getenv("CC_WINDOW")); t += 0.1) [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.1]]; }
		else if ([CCModuleWindow available]) [CCModuleWindow runApplication];
		else [[NSRunLoop currentRunLoop] run];
		(void)argc; (void)argv;
	}
	return 0;
}
