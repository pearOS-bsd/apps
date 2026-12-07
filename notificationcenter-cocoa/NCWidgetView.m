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
	if (host.colorStyle) NCFillCard(widget.info, card, NCCardRadius); else if (!host.ownMaterial) { if (host.drawnTint) NCFillGlassTint(card, NCCardRadius); else NCStrokeGlassRim(card, NCCardRadius); }
	NCDrawWidget(widget.info, widget.extension, widget.size, card, host.colorStyle, [NSDate date]);
	if (host.editing) {       /* edit mode: the minus badge at the card's top left corner, as on the Mac */
		NSRect b = [self badgeRect]; [[NSColor colorWithWhite: 0.38 alpha: 0.96] setFill]; [[NSBezierPath bezierPathWithOvalInRect: b] fill];
		[[NSColor whiteColor] setFill]; NSRectFill(NSMakeRect(NSMidX(b) - 5, NSMidY(b) - 1, 10, 2));
	}
}
- (NSRect)badgeRect { NSRect card = NSInsetRect(self.bounds, NCCardInset, NCCardInset); return NSMakeRect(card.origin.x - 2, card.origin.y - 2, 22, 22); }
/* The drag follows the event's own position in the window (the grab point stays under the pointer): +[NSEvent mouseLocation] does not follow the pointer on pearOS yet */
- (void)mouseDown:(NSEvent *)e
{
	if (host.editing && NSPointInRect([self convertPoint: e.locationInWindow fromView: nil], [self badgeRect])) { NCLOG(@"NC: minus badge of %@", widget.uuid); pressed = NO; [host removeWidgetObject: widget]; return; }
	NCLOG(@"NC: mouseDown on %@ inWindow %@", widget.uuid, NSStringFromPoint(e.locationInWindow)); [self beginPress: e]; }
- (void)beginPress:(NSEvent *)e { startMouse = e.locationInWindow; dragging = NO; pressed = YES; }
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

