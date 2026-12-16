/* The server of com.apple.windowmanager.server (WindowManager.app of macOS 26): AppKit's WMClientWindowManager (WindowManagement.framework) connects with BoardServices (BSXPC) and sends
 * WMXPCWindowTransaction objects (window life cycle, properties, ordering, tiling requests); the server calls back the client's WMXPCClientInterface (performResizeWindowRequest: ...).
 * Everything is reached through the run time: the classes are private and have no header.  Protocol and evidence: docs/development/WINDOW-SNAPPING.md, research/docs/DOCK-WINDOWMANAGER-WALLPAPER.md.
 * What this server does: it keeps the windows the clients announce (window identifier = UUID, CGWindowID, frame), answers a tiling request (Window > Move & Resize, the green button's popover,
 * the drag to the screen edge) with a resize request for the window, and lets every fence go.  It does not order or move windows itself (WM_APPLY=1 does what the first wm-stub did: the shape and the order
 * through SkyLight).  Own code, BSD-2-Clause. */
#import "WMPrefix.h"

@class WMConn;
@interface WMWindow : NSObject
@property (strong) NSString *uuid;
@property uint32_t cgid;
@property (weak) WMConn *conn;
@property NSRect frame;          /* AppKit coordinates (origin bottom left), as the client announced it */
@property BOOL haveFrame;
@property int tile;              /* the WM_TILE_ position the window was tiled to, 0: not tiled */
@property NSRect untiled;        /* the frame it had before the first tile (the size it gets back when it is dragged away) */
@property WMRect tileFrame;      /* the frame the tile gave it, top left origin (a divider that the user moves is found by comparing with it) */
@property BOOL tagged;
@property NSRect target;         /* the frame of the last tiling request (AppKit coordinates): where the spring is going */
@property BOOL haveTarget;
@property BOOL pending;          /* a resize request of ours is on its way to the client: the frames it announces meanwhile are the animation, not the user */
@property (strong) NSString *reqID;
@end
@implementation WMWindow @end

static NSMutableDictionary<NSString *, WMWindow *> *gWindows;      /* window identifier -> window */
static NSMutableArray *gConns;

@interface WMConn : NSObject
@property (strong) id connection;
@property (strong) id client;           /* the proxy of the client's WMXPCClientInterface */
@end

static NSRect ScreenTop(void) { NSRect f = [[NSScreen mainScreen] frame]; return NSMakeRect(f.origin.x, 0, f.size.width, f.size.height); }
/* the area tiles fill, top left origin: the screen under the menu bar and above the Dock (NSScreen.visibleFrame is the answer of AppKit: the same the Mac's WindowManager reads) */
WMRect WMVisibleTop(void)
{
	/* The visible frame is taken once the Dock is there and kept: when the first window of this process comes on the screen the window server sends the notification 1201 (the Dock's rectangle, a fixed stand-in:
	 * 65 points high), AppKit's visible frame then grows by 6 points (699 -> 705 in t45) and the tiles of the drag to the edge came out 6 points taller than those of the menu (the Mac's are 699 high either way). */
	static WMRect kept; static BOOL have;
	NSScreen *s = [NSScreen mainScreen]; NSRect f = s.frame, v = s.visibleFrame;
	WMRect r = { v.origin.x - f.origin.x, f.size.height - NSMaxY(v) + f.origin.y, v.size.width, v.size.height };
	if (have) return kept;
	if (v.origin.y - f.origin.y > 1) { kept = r; have = YES; }          /* the Dock reserves its part of the bottom */
	return r;
}
/* the frame of a resize request is in CG coordinates (top left origin of the main display): AppKit converts it with -[NSWindow convertRectFromCGCoordinates:] in -_resizeFromWindowManagerWithTargetGeometry:springSettings:completion:
 * (decompiled; tried with AppKit coordinates on the GPU VM: Top and Bottom swapped places and the tiles were pushed up from under the Dock).  The frames that the clients send in their transactions are AppKit's (bottom left origin). */
