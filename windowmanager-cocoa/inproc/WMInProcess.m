/* In-process tiling for the Cocoa programs of pearOS (the Finder first): the same behaviour as WindowManager.app's tiling, done inside the application until the window server
 * and BoardServices can carry the Mac's own way (WMServer.m: the BSXPC server of com.apple.windowmanager.server; on the GPU VM every reply block of that service traps, see
 * docs/development/WINDOW-SNAPPING.md).  Compiled into an application with FC_EXTRA_SRC="WMInProcess.m WMTiling.c" (the Finder's build-bsd.sh), nothing else changes.
 * What it does (all the numbers are the Mac's, WMTiling.c):
 *   - -[NSWMWindowCoordinator requestTilingForWindow:tilingPosition:] (Window > Move & Resize, Fill, Center, the green button's popover: AppKit's request to WindowManager) sets the tile frame;
 *   - -[NSWindow _cgsWindowSaysSupportsTiling] (the window tag that WindowManager sets, it enables the menu items) says yes for a resizable window;
 *   - -[NSWindow performWindowDragWithEvent:] (the drag of a window by its title bar / toolbar): while it runs, the pointer in a hot zone of the screen edge shows the translucent tile preview
 *     under the window, the button going up tiles the window; a tiled window that is dragged away gets its size back.
 * Only runtime calls (no AppKit header): it builds in the Finder's FreeBSD build and on a Mac.  Own code, BSD-2-Clause. */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <unistd.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include "../WMTiling.h"

#define SEL_(s) sel_registerName(s)
typedef struct { double x, y, w, h; } WRC;          /* NSRect / CGRect: 4 doubles */
static WRC RectOf(id o, const char *sel) { WRC r; ((void (*)(WRC *, id, SEL))objc_msgSend_stret)(&r, o, SEL_(sel)); return r; }
static id Msg0(id o, const char *sel) { return ((id (*)(id, SEL))objc_msgSend)(o, SEL_(sel)); }
static long Num0(id o, const char *sel) { return ((long (*)(id, SEL))objc_msgSend)(o, SEL_(sel)); }
static void SetBool(id o, const char *sel, BOOL v) { ((void (*)(id, SEL, BOOL))objc_msgSend)(o, SEL_(sel), v); }
static int gLog;
#define LOGF(...) do { if (gLog) NSLog(@"WMInProcess: " __VA_ARGS__); } while (0)

static id MainScreen(void) { return Msg0((id)objc_getClass("NSScreen"), "mainScreen"); }
static WRC ScreenFrame(void) { return RectOf(MainScreen(), "frame"); }
/* AppKit (origin bottom left) <-> the tiling geometry (origin top left) */
static WMRect ToTop(WRC r) { WRC s = ScreenFrame(); return (WMRect){ r.x - s.x, s.y + s.h - (r.y + r.h), r.w, r.h }; }
static WRC ToAppKit(WMRect r) { WRC s = ScreenFrame(); return (WRC){ r.x + s.x, s.y + s.h - r.y - r.h, r.w, r.h }; }
static WMRect VisibleTop(void) { WRC v = RectOf(MainScreen(), "visibleFrame"); return ToTop(v); }

static void *kUntiledKey = &kUntiledKey, *kTileKey = &kTileKey;
static BOOL PrefBool(const char *key, BOOL def)
{
	CFStringRef k = CFStringCreateWithCString(NULL, key, kCFStringEncodingUTF8); CFPropertyListRef v = CFPreferencesCopyAppValue(k, CFSTR("com.apple.WindowManager")); BOOL r = def;
	if (v) { if (CFGetTypeID(v) == CFBooleanGetTypeID()) r = CFBooleanGetValue(v); CFRelease(v); } CFRelease(k); return r;
}

