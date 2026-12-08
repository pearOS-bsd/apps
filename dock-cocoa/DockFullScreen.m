#import <Foundation/Foundation.h>
#import <xpc/xpc.h>
#import <dlfcn.h>
#import "DockFullScreen.h"
#import "SkyLightAPI.h"
#import "DockServer.h"
/* The requests (AppKit 26 _NSFullScreenDockConnectionSend*, opcode = the constant stored under "message"; keys and reply keys read from the functions and their reply blocks, AppKit.dis):
 *   1 enter  : wid, spaceName, oldtransition, displayUUID, dawindows (array of window numbers taking part), backgroundWindows        -> success, duration, spid, subspid, reduced
 *   2 exit   : wid, exitForClose, oldtransition, gotospace, (dawindows, backgroundWindows)                                           -> success, duration, reduced, spid
 *   5 create : spaceName, uuid, placementAnchorSpaceUUID, placementDirection, switch, displayUUID                                    -> success, spid, subspid
 *   7 remove : uuid;  4 title: name;  0xc update space: spid;  0xe update subspace;  0x10 can add tile: wid, spid -> add, switching;  0x11 add tile: wid, spid, left -> success, spid;  0x12 / 0x13 / 0x14 tiles
 * What the real Dock does inside (spaces, the transitions) is not known; this makes the space for real (SLSSpaceCreate type 4, SLSMoveWindowsToManagedSpace, SLSManagedDisplaySetCurrentSpace) and answers the rest with success. */

static uint64_t (*fCreate)(int, int, CFDictionaryRef); static int (*fDestroy)(int, uint64_t), (*fMove)(int, CFArrayRef, uint64_t), (*fCurrent)(int, CFStringRef, uint64_t), (*fShow)(int, CFArrayRef), (*fHide)(int, CFArrayRef), (*fSetName)(int, uint64_t, CFStringRef);
static CFStringRef (*fActiveDisplay)(int);
static int cid;
static NSMutableDictionary<NSString *, NSNumber *> *spaceByName, *spaceByUUID; static NSMutableDictionary<NSNumber *, NSArray *> *windowsOfSpace;
static void load(void)
{
	static int done; if (done) return; done = 1; const SkyLightAPI *sl = SkyLightLoad(); if (!sl) return; cid = sl->MainConnectionID();
	fCreate = dlsym(RTLD_DEFAULT, "SLSSpaceCreate"); fDestroy = dlsym(RTLD_DEFAULT, "SLSSpaceDestroy"); fMove = dlsym(RTLD_DEFAULT, "SLSMoveWindowsToManagedSpace"); fCurrent = dlsym(RTLD_DEFAULT, "SLSManagedDisplaySetCurrentSpace");
	fShow = dlsym(RTLD_DEFAULT, "SLSShowSpaces"); fHide = dlsym(RTLD_DEFAULT, "SLSHideSpaces"); fSetName = dlsym(RTLD_DEFAULT, "SLSSpaceSetName"); fActiveDisplay = dlsym(RTLD_DEFAULT, "SLSCopyActiveMenuBarDisplayIdentifier");
	spaceByName = [NSMutableDictionary dictionary]; spaceByUUID = [NSMutableDictionary dictionary]; windowsOfSpace = [NSMutableDictionary dictionary];
}
/* AppKit sends every number of these messages as an XPC uint64 (the opcode "message", "wid", "spid", "subspid" and the window numbers of "dawindows": xpc_dictionary_set_uint64 / xpc_uint64_create in the
 * functions _NSFullScreenDockConnectionSend*, AppKit 26.7.2) and reads the numbers of the replies with xpc_dictionary_get_uint64.  xpc_dictionary_get_int64 of libxpc answers 0 for a uint64 value, and a reply with
 * an int64 "spid" reads as 0 in AppKit: the first version of this service (int64 both ways) saw opcode 0 in every request and answered a space 0, so nothing happened (t43 / wm3). */
