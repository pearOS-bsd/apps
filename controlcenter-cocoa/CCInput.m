#import <objc/message.h>
#import "CCInput.h"
#import "CCGallery.h"
#import "CCExtras.h"
#import "CCNotificationMenu.h"
#import <ApplicationServices/ApplicationServices.h>
#include <fcntl.h>
#include <unistd.h>
@implementation CCInput
{ CCPanel *panel; CCStatusBar *bar; CGRect item; CFMachPortRef tap; BOOL swallowUp, clockDown; NSXPCConnection *nc; }
/* the clock opens Notification Center: the press and the release go to it, as the real ControlCenter sends them */
- (void)notificationCenterMouse:(BOOL)down
{
	if (!nc) {
		nc = [[NSXPCConnection alloc] initWithMachServiceName: CCNotificationMenuService options: 0]; nc.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol: @protocol(NCNotificationCenterMenu)];
		__weak CCInput *me = self; void (^lost)(void) = ^{ CCInput *s = me; if (s) s->nc = nil; }; nc.invalidationHandler = lost; nc.interruptionHandler = lost; [nc resume];
	}
	id<NCNotificationCenterMenu> menu = [nc remoteObjectProxyWithErrorHandler: ^(NSError *e) { NSLog(@"cc: Notification Center does not answer: %@", e); }];
	if (down) [menu ncMenuMouseDown]; else [menu ncMenuMouseUp];
}
/* The tap's source is on the main run loop: the callback runs on the main thread and acts at once.  (It used to hand the work to the main queue; on pearOS that
 * queue was drained only when the next event reached the program, so the panel opened late, on the next move over the menus, and the next click closed it.) */