/* ---- the tile of a window ---- */
static void ApplyTile(id win, int pos, BOOL fromDrag)
{
	if (!win) return;
	WRC cur = RectOf(win, "frame"); NSNumber *had = objc_getAssociatedObject(win, kTileKey);
	if (pos == WM_TILE_UNTILE) {       /* Return to Previous Size */
		NSValue *u = objc_getAssociatedObject(win, kUntiledKey); if (!u || !had) return;
		WRC r; [u getValue: &r]; objc_setAssociatedObject(win, kTileKey, nil, OBJC_ASSOCIATION_RETAIN); ((void (*)(id, SEL, WRC, BOOL, BOOL))objc_msgSend)(win, SEL_("setFrame:display:animate:"), r, YES, YES); return;
	}
	WMRect out; if (!wm_tile_frame(pos, VisibleTop(), ToTop(cur), fromDrag, &out)) { LOGF(@"position %d has no single frame", pos); return; }
	if (!had && pos != WM_TILE_CENTER) objc_setAssociatedObject(win, kUntiledKey, [NSValue valueWithBytes: &cur objCType: @encode(WRC)], OBJC_ASSOCIATION_RETAIN);
	objc_setAssociatedObject(win, kTileKey, pos == WM_TILE_CENTER ? nil : @(pos), OBJC_ASSOCIATION_RETAIN);
	WRC r = ToAppKit(out); LOGF(@"tile %d: %g,%g %gx%g", pos, out.x, out.y, out.w, out.h);
	((void (*)(id, SEL, WRC, BOOL, BOOL))objc_msgSend)(win, SEL_("setFrame:display:animate:"), r, YES, YES);
}

static IMP gOrigRequest, gOrigSupports, gOrigDrag, gOrigDragCH, gOrigDragP;
@class WMDragTick; static WMDragTick *gActive;
static void RequestTiling(id self, SEL _cmd, id win, unsigned long pos) { LOGF(@"requestTilingForWindow %p position %lu", (__bridge void *)win, pos); ApplyTile(win, (int)pos, NO); }
static BOOL SupportsTiling(id self, SEL _cmd)
{
	long sm = Num0(self, "styleMask"); if ((sm & 8) && !(sm & (1 << 14))) return YES;        /* resizable and not full screen */
	return gOrigSupports ? ((BOOL (*)(id, SEL))gOrigSupports)(self, _cmd) : NO;
}

/* ---- the preview ---- */
static id gPreview; static int gZone;
static void PreviewHide(void)
{
	gZone = 0; if (!gPreview) return;
	((void (*)(id, SEL, id))objc_msgSend)(gPreview, SEL_("orderOut:"), nil);
}
static void PreviewShow(id below, WMRect tile)
{
	WRC r = ToAppKit(tile);
	if (!gPreview) {
		Class W = objc_getClass("NSWindow"), V = objc_getClass("NSView"), E = objc_getClass("NSVisualEffectView"), C = objc_getClass("NSColor");
		gPreview = ((id (*)(id, SEL, WRC, unsigned long, unsigned long, BOOL))objc_msgSend)([W alloc], SEL_("initWithContentRect:styleMask:backing:defer:"), r, 0, 2, NO);
		SetBool(gPreview, "setOpaque:", NO); SetBool(gPreview, "setHasShadow:", NO); SetBool(gPreview, "setIgnoresMouseEvents:", YES); SetBool(gPreview, "setReleasedWhenClosed:", NO);
		((void (*)(id, SEL, id))objc_msgSend)(gPreview, SEL_("setBackgroundColor:"), Msg0((id)C, "clearColor"));
		((void (*)(id, SEL, long))objc_msgSend)(gPreview, SEL_("setLevel:"), 0);
		WRC b = { 0, 0, r.w, r.h };
		id box = ((id (*)(id, SEL, WRC))objc_msgSend)([V alloc], SEL_("initWithFrame:"), b);
		id ev = ((id (*)(id, SEL, WRC))objc_msgSend)([E alloc], SEL_("initWithFrame:"), b);
		((void (*)(id, SEL, long))objc_msgSend)(ev, SEL_("setMaterial:"), 13); ((void (*)(id, SEL, long))objc_msgSend)(ev, SEL_("setBlendingMode:"), 0); ((void (*)(id, SEL, long))objc_msgSend)(ev, SEL_("setState:"), 1);
		((void (*)(id, SEL, double))objc_msgSend)(ev, SEL_("setAlphaValue:"), 0.40); ((void (*)(id, SEL, unsigned long))objc_msgSend)(ev, SEL_("setAutoresizingMask:"), 18);
		SetBool(ev, "setWantsLayer:", YES); id el = Msg0(ev, "layer"); ((void (*)(id, SEL, double))objc_msgSend)(el, SEL_("setCornerRadius:"), 26.0); SetBool(el, "setMasksToBounds:", YES);
		id ring = ((id (*)(id, SEL, WRC))objc_msgSend)([V alloc], SEL_("initWithFrame:"), b); SetBool(ring, "setWantsLayer:", YES); id rl = Msg0(ring, "layer");
		((void (*)(id, SEL, double))objc_msgSend)(rl, SEL_("setCornerRadius:"), 26.0); ((void (*)(id, SEL, double))objc_msgSend)(rl, SEL_("setBorderWidth:"), 3.0);
		CGColorRef bc = CGColorCreateGenericGray(1, 0.9), fc = CGColorCreateGenericGray(1, 0.10);
		((void (*)(id, SEL, CGColorRef))objc_msgSend)(rl, SEL_("setBorderColor:"), bc); ((void (*)(id, SEL, CGColorRef))objc_msgSend)(rl, SEL_("setBackgroundColor:"), fc);
		((void (*)(id, SEL, unsigned long))objc_msgSend)(ring, SEL_("setAutoresizingMask:"), 18); ((void (*)(id, SEL, unsigned long))objc_msgSend)(box, SEL_("setAutoresizingMask:"), 18);
		((void (*)(id, SEL, id))objc_msgSend)(box, SEL_("addSubview:"), ev); ((void (*)(id, SEL, id))objc_msgSend)(box, SEL_("addSubview:"), ring);
		((void (*)(id, SEL, id))objc_msgSend)(gPreview, SEL_("setContentView:"), box);
	}
	((void (*)(id, SEL, WRC, BOOL))objc_msgSend)(gPreview, SEL_("setFrame:display:"), r, YES);
	((void (*)(id, SEL, id))objc_msgSend)(gPreview, SEL_("orderFront:"), nil);
	((void (*)(id, SEL, long, long))objc_msgSend)(gPreview, SEL_("orderWindow:relativeTo:"), -1, Num0(below, "windowNumber"));        /* under the dragged window: its content stays sharp, as on the Mac */
}

