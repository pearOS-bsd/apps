#import "NCHost.h"
#import "NCDraw.h"

/* the contents of a widget window: the card is drawn inside the 8 point margin, the glass (when the system has it) sits under it */
#define NCLOG(...) do { if (getenv("NC_DEBUG")) NSLog(__VA_ARGS__); } while (0)

@implementation NCWidgetView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (BOOL)mouseDownCanMoveWindow { return NO; }
- (void)drawRect:(NSRect)dirty
{
	NSRect card = NSInsetRect(self.bounds, NCCardInset, NCCardInset);
	if (host.ownMaterial) { [[NSColor colorWithWhite: 0.08 alpha: 0.55] setFill]; [[NSBezierPath bezierPathWithRoundedRect: card xRadius: NCCardRadius yRadius: NCCardRadius] fill]; }
	NCDrawWidget(widget.info, widget.extension, widget.size, card, host.colorStyle, [NSDate date]);
}
/* The drag follows the event's own position in the window (the grab point stays under the pointer): +[NSEvent mouseLocation] does not follow the pointer on pearOS yet */
- (void)mouseDown:(NSEvent *)e { NCLOG(@"NC: mouseDown on %@ inWindow %@", widget.uuid, NSStringFromPoint(e.locationInWindow)); startMouse = e.locationInWindow; dragging = NO; pressed = YES; }
- (NSRect)followedFrame:(NSEvent *)e { NSRect f = self.window.frame; f.origin.x += e.locationInWindow.x - startMouse.x; f.origin.y += e.locationInWindow.y - startMouse.y; return f; }
- (void)mouseDragged:(NSEvent *)e
{
	NCLOG(@"NC: mouseDragged inWindow %@ frame %@", NSStringFromPoint(e.locationInWindow), NSStringFromRect(self.window.frame));
	if (!pressed) return;       /* a stray drag event after the button went up */
	if (!dragging && hypot(e.locationInWindow.x - startMouse.x, e.locationInWindow.y - startMouse.y) < 4) return;
	dragging = YES; [self.window setFrame: [self followedFrame: e] display: YES];
}
- (void)mouseUp:(NSEvent *)e
{
	NCLOG(@"NC: mouseUp dragging %d inWindow %@ frame %@", (int)dragging, NSStringFromPoint(e.locationInWindow), NSStringFromRect(self.window.frame)); pressed = NO;
	if (!dragging) return;
	dragging = NO; NSRect f = [self followedFrame: e], sf = NSScreen.mainScreen.frame;
	[host widget: widget droppedAtPoint: NSMakePoint(f.origin.x, (sf.size.height - NCMenuBar) - NSMaxY(f))];
}
#ifdef FC_OPEN_HEADERS
- (void)rightMouseDown:(NSEvent *)e { NCLOG(@"NC: rightMouseDown"); NSPoint p = self.window.frame.origin; p.x += e.locationInWindow.x; p.y += e.locationInWindow.y; [host showMenuForWidget: widget atPoint: p]; }       /* pearOS: see NCPopup.h */
#else
- (NSMenu *)menuForEvent:(NSEvent *)e { return [host menuForWidget: widget]; }
#endif
@end