static NSRect ToCG(WMRect r) { return NSMakeRect(r.x, r.y, r.w, r.h); }
static WMRect FromAppKit(NSRect r) { NSRect f = [[NSScreen mainScreen] frame]; return (WMRect){ r.origin.x - f.origin.x, f.origin.y + f.size.height - NSMaxY(r), r.size.width, r.size.height }; }

/* asks the client of a window to give it that frame (CG coordinates, top left origin): _WMClientResizeWindowRequest of WindowManagement.framework, carried out by AppKit with the spring animation */
static NSRect AppKitFromTop(NSRect r) { NSRect f = [[NSScreen mainScreen] frame]; return NSMakeRect(r.origin.x + f.origin.x, f.origin.y + f.size.height - (r.origin.y + r.size.height), r.size.width, r.size.height); }
static void SendResize(WMWindow *w, NSRect frame, BOOL sizeOnly)
{
	if (!sizeOnly) { w.target = AppKitFromTop(frame); w.haveTarget = YES; }
	NSString *rid = [[NSUUID UUID] UUIDString]; w.pending = YES; w.reqID = rid; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if ([w.reqID isEqual: rid]) w.pending = NO; });
	id client = w.conn.client; if (!client) { @try { client = w.conn.client = [w.conn.connection performSelector: NSSelectorFromString(@"remoteTarget")]; } @catch (id e) { WMLog(@"remoteTarget: %@", e); } }
	if (!client) { WMLog(@"resize: window %@ has no client", w.uuid); return; }
	Class gc = NSClassFromString(@"_WMResizeTargetGeometry"), rq = NSClassFromString(@"_WMClientResizeWindowRequest"), sp = NSClassFromString(@"_WMSpringAnimationSettings");
	id geo = sizeOnly ? WM_MSG(id, NSSize)(gc, NSSelectorFromString(@"targetGeometryWithSize:"), frame.size)
	                  : WM_MSG(id, NSRect, long)(gc, NSSelectorFromString(@"targetGeometryWithFrame:contentsGravity:"), frame, 0);
	id spring = WM_MSG(id, double, double, double, double)([sp alloc], NSSelectorFromString(@"initWithMass:stiffness:damping:epsilon:"), 1.0, 300.0, 30.0, 0.01);
	id req = WM_MSG(id, id, id, id, id, BOOL)([rq alloc], NSSelectorFromString(@"initWithRequestID:windowID:targetGeometry:springSettings:requiresResponse:"), rid, w.uuid, geo, spring, YES);
	WMLog(@"resize %@ to %@ (%@)", w.uuid, NSStringFromRect(frame), sizeOnly ? @"size only" : @"frame");
	@try { WM_MSG(void, id)(client, NSSelectorFromString(@"performResizeWindowRequest:"), req); } @catch (id e) { WMLog(@"resize: exception %@", e); }
}

/* The tiling state of a window goes to its client as an agent property (WMWindowAgentPropertySnapshot, WMXPCClientInterface applyAgentPropertySnapshots:): AppKit's -[NSWindow tilingState] reads it, and Window > Move & Resize >
 * Return to Previous Size (_zoomUntile:) is enabled when the window has one.  validProperties: a bit per field (1 in user window set, 2 mostly occluded, 4 live resize, 8 and 0x10 the others: all set). */
static void PushTilingState(WMWindow *w, int pos, NSRect untiled, double normalized, BOOL tiled)
{
	id client = w.conn.client; if (!client) { @try { client = w.conn.client = [w.conn.connection performSelector: NSSelectorFromString(@"remoteTarget")]; } @catch (id e) { } }
	Class sc = NSClassFromString(@"WMWindowAgentPropertySnapshot"), ts = NSClassFromString(@"_WMWindowTilingState"); if (!client || !sc || !ts) return;
	@try {
		id snap = [[sc alloc] performSelector: NSSelectorFromString(@"initWithWindowIdentifier:") withObject: w.uuid];
		[snap setValue: @1 forKey: @"inUserWindowSet"];
		if (tiled) { id st = WM_MSG(id, long, NSRect, double)([ts alloc], NSSelectorFromString(@"initWithTilingPosition:untiledFrame:normalizedSize:"), pos, untiled, normalized); [snap setValue: st forKey: @"tilingState"]; }
		WM_MSG(void, unsigned long)(snap, NSSelectorFromString(@"setValidProperties:"), 0x1f);
		WMLog(@"tiling state of %@: position %d tiled %d", w.uuid, pos, tiled);
		[client performSelector: NSSelectorFromString(@"applyAgentPropertySnapshots:") withObject: @[ snap ]];
	} @catch (id e) { WMLog(@"tiling state: exception %@", e); }
}