/* ---- the drag of a window ---- */
static BOOL ButtonDown(void) { return (((unsigned long (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSEvent"), SEL_("pressedMouseButtons")) & 1) != 0; }
@interface WMDragTick : NSObject { @public id win; NSTimer *timer; BOOL edge, top, untiled; NSPoint p0; WRC f0; int polls; }
- (void)tick:(NSTimer *)t;
- (void)poll:(NSTimer *)t;
- (void)finish;
@end
@implementation WMDragTick
- (void)tick:(NSTimer *)t
{
	NSPoint m = ((NSPoint (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSEvent"), SEL_("mouseLocation")); WRC s = ScreenFrame();
	NSPoint p = NSMakePoint(m.x - s.x, s.y + s.h - m.y);
	NSNumber *tiled = objc_getAssociatedObject(win, kTileKey);
	if (tiled && !untiled && (fabs(p.x - p0.x) > 4 || fabs(p.y - p0.y) > 4)) {       /* a tiled window taken away gets its old size back */
		untiled = YES; NSValue *u = objc_getAssociatedObject(win, kUntiledKey); objc_setAssociatedObject(win, kTileKey, nil, OBJC_ASSOCIATION_RETAIN);
		if (u) { WRC o; [u getValue: &o]; WRC cur = RectOf(win, "frame"); WRC r = { cur.x, cur.y + cur.h - o.h, o.w, o.h }; ((void (*)(id, SEL, WRC, BOOL))objc_msgSend)(win, SEL_("setFrame:display:"), r, YES); LOGF(@"untiled to %gx%g", o.w, o.h); }
	}
	WMRect sc = { 0, 0, s.w, s.h }; int z = wm_hotzone(p.x, p.y, sc, edge, top);
	if (z != gZone) {
		gZone = z; if (!z) { PreviewHide(); return; }
		WMRect out; if (wm_tile_frame(z, VisibleTop(), ToTop(RectOf(win, "frame")), 1, &out)) { LOGF(@"hot zone %d", z); PreviewShow(win, out); } else gZone = 0;
	}
}
- (void)poll:(NSTimer *)t { if (!ButtonDown() && ++polls > 3) { [self finish]; return; } if (ButtonDown()) polls = 0; [self tick: t]; }
@end
/* AppKit 26 drags a window by asking the window server (SLSPackagesDragWindowRelativeToMouse: the server moves the window with the pointer until the button goes up): -[NSWindow _dragWindowRelativeToMouseDown:options:]
 * (and the same with a completion handler) return at once.  So the watch is a timer that runs until the left button is up (the zone under the pointer is the tile) */
@interface WMDragTick (End) - (void)finish; @end
@implementation WMDragTick (End)
- (void)finish
{
	[timer invalidate]; int z = gZone; PreviewHide();
	LOGF(@"window drag ends in zone %d", z);
	if (z) ApplyTile(win, z, YES);
	gActive = nil;
}
@end
static void BeginWatch(id self)
{
	if (gActive) return;
	WMDragTick *d = [WMDragTick new]; d->win = self; d->edge = PrefBool("EnableTilingByEdgeDrag", YES); d->top = PrefBool("EnableTopTilingByEdgeDrag", YES);
	NSPoint m = ((NSPoint (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSEvent"), SEL_("mouseLocation")); WRC s = ScreenFrame(); d->p0 = NSMakePoint(m.x - s.x, s.y + s.h - m.y);
	gActive = d; d->polls = 0;
	d->timer = [NSTimer timerWithTimeInterval: 0.03 target: d selector: @selector(poll:) userInfo: nil repeats: YES];
	for (NSString *mode in @[ NSDefaultRunLoopMode, @"NSEventTrackingRunLoopMode", @"NSModalPanelRunLoopMode" ]) [[NSRunLoop currentRunLoop] addTimer: d->timer forMode: mode];
	LOGF(@"window drag begins");
}
static void DragRelative(id self, SEL _cmd, id event, unsigned long opt) { BeginWatch(self); ((void (*)(id, SEL, id, unsigned long))gOrigDrag)(self, _cmd, event, opt); }
static void DragRelativeCH(id self, SEL _cmd, id event, unsigned long opt, id ch) { BeginWatch(self); ((void (*)(id, SEL, id, unsigned long, id))gOrigDragCH)(self, _cmd, event, opt, ch); }
static void PerformWindowDrag(id self, SEL _cmd, id event) { BeginWatch(self); ((void (*)(id, SEL, id))gOrigDragP)(self, _cmd, event); }

__attribute__((constructor)) static void WMInProcessInstall(void)
{
	gLog = getenv("WM_LOG") != NULL || access("/tmp/wm-inproc-log", F_OK) == 0;
	Class coord = objc_getClass("NSWMWindowCoordinator"), win = objc_getClass("NSWindow");
	if (coord) { Method m = class_getInstanceMethod(coord, SEL_("requestTilingForWindow:tilingPosition:")); if (m) { gOrigRequest = method_setImplementation(m, (IMP)RequestTiling); LOGF(@"requestTiling hooked"); } }
	if (win) {
		Method m = class_getInstanceMethod(win, SEL_("_cgsWindowSaysSupportsTiling")); if (m) { gOrigSupports = method_setImplementation(m, (IMP)SupportsTiling); LOGF(@"supportsTiling hooked"); }
		m = class_getInstanceMethod(win, SEL_("_dragWindowRelativeToMouseDown:options:")); if (m) { gOrigDrag = method_setImplementation(m, (IMP)DragRelative); LOGF(@"_dragWindowRelativeToMouseDown:options: hooked"); }
		m = class_getInstanceMethod(win, SEL_("_dragWindowRelativeToMouseDown:options:completionHandler:")); if (m) { gOrigDragCH = method_setImplementation(m, (IMP)DragRelativeCH); LOGF(@"..completionHandler: hooked"); }
		m = class_getInstanceMethod(win, SEL_("performWindowDragWithEvent:")); if (m) { gOrigDragP = method_setImplementation(m, (IMP)PerformWindowDrag); LOGF(@"performWindowDragWithEvent: hooked"); }
	}
}
