/* Tiling by dragging a window to the edge of the screen (macOS 15 / 26: com.apple.WindowManager EnableTilingByEdgeDrag, EnableTopTilingByEdgeDrag).  The Mac's WindowManager learns of a window drag from the
 * window server (its CoreDrag listener); the window server of pearOS does not tell, so this watches the pointer, the left button and the windows (a window that follows the pointer is the one being dragged),
 * every 30 ms.  While the pointer is in a hot zone (WMTiling.c: the very edge pixel of the screen; a side edge = half, the top 48 points of it = the quarter, the top edge = fill) a translucent tile
 * preview shows the frame the window gets; the button going up asks the window's client for that frame (WMServer.m).  A tiled window that is dragged away gets the size it had back.  Own code, BSD-2-Clause. */
#import "WMPrefix.h"
#ifndef FC_OPEN_HEADERS
#include <ApplicationServices/ApplicationServices.h>
#endif

typedef struct WMWindowOpaque WMWindowOpaque;
@class WMWindow;
extern WMRect WMVisibleTop(void);
extern void WMTileWindow(WMWindow *w, int pos, BOOL fromDrag);
extern WMWindow *WMWindowForCGID(uint32_t cgid);
extern WMWindow *WMWindowForBox(WMRect box);
extern int WMWindowFramesSnapshot(__unsafe_unretained WMWindow **ws, WMRect *fr, int max, double px, double py);
extern WMRect WMWindowRect(WMWindow *w);
extern uint32_t WMWindowCGID(WMWindow *w);
extern int WMWindowTile(WMWindow *w);
extern void WMWindowUntiled(WMWindow *w);
extern NSRect WMWindowUntiledFrame(WMWindow *w);
extern NSRect WMWindowFrame(WMWindow *w);
extern void WMWindowResizeToUntiledSize(WMWindow *w, NSPoint grab, double share);

static NSWindow *gPreview; static int gPreviewPos, gProbe;
static BOOL PrefBool(NSString *key, BOOL def)
{
	CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)key, CFSTR("com.apple.WindowManager"));
	if (getenv("WM_FORCE_EDGE")) return YES;        /* tests on a Mac, where the real WindowManager is switched off by the preference */
	BOOL r = def; if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) r = CFBooleanGetValue(v); CFRelease(v); } return r;
}
static NSRect AppKitRect(WMRect r) { NSRect f = [[NSScreen mainScreen] frame]; return NSMakeRect(r.x + f.origin.x, f.origin.y + f.size.height - r.y - r.h, r.w, r.h); }

/* the preview window is made at start (WMEdgeDragStart) and not when the pointer first reaches an edge: the first one took 3 s to make and 1 s to order in on the VM, so the tile preview of the first drag after a
 * start came after the button went up (e2e s36: the preview was not on the picture taken with the button down) */
static void EnsurePreview(NSRect r)
{
	if (gPreview) return;
		gPreview = [[NSWindow alloc] initWithContentRect: r styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
		gPreview.opaque = NO; gPreview.backgroundColor = [NSColor clearColor]; gPreview.hasShadow = NO; gPreview.ignoresMouseEvents = YES; gPreview.releasedWhenClosed = NO; gPreview.level = NSNormalWindowLevel;        /* the dragged window's level: ordered right under it */
		NSVisualEffectView *ev = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, r.size.width, r.size.height)];
		ev.material = NSVisualEffectMaterialHUDWindow; ev.alphaValue = 0.40; ev.blendingMode = NSVisualEffectBlendingModeBehindWindow; ev.state = NSVisualEffectStateActive; ev.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
		ev.wantsLayer = YES; ev.layer.cornerRadius = 26; ev.layer.masksToBounds = YES;
		NSView *box = [[NSView alloc] initWithFrame: ev.frame]; ev.frame = box.bounds; [box addSubview: ev];
		NSView *ring = [[NSView alloc] initWithFrame: box.bounds]; ring.wantsLayer = YES; ring.layer.cornerRadius = 26; ring.layer.borderWidth = 3;        /* the outline over the frosted fill */
		ring.layer.borderColor = CGColorCreateGenericGray(1, 0.9); ring.layer.backgroundColor = CGColorCreateGenericGray(1, 0.10);
		box.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; ring.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [box addSubview: ring];
		gPreview.contentView = box; gPreview.alphaValue = 0;
}
/* the tile preview of the Mac: a rounded rectangle (radius 26) with a 3 point white outline (about 90 % white) over a lightly frosted fill, at the frame of the tile */
static void ShowPreview(int pos, WMRect frame, uint32_t below)
{
	if (!pos) { if (gPreview && [gPreview isVisible]) { [NSAnimationContext runAnimationGroup: ^(NSAnimationContext *c) { c.duration = 0.15; [[gPreview animator] setAlphaValue: 0]; } completionHandler: ^{ if (gPreviewPos == 0) [gPreview orderOut: nil]; }]; } gPreviewPos = 0; return; }
	NSRect r = AppKitRect(frame);
	EnsurePreview(r);
	BOOL was = gPreviewPos != 0; gPreviewPos = pos;
	WMLog(@"preview: zone %d frame %@ (window %ld, was shown %d, below %u)", pos, NSStringFromRect(r), [[gPreview valueForKey: @"windowNumber"] longValue], (int)was, below);
	if (was) { [NSAnimationContext runAnimationGroup: ^(NSAnimationContext *c) { c.duration = 0.2; [[gPreview animator] setFrame: r display: YES]; } completionHandler: nil]; }
	else { [gPreview setFrame: r display: YES]; [gPreview orderFront: nil]; if (below) [gPreview orderWindow: NSWindowBelow relativeTo: (NSInteger)below]; WMLog(@"preview: ordered, visible %d, window number %ld", (int)[gPreview isVisible], [[gPreview valueForKey: @"windowNumber"] longValue]);        /* under the dragged window (the Mac's preview is behind it: its content stays sharp) */ [NSAnimationContext runAnimationGroup: ^(NSAnimationContext *c) { c.duration = 0.15; [[gPreview animator] setAlphaValue: 1]; } completionHandler: nil]; }
}

