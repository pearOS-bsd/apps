#import "DockMinimize.h"
#import "SkyLightAPI.h"
#import "DockRunning.h"
#import "DockServer.h"
#import <dlfcn.h>
#import <CoreServices/CoreServices.h>
@implementation DockMinimized @end
static NSMutableArray<DockMinimized *> *list;
static void (^changed)(void);
NSArray<DockMinimized *> *DockMinimizedWindows(void) { return list ?: @[]; }
void DockMinimizedSetChangedHandler(void (^h)(void)) { changed = [h copy]; }

/* the application that owns a window: SLSGetWindowOwner (the owner's connection) and SLSConnectionGetPID, then the running list of LaunchServices */
static NSString *OwnerPath(SLCid cid, uint32_t wid)
{
	int (*owner)(SLCid, SLWid, int *) = dlsym(RTLD_DEFAULT, "SLSGetWindowOwner"); int (*cpid)(SLCid, int *) = dlsym(RTLD_DEFAULT, "SLSConnectionGetPID");
	int oc = 0, pid = 0; if (!owner || !cpid || owner(cid, wid, &oc) != 0 || cpid(oc, &pid) != 0 || pid <= 0) return nil;
	for (NSDictionary *a in DockRunningApplications()) if ([a[@"pid"] intValue] == pid) return a[@"path"];
	return nil;
}
/* the application of a process serial number (the one the request carries, the one CoreDock registered with): GetProcessPID, then the running list of LaunchServices (t44: the owner of the window gave no application, the tile had the generic icon) */
static NSString *PsnPath(uint64_t psn)
{
	OSStatus (*gpp)(const ProcessSerialNumber *, pid_t *) = dlsym(RTLD_DEFAULT, "GetProcessPID"); if (!gpp || !psn) return nil;
	ProcessSerialNumber p = { (UInt32)(psn >> 32), (UInt32)psn }; pid_t pid = 0;
	if (gpp(&p, &pid) != 0 || pid <= 0) return nil;
	for (NSDictionary *a in DockRunningApplications()) if ([a[@"pid"] intValue] == pid) return a[@"path"];
	return nil;
}
BOOL DockMinimizeWindow(uint32_t wid, NSString *title, BOOL animate, uint32_t client, uint64_t psn)
{
	const SkyLightAPI *sl = SkyLightLoad(); if (!sl || !sl->OrderWindow) return NO;
	SLCid cid = sl->MainConnectionID();
	for (DockMinimized *m in list) if (m.windowID == wid) return YES;          /* already minimized */
	DockMinimized *m = [DockMinimized new]; m.windowID = wid; m.title = title.length ? title : @"Window"; m.appPath = PsnPath(psn) ?: OwnerPath(cid, wid); m.client = client;
	CGRect b = CGRectZero; if (sl->GetWindowBounds) sl->GetWindowBounds(cid, wid, &b); m.frame = b;
	(void)animate;                                                            /* the genie is not done: the window goes at once */
	CGError e = sl->OrderWindow(cid, wid, 0 /* out */, 0);
	if (e != 0 && sl->TransactionCreate) {                                    /* the window server did not take the plain request: the same through a transaction */
		CFTypeRef tx = sl->TransactionCreate(cid);
		if (tx) { sl->TransactionOrderWindow(tx, wid, 0, 0); e = sl->TransactionCommit(tx, 1); CFRelease(tx); }
	}
	DockDebugLog([NSString stringWithFormat: @"dock: minimize window %u \"%@\" of %@ frame %@ client %u: order out error %d (not fatal)", wid, m.title, m.appPath, NSStringFromRect(NSRectFromCGRect(b)), client, (int)e]);
	/* The order out is not what minimizes: the application takes the window off the screen itself when the transaction completes (AppKit _minimizeSucceeded:; t44: the window was gone and listed with the minimized mark in the
	 * Window menu although this call had failed), so a refused order out (the window server did not know the Dock's right to order another application's window, or a prototype that is not verified) leaves the tile. */
	if (!list) list = [NSMutableArray array];
	[list addObject: m]; if (changed) changed();
	return YES;
}
void DockForgetMinimized(uint32_t wid)
{
	for (DockMinimized *m in [list copy]) if (m.windowID == wid) { [list removeObject: m]; if (changed) changed(); }
}
void DockRestoreMinimized(DockMinimized *m)
{
	if (!m) return;
	/* The Dock does not put the window back itself: it tells the application (CoreDock's SelectWindow, 97000), and AppKit's _doRestoreComingFromDock orders the window in, makes it key and updates its own
	 * minimized state.  When there is no client port (the application registered with another Dock) or the message does not go, the window is ordered in here. */
	if (m.client) DockServerSendSelectWindow(m.client, m.windowID);
	else {
		const SkyLightAPI *sl = SkyLightLoad(); if (sl && sl->OrderWindow) { SLCid cid = sl->MainConnectionID(); CGError e = sl->OrderWindow(cid, m.windowID, 1 /* above */, 0); DockDebugLog([NSString stringWithFormat: @"dock: restore window %u without a client port: order in error %d", m.windowID, (int)e]); }
	}
	[list removeObject: m]; if (changed) changed();
}