static CGEventRef onEvent(CGEventTapProxy proxy, CGEventType type, CGEventRef ev, void *ref)
{
	CCInput *self = (__bridge CCInput *)ref; CCPanel *panel = self->panel;
	if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput) { CGEventTapEnable(self->tap, true); return ev; }
	CGPoint p = CGEventGetLocation(ev);
	if (getenv("CC_TRACE")) { static int n; if (n < 40) { n++; int fd = open("/Users/alex/cc-ev.txt", O_WRONLY | O_CREAT | O_APPEND, 0644); if (fd >= 0) { CGRect cf = [self->bar controlItemFrame]; dprintf(fd, "event type %d at %.0f,%.0f (control item %.0f,%.0f %.0fx%.0f)\n", (int)type, p.x, p.y, cf.origin.x, cf.origin.y, cf.size.width, cf.size.height); close(fd); } } }
	if (type == kCGEventLeftMouseDown) {
		CCKind ek; CGFloat mid; if (self->bar && [[self->bar extras] kindAtPoint: p kind: &ek midX: &mid]) { self->swallowUp = YES; { [panel toggleExtra: ek atX: mid];  } return NULL; }
		CGRect wf = [self->bar wifiItemFrame];
		if (CGRectContainsPoint(wf, p)) { self->swallowUp = YES; [panel toggleExtra: CCWifi atX: CGRectGetMidX(wf)]; return NULL; }
		if (CGRectContainsPoint([self->bar clockItemFrame], p)) { self->swallowUp = YES; self->clockDown = YES; if (panel.visible) [panel hide]; [self notificationCenterMouse: YES]; return NULL; }
		if (CGRectContainsPoint([self->bar controlItemFrame], p)) {	/* asked now: AppKit moves the item when other applications' items come or go */ self->swallowUp = YES; { [panel toggle];  } return NULL; }
		if (panel.visible && [panel containsScreenPoint: p]) { self->swallowUp = YES; { [panel mouseDown: p];  } return NULL; }
		if (panel.visible && !panel.editing) { [panel hide];  }
	} else if (type == kCGEventMouseMoved) {
		if (panel.visible) { [panel hoverAt: p];  }
	} else if (type == kCGEventLeftMouseDragged && self->swallowUp) {
		{ [panel mouseDragged: p];  } return NULL;
	} else if (type == kCGEventLeftMouseUp && self->swallowUp) {
		self->swallowUp = NO; if (self->clockDown) { self->clockDown = NO; [self notificationCenterMouse: NO]; } else [panel mouseUp: p];
		return NULL;
	} else if (type == kCGEventScrollWheel && panel.editing && [panel containsScreenPoint: p]) {
		double dy = CGEventGetDoubleValueField(ev, kCGScrollWheelEventPointDeltaAxis1); { [panel scrollGallery: dy];  } return NULL;
	} else if (type == kCGEventKeyDown && panel.visible && !panel.editing) {
		if (CGEventGetIntegerValueField(ev, kCGKeyboardEventKeycode) == 53) { [panel hide]; return NULL; }       /* Escape closes the panel */
	} else if (type == kCGEventKeyDown && panel.editing) {
		UniChar ch[8]; UniCharCount n = 0; CGEventKeyboardGetUnicodeString(ev, 8, &n, ch); int key = (int)CGEventGetIntegerValueField(ev, kCGKeyboardEventKeycode);
		NSString *s = key == 51 ? @"\b" : (n ? [NSString stringWithCharacters: ch length: n] : nil);
		if (key == 53) { { [panel setEditing: NO];  } return NULL; }              /* Escape = Done */
		if (s && (key == 51 || [s characterAtIndex: 0] >= 32)) { { [panel typeInGallery: s];  } return NULL; }
	}
	return ev;
}
- (instancetype)initWithPanel:(CCPanel *)p controlItemFrame:(CGRect)f statusBar:(CCStatusBar *)b
{
	if (!(self = [super init])) return nil;
	panel = p; item = f; bar = b;
	if (getenv("CC_TRACE")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ int fd = open("/Users/alex/cc-ev.txt", O_WRONLY | O_CREAT | O_APPEND, 0644); if (fd < 0) return; for (id sc in [NSClassFromString(@"NSScreen") valueForKey: @"screens"]) dprintf(fd, "screen %s\n", [NSStringFromRect([[sc valueForKey: @"frame"] rectValue]) UTF8String]); extern uint32_t CGMainDisplayID(void); extern CGRect CGDisplayBounds(uint32_t); CGRect db = CGDisplayBounds(CGMainDisplayID()); dprintf(fd, "main display %u %.0fx%.0f\n", CGMainDisplayID(), db.size.width, db.size.height); { Class dc = NSClassFromString(@"NSCGSDisplayConfiguration"); dprintf(fd, "displaysWillChange %d\n", dc ? (int)((BOOL (*)(id, SEL))objc_msgSend)(dc, sel_registerName("displaysWillChange")) : -1); } close(fd); });
	if (getenv("CC_TRACE")) ((id (*)(id, SEL, unsigned long long, id))objc_msgSend)(NSClassFromString(@"NSEvent"), sel_registerName("addLocalMonitorForEventsMatchingMask:handler:"), 1ull << 13, ^id(id e) {	/* debug: the AppKit-defined events that reach this program (window moved = subtype 4) */
		int fd = open("/Users/alex/cc-ev.txt", O_WRONLY | O_CREAT | O_APPEND, 0644); if (fd >= 0) { id w = [e valueForKey: @"window"]; dprintf(fd, "appkit-defined subtype %d window %ld frame %s\n", (int)[[e valueForKey: @"subtype"] intValue], (long)[[e valueForKey: @"windowNumber"] longValue], w ? [NSStringFromRect([[w valueForKey: @"frame"] rectValue]) UTF8String] : "-"); { extern int CGSMainConnectionID(void); extern int CGSGetWindowBounds(int, uint32_t, CGRect *); CGRect b = CGRectZero; int er = CGSGetWindowBounds(CGSMainConnectionID(), (uint32_t)[[e valueForKey: @"windowNumber"] longValue], &b); dprintf(fd, "  CGSGetWindowBounds -> %d %.0f,%.0f %.0fx%.0f\n", er, b.origin.x, b.origin.y, b.size.width, b.size.height); } if (w) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 300 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ int fd2 = open("/Users/alex/cc-ev.txt", O_WRONLY | O_APPEND); if (fd2 >= 0) { dprintf(fd2, "  later: window %ld frame %s\n", (long)[[w valueForKey: @"windowNumber"] longValue], [NSStringFromRect([[w valueForKey: @"frame"] rectValue]) UTF8String]); close(fd2); } }); close(fd); }
		return e; });     /* CC_LISTEN_ONLY=1 (pearOS: WindowServer serves listen-only taps; the events that the panel uses are then not swallowed) */
	CGEventMask m = (getenv("CC_NO_HOVER") ? 0 : CGEventMaskBit(kCGEventMouseMoved)) | CGEventMaskBit(kCGEventLeftMouseDown) | CGEventMaskBit(kCGEventLeftMouseUp) | CGEventMaskBit(kCGEventLeftMouseDragged) | CGEventMaskBit(kCGEventScrollWheel) | CGEventMaskBit(kCGEventKeyDown);
	tap = CGEventTapCreate(kCGSessionEventTap, kCGHeadInsertEventTap, getenv("CC_LISTEN_ONLY") ? kCGEventTapOptionListenOnly : kCGEventTapOptionDefault, m, onEvent, (__bridge void *)self);
	if (getenv("CC_TRACE")) { int fd = open("/Users/alex/cc-tap.txt", O_WRONLY | O_CREAT | O_TRUNC, 0644); if (fd >= 0) { dprintf(fd, "tap=%p\n", (void *)tap); close(fd); } }       /* not AXIsProcessTrusted / CGPreflight...: those ask tccd through the bridge and the main thread could wait for ever */
	if (!tap) { NSLog(@"cc: no event tap (AXIsProcessTrusted %d, listen %d, post %d)", AXIsProcessTrusted(), CGPreflightListenEventAccess(), CGPreflightPostEventAccess()); return self; }
	CFRunLoopSourceRef src = CFMachPortCreateRunLoopSource(NULL, tap, 0); CFRunLoopAddSource(CFRunLoopGetMain(), src, kCFRunLoopCommonModes); CFRelease(src); CGEventTapEnable(tap, true);
	return self;
}
@end