@interface WMDragWatch : NSObject { @public NSTimer *timer; }
@end
@implementation WMDragWatch
{
	BOOL down, dragging; NSPoint p0; uint32_t cand[256]; WMRect candBox[256]; int ncand;
	WMWindow *win; uint32_t wid; WMRect box0; int zone; BOOL edge, top;
	__unsafe_unretained WMWindow *snapW[64]; WMRect snapR[64]; int nsnap;          /* the frames the clients had when the button went down */
}
- (NSPoint)pointer { NSPoint m = [NSEvent mouseLocation]; NSRect f = [[NSScreen mainScreen] frame]; return NSMakePoint(m.x - f.origin.x, f.origin.y + f.size.height - m.y); }
- (void)tick:(NSTimer *)t
{
	BOOL b = CGEventSourceButtonState(kCGEventSourceStateCombinedSessionState, kCGMouseButtonLeft); NSPoint p = [self pointer];
	static BOOL lastb; if (b != lastb) { lastb = b; WMLog(@"button %d at %g,%g", (int)b, p.x, p.y); }
	if (b && !down) {       /* the button went down: remember the windows (level 0 .. 8, not as big as the screen) */
		down = YES; dragging = NO; p0 = p; win = nil; zone = 0; ncand = 0; WMRect sc = { 0, 0, [[NSScreen mainScreen] frame].size.width, [[NSScreen mainScreen] frame].size.height };
		uint32_t ids[256]; int n = WMSkyWindows(ids, 256);
		for (int i = 0; i < n && ncand < 256; i++) {          /* the windows under the pointer (a window drag starts in a window) that are not the whole screen */
			int lv = WMSkyLevel(ids[i]); WMRect r;
			if (lv < 0 || lv > 3 || !WMSkyBounds(ids[i], &r) || r.w < 120 || r.h < 60 || (r.w >= sc.w && r.h >= sc.h)) continue;
			if (p.x < r.x || p.x >= r.x + r.w || p.y < r.y || p.y >= r.y + r.h) continue;
			cand[ncand] = ids[i]; candBox[ncand++] = r;
		}
		WMLog(@"button down: %d candidate windows of %d", ncand, n);
		for (int i = 0; i < ncand; i++) WMLog(@"  candidate %u at %g,%g %gx%g level %d owner %d%@", cand[i], candBox[i].x, candBox[i].y, candBox[i].w, candBox[i].h, WMSkyLevel(cand[i]), WMSkyOwner(cand[i]), WMWindowForCGID(cand[i]) ? @" (known to the server)" : @"");
		nsnap = WMWindowFramesSnapshot(snapW, snapR, 64, p.x, p.y); gProbe = 0;
		edge = PrefBool(@"EnableTilingByEdgeDrag", YES); top = PrefBool(@"EnableTopTilingByEdgeDrag", YES);
		return;
	}
	if (!b && down) { [self finish]; return; }
	if (!down) return;
	if (!dragging) {
		double dx = p.x - p0.x, dy = p.y - p0.y; if (fabs(dx) < 4 && fabs(dy) < 4) return;
		if (gProbe++ < 12) for (int i = 0; i < ncand; i++) { WMRect r; BOOL ok = WMSkyBounds(cand[i], &r); WMLog(@"drag probe: pointer %+g %+g, window %u moved %+g %+g (%d) from y %g, press y %g", dx, dy, cand[i], r.x - candBox[i].x, r.y - candBox[i].y, ok, candBox[i].y, p0.y); }
		/* the window that is dragged is the one whose origin moved while its size stayed (the window server drags it with the pointer: SLSPackagesDragWindowRelativeToMouse, it keeps the grab point under the
		 * pointer, but it starts a moment after the pointer and the two are read a moment apart, so the distance is not compared with the pointer's).  An AppKit window is two windows of the window server: the
		 * one the server knows (WMWindowForCGID) is preferred.  The press must be inside the window's box (the candidates) but no longer in its top 60 points: the window server's box of an AppKit window is not the window one sees (t41: the client window 125 was listed at y 0, the picture window 126 at y 64) */
		for (int i = 0; i < ncand; i++) {
			WMRect r; if (!WMSkyBounds(cand[i], &r)) continue;
			double mx = r.x - candBox[i].x, my = r.y - candBox[i].y;
			if ((fabs(mx) + fabs(my)) < 3 || fabs(r.w - candBox[i].w) > 1 || fabs(r.h - candBox[i].h) > 1) continue;
			WMWindow *k = WMWindowForCGID(cand[i]);
			if (dragging && (win || !k)) continue;
			wid = cand[i]; box0 = candBox[i]; win = k; dragging = YES;
		}
		if (!dragging) {        /* the frames the clients announce: the window that was under the press and whose origin moved with its size kept is the dragged one (see WMServer.m WMWindowFramesSnapshot) */
			for (int i = 0; i < nsnap; i++) {
				WMRect f = snapR[i], r = WMWindowRect(snapW[i]);
				if (p0.x < f.x || p0.x >= f.x + f.w || p0.y < f.y || p0.y >= f.y + f.h) continue;
				if ((fabs(r.x - f.x) + fabs(r.y - f.y)) < 3 || fabs(r.w - f.w) > 1 || fabs(r.h - f.h) > 1) continue;
				win = snapW[i]; wid = WMWindowCGID(win); box0 = f; dragging = YES; WMLog(@"drag found by the announced frames: %u moved %+g %+g", wid, r.x - f.x, r.y - f.y); break;
			}
		}
		if (dragging && !win) win = WMWindowForBox(box0);        /* the window server's window is not the number the client announced: the client's window of that box */
		if (dragging) {
			WMLog(@"drag of window %u (%@)", wid, win ? @"known to the server" : @"not known to the server");
			if (win && WMWindowTile(win)) { WMWindowUntiled(win); WMWindowResizeToUntiledSize(win, p0, (p0.x - box0.x) / MAX(1, box0.w)); }
		}
		if (!dragging) return;
	}
	NSRect sf = [[NSScreen mainScreen] frame]; WMRect sc = { 0, 0, sf.size.width, sf.size.height };
	int z = wm_hotzone(p.x, p.y, sc, edge, top);
	{ static int cnt; if (WMLogging && cnt++ % 8 == 0) WMLog(@"drag pointer %g,%g -> zone %d (edge %d top %d, screen %gx%g)", p.x, p.y, z, (int)edge, (int)top, sc.w, sc.h); }
	if (z != zone) {
		zone = z; WMRect v = WMVisibleTop(), out = { 0 };
		if (z) { WMRect cur = { box0.x, box0.y, box0.w, box0.h }; wm_tile_frame(z, v, cur, 1, &out); WMLog(@"hot zone %d -> %g,%g %gx%g", z, out.x, out.y, out.w, out.h); }
		ShowPreview(z, out, wid);
	}
}
- (void)finish
{
	down = NO; ShowPreview(0, (WMRect){ 0 }, 0);
	WMLog(@"button up: dragging %d zone %d window %u (%@)", (int)dragging, zone, wid, win ? @"known" : @"unknown");
	if (dragging && zone) { WMLog(@"drop in zone %d", zone); if (win) WMTileWindow(win, zone, YES); else WMLog(@"window %u has no WindowManager client: not tiled", wid); }
	dragging = NO; zone = 0;
}
@end

void WMEdgeDragStart(void)
{
	static WMDragWatch *w; w = [WMDragWatch new];
	w->timer = [NSTimer timerWithTimeInterval: 0.03 target: w selector: @selector(tick:) userInfo: nil repeats: YES];
	for (NSString *m in @[ NSDefaultRunLoopMode, NSEventTrackingRunLoopMode, NSModalPanelRunLoopMode ]) [[NSRunLoop currentRunLoop] addTimer: w->timer forMode: m];
	WMLog(@"edge drag watch started");
	/* a first preview that is already made and has been ordered in once (invisible, too small to take the keyboard) */
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		EnsurePreview(NSMakeRect(0, 0, 80, 40)); [gPreview setFrame: NSMakeRect(0, 0, 80, 40) display: YES]; [gPreview orderFront: nil];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (gPreviewPos == 0) [gPreview orderOut: nil]; WMLog(@"preview window made"); });
	});
}