/* Window > Move & Resize, the green button's popover: a window and a tiling position (WM_TILE_*) */
void WMTileWindow(WMWindow *w, int pos, BOOL fromDrag)
{
	WMRect v = WMVisibleTop(), out;
	if (pos == WM_TILE_UNTILE) {
		if (w.tile) { w.tile = 0; SendResize(w, ToCG(FromAppKit(w.untiled)), NO); PushTilingState(w, 0, NSZeroRect, 0, NO); }
		return;
	}
	if (!w.haveFrame) { WMLog(@"tile: no frame known for %@", w.uuid); return; }
	if (!wm_tile_frame(pos, v, FromAppKit(w.frame), fromDrag, &out)) { WMLog(@"tile: position %d has no single frame", pos); return; }
	/* "Return to Previous Size" / a drag away give this size back.  The frame that the client announces while a spring runs is a step of the animation, and the last step lands 1 to 3 points off the target: the
	 * untiled frame drifted by a point with every Return.  While our request is on its way the window is where the request sends it. */
	if (!w.tile) w.untiled = (w.pending && w.haveTarget) ? w.target : w.frame;
	w.tile = pos == WM_TILE_CENTER ? 0 : pos; w.tileFrame = out;
	SendResize(w, ToCG(out), NO);
	if (w.tile) PushTilingState(w, pos, w.untiled, v.w > 0 ? out.w / v.w : 1, YES);
}

WMWindow *WMWindowForCGID(uint32_t cgid)
{
	for (WMWindow *w in gWindows.allValues) if (w.cgid == cgid) return w;
	return nil;
}
/* The window server's window that is dragged is not always the one whose number the client announced: an AppKit window is two windows of the window server (the client window and the picture window of the render path), and
 * the pointer's drag moves the one under it.  The server's window is then found by its box: the size the client announced and the origin nearest to the box (t43: 'candidate ... ' without '(known to the server)' for every drag,
 * so the drop of the edge drag found no window and nothing was tiled). */
WMWindow *WMWindowForBox(WMRect box)
{
	WMWindow *best = nil; double bd = 1e9;
	for (WMWindow *w in gWindows.allValues) {
		if (!w.haveFrame || !w.conn) continue;
		WMRect f = FromAppKit(w.frame);
		if (fabs(f.w - box.w) > 2 || fabs(f.h - box.h) > 2) continue;
		double d = fabs(f.x - box.x) + fabs(f.y - box.y); if (d < bd) { bd = d; best = w; }
	}
	return best;
}
/* The frames the clients announce follow a window while the window server drags it (AppKit sends its new frame at every step: action type 2 / 26), whatever window numbers the window server lists for it: the list's
 * bounds of the render window stay where they were (t44: 'window 225 moved +0 +0' during a drag that the picture and the client's frames followed; the client window itself is listed at its last
 * place, not under the pointer).  WMWindowFramesSnapshot takes the windows with a frame; WMWindowMovedSince finds the one whose origin moved with its size kept. */
/* Only the windows that contain the point (px, py) (top left origin: where the button went down) are taken.  The table holds every window a client ever announced (a Finder announces one for every menu and popup: 274 after
 * 2.5 h of the e2e run) and its order is the hash's: a list cut at 64 windows lost the window under the press in a long session, the drag was never found and nothing was tiled (e2e s36, every edge drag of a run, 20261216). */
