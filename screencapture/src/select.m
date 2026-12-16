#ifdef OPEN_HEADERS
#import "../../finder-cocoa/compat/FCAppKit.h"
#import "../compat/SCSelectKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#import "select.h"

static int chosen, controlHeld;
static CGRect picked;
static void finish(void) {
	[NSApp stop: nil];
	/* stop: takes effect after an event: give the loop one */
	[NSApp postEvent: [NSEvent otherEventWithType: NSEventTypeApplicationDefined location: NSMakePoint(0, 0) modifierFlags: 0 timestamp: 0 windowNumber: 0 context: nil subtype: 0 data1: 0 data2: 0] atStart: YES];
}

@interface SCSelectView : NSView
@end
@implementation SCSelectView { NSPoint from, to; BOOL dragging; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSRect)selection { return NSMakeRect(MIN(from.x, to.x), MIN(from.y, to.y), fabs(to.x - from.x), fabs(to.y - from.y)); }
- (void)resetCursorRects { [self addCursorRect: self.bounds cursor: [NSCursor crosshairCursor]]; }
- (void)mouseDown:(NSEvent *)e { from = to = [self convertPoint: e.locationInWindow fromView: nil]; dragging = YES; [self setNeedsDisplay: YES]; }
- (void)mouseDragged:(NSEvent *)e { to = [self convertPoint: e.locationInWindow fromView: nil]; [self setNeedsDisplay: YES]; }
- (void)mouseUp:(NSEvent *)e {
	to = [self convertPoint: e.locationInWindow fromView: nil];
	NSRect r = [self selection]; dragging = NO;
	if (r.size.width < 1 || r.size.height < 1) { [self setNeedsDisplay: YES]; return; }
	picked = CGRectMake(floor(r.origin.x), floor(r.origin.y), ceil(r.size.width), ceil(r.size.height));
	controlHeld = (e.modifierFlags & NSEventModifierFlagControl) != 0;
	chosen = 1; finish();
}
- (void)keyDown:(NSEvent *)e { if (e.keyCode == 53) finish(); }       /* Escape */
- (void)drawRect:(NSRect)dirty {
	/* an almost clear fill: a window takes no events where it is fully transparent */
	[[NSColor colorWithWhite: 0 alpha: 0.004] setFill]; NSRectFillUsingOperation(self.bounds, NSCompositingOperationCopy);
	if (!dragging) return;
	NSRect r = [self selection];
	[[NSColor colorWithWhite: 0.5 alpha: 0.25] setFill]; NSRectFillUsingOperation(r, NSCompositingOperationCopy);
	[[NSColor whiteColor] setStroke]; NSBezierPath *p = [NSBezierPath bezierPathWithRect: NSInsetRect(r, -0.5, -0.5)]; [p stroke];
	NSString *size = [NSString stringWithFormat: @"%d\n%d", (int)ceil(r.size.width), (int)ceil(r.size.height)];
	[size drawAtPoint: NSMakePoint(to.x + 12, to.y + 8) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: [NSColor whiteColor] }];
}
@end

@interface SCSelectWindow : NSWindow
@end
@implementation SCSelectWindow
- (BOOL)canBecomeKeyWindow { return YES; }
@end

int SCSelect(CGRect *rect, int *control) {
	[NSApplication sharedApplication];
	[NSApp setActivationPolicy: NSApplicationActivationPolicyAccessory];
	NSRect f = [NSScreen mainScreen].frame;
	SCSelectWindow *w = [[SCSelectWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	w.opaque = NO; w.backgroundColor = [NSColor clearColor]; w.level = NSScreenSaverWindowLevel; w.hasShadow = NO;
	SCSelectView *v = [[SCSelectView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)];
	w.contentView = v;
	[w makeKeyAndOrderFront: nil]; [w makeFirstResponder: v];
	[NSApp activateIgnoringOtherApps: YES];
	chosen = 0; [NSApp run];
	[w orderOut: nil];
	/* let the window server take the overlay off the screen before the picture */
	[[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.3]];
	if (chosen) { *rect = picked; *control = controlHeld; }
	return chosen;
}
