#import "CCModuleWindow.h"
#import "../dock-cocoa/DockWindow.h"
#import <objc/message.h>
#include <dlfcn.h>

#define MSG(ret, ...) ((ret (*)(__VA_ARGS__))objc_msgSend)

static BOOL loadAppKit(void)
{
	static int ok = -1;
	if (ok < 0) {
		if (!NSClassFromString(@"NSApplication")) dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY | RTLD_GLOBAL);
		ok = NSClassFromString(@"NSApplication") && NSClassFromString(@"NSWindow") && NSClassFromString(@"NSGlassEffectView");
	}
	return ok;
}

@implementation CCModuleWindow
{ id window, glassContainer, hostView; CGSize size; CGRect topLeftFrame; int level; }

+ (BOOL)available { return !getenv("CC_SLS_PANEL") && loadAppKit(); }

+ (void)startApplication
{
	if (![self available]) return;
	id app = MSG(id, Class, SEL)(NSClassFromString(@"NSApplication"), sel_registerName("sharedApplication"));
	MSG(BOOL, id, SEL, long)(app, sel_registerName("setActivationPolicy:"), 1 /* NSApplicationActivationPolicyAccessory */);
}

+ (void)runApplication
{
	id app = MSG(id, Class, SEL)(NSClassFromString(@"NSApplication"), sel_registerName("sharedApplication"));
	MSG(void, id, SEL)(app, sel_registerName("run"));
}

- (instancetype)initWithFrame:(CGRect)frame level:(int)level
{
	if (!(self = [super init]) || ![CCModuleWindow available]) return nil;
	size = frame.size; topLeftFrame = frame; self->level = level;
	CGFloat screenH = [DockWindow mainDisplayBounds].size.height;
	CGRect content = CGRectMake(frame.origin.x, screenH - frame.origin.y - frame.size.height, frame.size.width, frame.size.height);
	window = MSG(id, id, SEL, CGRect, unsigned long, unsigned long, BOOL)([NSClassFromString(@"NSWindow") alloc], sel_registerName("initWithContentRect:styleMask:backing:defer:"),
		content, 0 /* borderless */, 2 /* buffered */, NO);
	if (!window) return nil;
	MSG(void, id, SEL, BOOL)(window, sel_registerName("setReleasedWhenClosed:"), NO);
	MSG(void, id, SEL, BOOL)(window, sel_registerName("setOpaque:"), NO);
	MSG(void, id, SEL, BOOL)(window, sel_registerName("setHasShadow:"), NO);
	MSG(void, id, SEL, BOOL)(window, sel_registerName("setIgnoresMouseEvents:"), YES);           /* the clicks come through the event tap (CCInput) */
	MSG(void, id, SEL, long)(window, sel_registerName("setAnimationBehavior:"), 2 /* none */);
	MSG(void, id, SEL, long)(window, sel_registerName("setLevel:"), level);
	MSG(void, id, SEL, unsigned long)(window, sel_registerName("setCollectionBehavior:"), (1 << 0) | (1 << 4) | (1 << 6) | (1 << 8));      /* all spaces, stationary, out of the cycle, full-screen auxiliary */
	id clear = MSG(id, Class, SEL)(NSClassFromString(@"NSColor"), sel_registerName("clearColor"));
	MSG(void, id, SEL, id)(window, sel_registerName("setBackgroundColor:"), clear);
	CGRect b = CGRectMake(0, 0, size.width, size.height);
	Class View = NSClassFromString(@"NSView");
	id root = MSG(id, id, SEL, CGRect)([View alloc], sel_registerName("initWithFrame:"), b);
	MSG(void, id, SEL, BOOL)(root, sel_registerName("setWantsLayer:"), YES);
	glassContainer = MSG(id, id, SEL, CGRect)([View alloc], sel_registerName("initWithFrame:"), b);
	MSG(void, id, SEL, BOOL)(glassContainer, sel_registerName("setWantsLayer:"), YES);
	MSG(void, id, SEL, id)(root, sel_registerName("addSubview:"), glassContainer);
	MSG(void, id, SEL, id)(window, sel_registerName("setContentView:"), root);
	_windowID = (uint32_t)MSG(long, id, SEL)(window, sel_registerName("windowNumber"));
	return self;
}

- (void)setRootLayer:(CALayer *)layer
{
	if (!window) return;
	if (hostView) MSG(void, id, SEL)(hostView, sel_registerName("removeFromSuperview"));
	id root = MSG(id, id, SEL)(window, sel_registerName("contentView"));
	hostView = MSG(id, id, SEL, CGRect)([NSClassFromString(@"NSView") alloc], sel_registerName("initWithFrame:"), CGRectMake(0, 0, size.width, size.height));
	MSG(void, id, SEL, id)(hostView, sel_registerName("setLayer:"), layer);                     /* a layer-hosting view: the layer tree stays this program's */
	MSG(void, id, SEL, BOOL)(hostView, sel_registerName("setWantsLayer:"), YES);
	MSG(void, id, SEL, id)(root, sel_registerName("addSubview:"), hostView);                   /* above the glass */
	[CATransaction flush];
}