int WMWindowFramesSnapshot(__unsafe_unretained WMWindow **ws, WMRect *fr, int max, double px, double py)
{
	int n = 0;
	for (WMWindow *w in gWindows.allValues) {
		if (n >= max) break; if (!w.haveFrame || !w.conn) continue;
		WMRect f = FromAppKit(w.frame); if (px < f.x || px >= f.x + f.w || py < f.y || py >= f.y + f.h) continue;
		ws[n] = w; fr[n++] = f;
	}
	return n;
}
WMRect WMWindowRect(WMWindow *w) { return FromAppKit(w.frame); }
uint32_t WMWindowCGID(WMWindow *w) { return w.cgid; }
NSRect WMWindowUntiledFrame(WMWindow *w) { return w.untiled; }
int WMWindowTile(WMWindow *w) { return w.tile; }
void WMWindowUntiled(WMWindow *w) { w.tile = 0; }
void WMWindowResizeToUntiledSize(WMWindow *w, NSPoint grabInWindowTop, double share)
{
	/* a tiled window dragged away: back to the size it had, under the pointer (the pointer keeps its share of the width) */
	NSRect o = w.untiled, f = w.frame; (void)grabInWindowTop; (void)share; f.size = o.size; SendResize(w, f, YES);
}
NSRect WMWindowFrame(WMWindow *w) { return w.frame; }

/* the user resized a tiled window (a divider moved): the tiles that share the divider follow (Apple: tiled windows that touch resize together) */
static void FollowDivider(WMWindow *a, NSRect newFrame)
{
	double xd, yd; WMRect now = FromAppKit(newFrame);
	if (!wm_divider_change(a.tile, a.tileFrame, now, &xd, &yd)) return;
	WMLog(@"divider moved by %@: x %g y %g", a.uuid, xd, yd);
	a.tileFrame = now;
	for (WMWindow *o in gWindows.allValues) {
		if (o == a || !o.tile || o.pending) continue;
		WMRect nf; wm_follow_frame(o.tile, o.tileFrame, xd, yd, &nf);
		if (nf.x == o.tileFrame.x && nf.y == o.tileFrame.y && nf.w == o.tileFrame.w && nf.h == o.tileFrame.h) continue;
		o.tileFrame = nf; SendResize(o, ToCG(nf), NO);
	}
}

/* the windows of a client that went away (the Finder restarted): they would stay in the table for ever and be taken for windows under the pointer */
static void WMForgetConnection(WMConn *c)
{
	for (NSString *k in [gWindows allKeys]) if (gWindows[k].conn == c) [gWindows removeObjectForKey: k];
}

