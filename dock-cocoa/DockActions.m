#import "DockActions.h"
#import "layout/dock_layout.h"
#import "DockBounce.h"
#import "DockRunning.h"
#import "DockMinimize.h"
#import <CoreServices/CoreServices.h>
#import <ApplicationServices/ApplicationServices.h>
void DockOpenTile(DockTile *t)
{
	if (t.minimized) { DockRestoreMinimized(t.minimized); return; }        /* a minimized window: it comes back */
	NSString *path = t.kind == DOCK_TRASH ? [NSHomeDirectory() stringByAppendingPathComponent: @".Trash"] : t.path; if (!path.length) return;
	NSLog(@"dock: open tile %@ kind %d", path, (int)t.kind);
	DockBounceStart(t);
	NSURL *u = [NSURL fileURLWithPath: path];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
	LSOpenCFURLRef((__bridge CFURLRef)u, NULL);
#pragma clang diagnostic pop
	/* The real Dock's click on a running application ends in LaunchServices sending it the Apple Event 'rapp' (kAEReopenApplication), which AppKit turns into applicationShouldHandleReopen:hasVisibleWindows:
	 * (the Finder opens a window when it has none).  pearOS has no Apple Event routing between processes yet (appleeventsd only answers the check-in; AESendMessage by bundle id gives -600, see
	 * docs/development/FINDER-E2E.md "Run 4"), so until it has, the Dock also posts the distributed notification that the GNUstep Dock posted and the Cocoa Finder listens to (main.m dockReopen:). */
	/* by path, and with the pid when the running list has the application: the Finder takes either (its own bundle path or its pid; the running list can lag or hold an earlier instance, and then no notification went out at all) */
	if (t.kind == DOCK_APP && t.path.length) {
		NSLog(@"dock: LSOpen done, posting com.wsbsd.dock.reopen for %@", t.path);
		int pid = 0; for (NSDictionary *a in DockRunningApplications()) if ([[a[@"path"] stringByStandardizingPath] isEqualToString: [t.path stringByStandardizingPath]]) { pid = [a[@"pid"] intValue]; break; }
		[[NSDistributedNotificationCenter defaultCenter] postNotificationName: @"com.wsbsd.dock.reopen" object: nil userInfo: @{ @"path": t.path, @"pid": @(pid) } deliverImmediately: YES];
	}
}
void DockQuitTile(DockTile *t)
{
	if (!t.bundleIdentifier.length) return;
	const char *bid = t.bundleIdentifier.UTF8String; AEDesc target; AppleEvent ev;
	if (AECreateDesc(typeApplicationBundleID, bid, strlen(bid), &target) != noErr) return;
	if (AECreateAppleEvent(kCoreEventClass, kAEQuitApplication, &target, kAutoGenerateReturnID, kAnyTransactionID, &ev) == noErr) { AESendMessage(&ev, NULL, kAENoReply, kAEDefaultTimeout); AEDisposeDesc(&ev); }
	AEDisposeDesc(&target);
}
void DockRevealTile(DockTile *t)
{
	if (!t.path.length) return;
	NSTask *k = [NSTask new]; k.launchPath = @"/usr/bin/open"; k.arguments = @[ @"-R", t.path ]; @try { [k launch]; } @catch (NSException *e) {}
}