/* "subspid" is the tile space of the full-screen space: AppKit makes an NSCGSSpace of it (+[NSCGSSpace spaceWithSpaceID:] asserts a non-zero id: with subspid 0 the Finder died in -[_NSEnterFullScreenTransitionController _doSucceededToEnterFullScreen], t45 / t46).  The tile spaces are not modelled by the window server: the full-screen space itself is answered. */
static uint64_t numberOf(xpc_object_t m, const char *key)
{
	xpc_object_t v = xpc_dictionary_get_value(m, key); if (!v) return 0; xpc_type_t t = xpc_get_type(v);
	if (t == XPC_TYPE_UINT64) return xpc_uint64_get_value(v); if (t == XPC_TYPE_INT64) return (uint64_t)xpc_int64_get_value(v); if (t == XPC_TYPE_BOOL) return xpc_bool_get_value(v) ? 1 : 0; return 0;
}
static NSArray *windowNumbers(xpc_object_t m, const char *key, int64_t extra)
{
	NSMutableArray *a = [NSMutableArray array]; xpc_object_t arr = xpc_dictionary_get_value(m, key);
	if (arr && xpc_get_type(arr) == XPC_TYPE_ARRAY) for (size_t i = 0; i < xpc_array_get_count(arr); i++) { xpc_object_t v = xpc_array_get_value(arr, i); if (xpc_get_type(v) == XPC_TYPE_INT64) [a addObject: @(xpc_int64_get_value(v))]; else if (xpc_get_type(v) == XPC_TYPE_UINT64) [a addObject: @(xpc_uint64_get_value(v))]; }
	if (extra && ![a containsObject: @(extra)]) [a insertObject: @(extra) atIndex: 0];
	return a;
}
static NSString *displayUUID(xpc_object_t m)
{
	const char *u = xpc_dictionary_get_string(m, "displayUUID"); if (u && *u) return @(u);
	CFStringRef d = fActiveDisplay ? fActiveDisplay(cid) : NULL; return d ? (__bridge_transfer NSString *)d : nil;
}
static uint64_t makeSpace(NSString *name, NSString *uuid)
{
	if (!fCreate) return 0; uint64_t sid = fCreate(cid, 4, (__bridge CFDictionaryRef)@{});
	if (sid && name.length && fSetName) fSetName(cid, sid, (__bridge CFStringRef)name);        /* SLSSpaceSetName takes a CFString (a C string here crashed the Dock inside SkyLight: t44, the Dock came back with empty tiles and AppKit never got its answer) */
	if (sid) { if (name) spaceByName[name] = @(sid); if (uuid) spaceByUUID[uuid] = @(sid); }
	return sid;
}
/* fills the reply r of the request m (also called by test/fullscreen_test.m with plain dictionaries: the numbers are AppKit's, uint64) */
void DockFullScreenAnswer(void *request, void *reply)
{
	xpc_object_t m = (__bridge xpc_object_t)request, r = (__bridge xpc_object_t)reply;
	int64_t op = (int64_t)numberOf(m, "message"); if (op == 1 || op == 2 || op == 5 || op == 7) load();        /* SkyLight is needed for the requests that make or move spaces only */
	NSString *name = xpc_dictionary_get_string(m, "spaceName") ? @(xpc_dictionary_get_string(m, "spaceName")) : nil, *uuid = xpc_dictionary_get_string(m, "uuid") ? @(xpc_dictionary_get_string(m, "uuid")) : nil;
	int64_t wid = (int64_t)numberOf(m, "wid"); uint64_t sid = 0;
	{ char *d = xpc_copy_description(m); DockDebugLog([NSString stringWithFormat: @"dock: fullscreen request %lld: %s", (long long)op, d]); free(d); }
	switch (op) {
	case 5: sid = makeSpace(name, uuid); xpc_dictionary_set_bool(r, "success", sid != 0); xpc_dictionary_set_uint64(r, "spid", sid); xpc_dictionary_set_uint64(r, "subspid", sid); break;
	case 1: {
		sid = name ? spaceByName[name].unsignedLongLongValue : 0; if (!sid) sid = makeSpace(name ?: [NSString stringWithFormat: @"fs-%lld", (long long)wid], nil);
		NSArray *ws = windowNumbers(m, "dawindows", wid); windowsOfSpace[@(sid)] = ws;
		if (sid && fMove && ws.count) { int e = fMove(cid, (__bridge CFArrayRef)ws, sid); DockDebugLog([NSString stringWithFormat: @"dock: fullscreen: windows %@ -> space %llu: %d", ws, (unsigned long long)sid, e]); }
		NSString *du = displayUUID(m); if (sid && fCurrent && du) { int e = fCurrent(cid, (__bridge CFStringRef)du, sid); DockDebugLog([NSString stringWithFormat: @"dock: fullscreen: display %@ -> space %llu: %d", du, (unsigned long long)sid, e]); }
		if (sid && fShow) { int e = fShow(cid, (__bridge CFArrayRef)@[ @(sid) ]); DockDebugLog([NSString stringWithFormat: @"dock: fullscreen: show space %llu: %d", (unsigned long long)sid, e]); }
		xpc_dictionary_set_bool(r, "success", sid != 0); xpc_dictionary_set_double(r, "duration", 0.5); xpc_dictionary_set_uint64(r, "spid", sid); xpc_dictionary_set_uint64(r, "subspid", sid); xpc_dictionary_set_bool(r, "reduced", false); break; }
	case 2: {
		sid = numberOf(m, "spid"); if (!windowsOfSpace[@(sid)]) sid = 0;                  /* AppKit names the space it leaves ("spid"); else the one that holds the window */
		if (!sid) for (NSNumber *k in windowsOfSpace) { NSArray *ws = windowsOfSpace[k]; if ([ws containsObject: @(wid)]) { sid = k.unsignedLongLongValue; break; } }
		NSArray *ws = sid ? windowsOfSpace[@(sid)] : windowNumbers(m, "dawindows", wid);
		if (fMove && ws.count) fMove(cid, (__bridge CFArrayRef)ws, 1);                     /* back to the desktop (space 1) */
		if (sid && fHide) fHide(cid, (__bridge CFArrayRef)@[ @(sid) ]);
		NSString *du = displayUUID(m); if (fCurrent && du) fCurrent(cid, (__bridge CFStringRef)du, 1);
		xpc_dictionary_set_bool(r, "success", true); xpc_dictionary_set_double(r, "duration", 0.5); xpc_dictionary_set_bool(r, "reduced", false); xpc_dictionary_set_uint64(r, "spid", sid); break; }
	case 7: { sid = uuid ? spaceByUUID[uuid].unsignedLongLongValue : 0; if (sid && fDestroy) { fDestroy(cid, sid); [windowsOfSpace removeObjectForKey: @(sid)]; } xpc_dictionary_set_bool(r, "success", true); break; }
	case 0x10: xpc_dictionary_set_bool(r, "add", false); xpc_dictionary_set_bool(r, "switching", false); break;
	default: xpc_dictionary_set_bool(r, "success", true); xpc_dictionary_set_uint64(r, "spid", numberOf(m, "spid")); break;
	}
	DockDebugLog([NSString stringWithFormat: @"dock: fullscreen request %lld -> space %llu (create %p destroy %p move %p current %p show %p)", (long long)op, (unsigned long long)sid, fCreate, fDestroy, fMove, fCurrent, fShow]);
}
static void handle(xpc_object_t m)
{
	xpc_object_t r = xpc_dictionary_create_reply(m); if (!r) return;
	DockFullScreenAnswer((__bridge void *)m, (__bridge void *)r);
	xpc_connection_send_message(xpc_dictionary_get_remote_connection(m), r);
}
void DockFullScreenStart(void)
{
	if (access("/tmp/dock-no-fullscreen", F_OK) == 0) return;       /* a switch for tests: without the service AppKit's requests find nobody, as before */
	xpc_connection_t l = xpc_connection_create_mach_service("com.apple.dock.fullscreen", dispatch_get_main_queue(), XPC_CONNECTION_MACH_SERVICE_LISTENER);
	xpc_connection_set_event_handler(l, ^(xpc_object_t c) {
		if (xpc_get_type(c) != XPC_TYPE_CONNECTION) return;
		xpc_connection_set_event_handler((xpc_connection_t)c, ^(xpc_object_t m) { if (xpc_get_type(m) == XPC_TYPE_DICTIONARY) handle(m); });
		xpc_connection_resume((xpc_connection_t)c);
	});
	xpc_connection_resume(l); static id keep; keep = (id)l;
}