@interface WMTarget : NSObject
@property (weak) WMConn *conn;
@end
@implementation WMTarget
- (void)handleXPCWindowTransaction:(id)t completionHandler:(void (^)(NSError *))h
{
	for (id a in [t performSelector: NSSelectorFromString(@"actions")]) {
		long type = (long)WM_MSG(NSInteger)(a, NSSelectorFromString(@"actionType"));
		id props = [a performSelector: NSSelectorFromString(@"properties")];
		WMLog(@"action type %ld windows %@", type, [a performSelector: NSSelectorFromString(@"windowIDs")]);
		if (type == 1 || type == 2) {       /* 1: the window is made (carries its frame), 2: properties changed */
			NSString *u = [props valueForKey: @"windowIdentifier"]; NSNumber *cg = [props valueForKey: @"cgWindowID"];
			if (u) {
				WMWindow *w = gWindows[u]; if (!w) { w = [WMWindow new]; w.uuid = u; gWindows[u] = w; }
				w.conn = self.conn; if (cg.unsignedIntValue) w.cgid = cg.unsignedIntValue;
				NSValue *fv = [props valueForKey: @"frame"]; NSRect f = NSZeroRect; if (fv) [fv getValue: &f];
				if (fv && f.size.width >= 1 && f.size.height >= 1) { BOOL moved = w.haveFrame && !NSEqualRects(w.frame, f); w.frame = f; w.haveFrame = YES; if (moved && w.tile && !w.pending) FollowDivider(w, f); }
				NSNumber *sm = [props valueForKey: @"styleMask"]; if (w.cgid && sm && (sm.unsignedLongLongValue & 8) && !(sm.unsignedLongLongValue & (1 << 14)) && !w.tagged) { w.tagged = YES; WMSkySetTilingTag(w.cgid); }        /* a resizable window supports tiling: the server says so by a tag of the window (AppKit's -_cgsWindowSaysSupportsTiling reads bit 57), it enables Fill, Center, Top, Bottom ... in Window > Move & Resize */
				WMLog(@"window %@ cg %u frame %@ tile %d", u, w.cgid, NSStringFromRect(w.frame), w.tile);
			}
		}
		if (type == 5 || type == 6) {        /* miniaturize / deminiaturize: AppKit waits for the WindowManager's answer (windowMiniaturizationResponse: / windowDeminiaturizationResponse:, a dictionary window identifier -> BOOL).
			 * The block of AppKit 26 (-[NSWMWindowCoordinator clientWindowManager:windowMiniaturizationResponse:], read in the disassembly) takes the value as "the WindowManager has done it": the windows with YES are left alone,
			 * the windows with NO are miniaturized by AppKit itself through the Dock (-[NSWindow _minimizeToDockBypassingWindowManager], CoreDockMinimizeItemsWithTitle, message 96508; more than one: +[NSWindow _minimizeAllBypassingWindowManager:]);
			 * the deminiaturize block does the same with -_deminiaturizeBypassingWindowManager.  This server does no minimize of its own (the Dock does it), so the answer is NO (YES left the window where it was, t43). */
			NSMutableDictionary *resp = [NSMutableDictionary dictionary]; NSArray *ids = [a performSelector: NSSelectorFromString(@"windowIDs")]; for (id u in ids) resp[[u description]] = @NO;
			WMLog(@"%@ %@", type == 5 ? @"miniaturize" : @"deminiaturize", ids);
			id client = self.conn.client; if (!client) { @try { client = self.conn.client = [self.conn.connection performSelector: NSSelectorFromString(@"remoteTarget")]; } @catch (id e) { } }
			SEL rs = NSSelectorFromString(type == 5 ? @"windowMiniaturizationResponse:" : @"windowDeminiaturizationResponse:");
			if (client && resp.count) @try { [client performSelector: rs withObject: resp]; } @catch (id e) { WMLog(@"minimize response: %@", e); }
		}
		id tr = [a performSelector: NSSelectorFromString(@"requestingTilingPositionActionInfo")];
		if (tr) {
			NSString *u = [tr valueForKey: @"windowID"]; int pos = (int)[[tr valueForKey: @"tilingPosition"] unsignedIntegerValue];
			WMLog(@"tiling request: window %@ position %d", u, pos);
			WMWindow *w = gWindows[u]; if (w) WMTileWindow(w, pos, NO); else WMLog(@"tiling request for an unknown window");
		}
		id cr = [a performSelector: NSSelectorFromString(@"clientResizeWindowResponseActionInfo")];
		if (cr) {
			NSString *rid = [cr valueForKey: @"requestID"];
			for (WMWindow *o in gWindows.allValues) if ([o.reqID isEqual: rid]) {
				o.pending = NO;
				if (o.haveTarget && fabs(o.frame.origin.x - o.target.origin.x) <= 3 && fabs(o.frame.origin.y - o.target.origin.y) <= 3 && fabs(o.frame.size.width - o.target.size.width) <= 3 && fabs(o.frame.size.height - o.target.size.height) <= 3) o.frame = o.target;       /* the spring ended on its target (the last announced step is a point or two off it) */
			}
			WMLog(@"client resize response %@", rid);
		}
		for (id f in [a performSelector: NSSelectorFromString(@"fences")])        /* the fence of the client's commit: nothing here waits for it */
			if ([f respondsToSelector: NSSelectorFromString(@"invalidate")]) [f performSelector: NSSelectorFromString(@"invalidate")];
	}
	/* The completion handler is the reply block of the BSXPC message.  Its signature is (NSError *): BoardServices builds the reply from the protocol's block type (@?<v@?@"NSError">), encodes the arguments the block is called
	 * with and checks their classes.  Calling it as h() (no argument) hands the encoder whatever is in the register: it takes it for an NSError, raises "Expected NSError, but received ..." and traps ("Error encoding reply block");
	 * that was the 'BoardServices traps at every reply' of the first tests.  With the right call the reply goes out like any other. */
	if (h) h(nil);
}
- (void)retrieveStagesWithReply:(void (^)(NSDictionary *, NSError *))h { WMLog(@"retrieveStagesWithReply"); if (h) h(@{ }, nil); }
- (void)performAsynchronousBridgedWindowManagementOperation:(id)op { WMLog(@"async bridged op %@", op); }
- (void)performSynchronousBridgedWindowManagementOperation:(id)op replyHandler:(void (^)(id, NSError *))h { WMLog(@"sync bridged op %@", op); if (h) h(nil, nil); }
- (void)proposeKeyWindowWithInfo:(id)i reply:(void (^)(NSString *, NSError *))h { id to = [i valueForKey: @"toWindowIdentifier"]; WMLog(@"propose key window %@", to); if (h) h(to, nil); }
- (void)proposeMainWindowWithInfo:(id)i reply:(void (^)(NSString *, NSError *))h { id to = [i valueForKey: @"toWindowIdentifier"]; WMLog(@"propose main window %@", to); if (h) h(to, nil); }
- (void)notifyClickDidEndOnDesktopBackgroundWindow:(id)i { WMLog(@"click on the desktop %@ (the desktop reveal is the WindowManager daemon's)", i); }
@end
@implementation WMConn @end