- (id)addGlassWithFrame:(CGRect)frame cornerRadius:(CGFloat)radius
{
	if (!glassContainer) return nil;
	id g = MSG(id, id, SEL, CGRect)([NSClassFromString(@"NSGlassEffectView") alloc], sel_registerName("initWithFrame:"), frame);
	if (!g) return nil;
	MSG(void, id, SEL, CGFloat)(g, sel_registerName("setCornerRadius:"), radius);
	/* the system's Control Center glass: SwiftUI's Material._GlassVariant.controlCenter (what the real panel uses) is NSGlassEffectView._variant 9:
	   the only variant whose glassBackground has the real panel's refraction at both sizes measured (304 x 496: inner -80, opacity 0.1525;
	   94 x 24: inner -60 / 7.5, opacity 0.1525), Solarium/docs/CONTROLCENTER-GLASS.md.  CC_GLASS_VARIANT overrides it for comparisons. */
	long variant = getenv("CC_GLASS_VARIANT") ? atol(getenv("CC_GLASS_VARIANT")) : 9;
	if (variant >= 0 && MSG(BOOL, id, SEL, SEL)(g, sel_registerName("respondsToSelector:"), sel_registerName("set_variant:"))) MSG(void, id, SEL, long)(g, sel_registerName("set_variant:"), variant);
	MSG(void, id, SEL, id)(glassContainer, sel_registerName("addSubview:"), g);
	return g;
}

/* The window server learns the frame, level and order of the window from the same transaction operations AppKit's windows use (move, shape,
   level, order: SLSTransaction*).  On a Mac AppKit sends them as well (the same values); on pearOS this is what places the window: the path by
   which the Mac's AppKit hands the frame of a window that it orders in is not decoded by WindowServer yet (SkyLight/server/sls_carender.c). */
- (void)placeInWindowServer
{
	static int (*mainCid)(void); static CFTypeRef (*txCreate)(int); static int (*txMove)(CFTypeRef, uint32_t, CGPoint); static int (*txShape)(CFTypeRef, uint32_t, float, float, CFTypeRef);
	static int (*txLevel)(CFTypeRef, uint32_t, int); static int (*txOrder)(CFTypeRef, uint32_t, int, uint32_t); static int (*txCommit)(CFTypeRef, int); static int (*newRegion)(const CGRect *, CFTypeRef *);
	static int looked;
	if (!looked) {
		looked = 1;
		mainCid = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); txCreate = dlsym(RTLD_DEFAULT, "SLSTransactionCreate"); txMove = dlsym(RTLD_DEFAULT, "SLSTransactionMoveWindowWithGroup");
		txShape = dlsym(RTLD_DEFAULT, "SLSTransactionSetWindowShape"); txLevel = dlsym(RTLD_DEFAULT, "SLSTransactionSetWindowLevel"); txOrder = dlsym(RTLD_DEFAULT, "SLSTransactionOrderWindow");
		txCommit = dlsym(RTLD_DEFAULT, "SLSTransactionCommit"); newRegion = dlsym(RTLD_DEFAULT, "CGSNewRegionWithRect");
	}
	if (!mainCid || !txCreate || !txMove || !txShape || !txLevel || !txOrder || !txCommit || !newRegion || !_windowID) return;
	CFTypeRef tx = txCreate(mainCid()), region = NULL; CGRect local = CGRectMake(0, 0, size.width, size.height);
	if (!tx) return;
	newRegion(&local, &region);
	txMove(tx, _windowID, topLeftFrame.origin);
	if (region) txShape(tx, _windowID, 0, 0, region);
	txLevel(tx, _windowID, level);
	txOrder(tx, _windowID, 1 /* above */, 0);
	txCommit(tx, 1);
	if (region) CFRelease(region);
	CFRelease(tx);
}

- (void)orderIn { if (window) { MSG(void, id, SEL)(window, sel_registerName("orderFrontRegardless")); [self placeInWindowServer]; } }
- (void)close { if (window) { MSG(void, id, SEL, id)(window, sel_registerName("orderOut:"), nil); MSG(void, id, SEL)(window, sel_registerName("close")); } window = nil; }
@end

CALayer *CCGlassViewLayer(id g) { return g ? MSG(CALayer *, id, SEL)(g, sel_registerName("layer")) : nil; }
void CCGlassViewSetFrame(id g, CGRect f) { if (g) MSG(void, id, SEL, CGRect)(g, sel_registerName("setFrame:"), f); }
void CCGlassViewSetHidden(id g, BOOL h) { if (g) MSG(void, id, SEL, BOOL)(g, sel_registerName("setHidden:"), h); }
void CCGlassViewRemove(id g) { if (g) MSG(void, id, SEL)(g, sel_registerName("removeFromSuperview")); }