void WMServerStart(void)
{
	gWindows = [NSMutableDictionary new]; gConns = [NSMutableArray new];
	dlopen("/System/Library/PrivateFrameworks/WindowManagement.framework/WindowManagement", RTLD_NOW);
	dlopen("/System/Library/PrivateFrameworks/BoardServices.framework/BoardServices", RTLD_NOW);
	Class wmi = NSClassFromString(@"WMXPCInterface"), lis = NSClassFromString(@"BSServiceConnectionListener");
	if (!wmi || !lis) { WMLog(@"missing classes %p %p", wmi, lis); return; }
	id dom = [wmi performSelector: NSSelectorFromString(@"bsServiceDomain")], svc = [wmi performSelector: NSSelectorFromString(@"bsAppServiceIdentifier")];
	id conf = [NSClassFromString(@"BSServiceConnectionListenerConfiguration") performSelector: NSSelectorFromString(@"configurationWithDomain:service:") withObject: dom withObject: svc];
	static id listener;
	void (^hand)(id, id) = ^(id l, id c) {
		WMConn *wc = [WMConn new]; WMTarget *t = [WMTarget new]; t.conn = wc; wc.connection = c; [gConns addObject: wc]; [gConns addObject: t];        /* the connection dies with its last reference */
		void (^cfg)(id) = ^(id cfg) {
			[cfg performSelector: NSSelectorFromString(@"setInterface:") withObject: [NSClassFromString(@"WMXPCInterface") performSelector: NSSelectorFromString(@"serviceInterface")]];
			[cfg performSelector: NSSelectorFromString(@"setInterfaceTarget:") withObject: t];
			[cfg performSelector: NSSelectorFromString(@"setTargetQueue:") withObject: dispatch_get_main_queue()];
			[cfg performSelector: NSSelectorFromString(@"setInvalidationHandler:") withObject: ^{ WMLog(@"connection invalidated"); WMForgetConnection(wc); }];
		};
		[c performSelector: NSSelectorFromString(@"configureConnection:") withObject: cfg];
		[c performSelector: NSSelectorFromString(@"activate")];
		WMLog(@"connection %@", c);
	};
	listener = WM_MSG(id, id, id)(lis, NSSelectorFromString(@"listenerWithConfiguration:handler:"), conf, hand);
	[listener performSelector: NSSelectorFromString(@"activate")];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WMRect v = WMVisibleTop(); WMLog(@"visible area at start: %g,%g %gx%g", v.x, v.y, v.w, v.h); });
	WMLog(@"listening %@ (domain %@ service %@)", listener, dom, svc);
	/* the clients that started before the server connect again when the launch notification comes (WMClientWindowManager _registerForLaunchNotification) */
	NSString *nn = [wmi performSelector: NSSelectorFromString(@"machServiceLaunchNotificationName")]; int (*post)(const char *) = dlsym(RTLD_DEFAULT, "notify_post");
	if (nn && post) { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ post(nn.UTF8String); WMLog(@"posted %@", nn); }); }
}
