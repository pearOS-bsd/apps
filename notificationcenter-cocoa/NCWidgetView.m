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
- (void)mouseDown:(NSEvent *)e { NCLOG(@"NC: mouseDown on %@", widget.uuid); startMouse = [NSEvent mouseLocation]; startFrame = self.window.frame; dragging = NO; }
- (void)mouseDragged:(NSEvent *)e
{
	NCLOG(@"NC: mouseDragged");
	NSPoint m = [NSEvent mouseLocation]; double dx = m.x - startMouse.x, dy = m.y - startMouse.y;
	if (!dragging && hypot(dx, dy) < 4) return;
	dragging = YES; NSRect f = startFrame; f.origin.x += dx; f.origin.y += dy; [self.window setFrame: f display: YES];
}
- (void)mouseUp:(NSEvent *)e
{
	NCLOG(@"NC: mouseUp dragging %d", (int)dragging);
	if (!dragging) return;
	dragging = NO; NSRect f = self.window.frame, sf = NSScreen.mainScreen.frame;
	[host widget: widget droppedAtPoint: NSMakePoint(f.origin.x, (sf.size.height - NCMenuBar) - NSMaxY(f))];
}
#ifdef FC_OPEN_HEADERS
- (void)rightMouseDown:(NSEvent *)e { NCLOG(@"NC: rightMouseDown"); [host showMenuForWidget: widget]; }       /* pearOS: see NCPopup.h */
#else
- (NSMenu *)menuForEvent:(NSEvent *)e { return [host menuForWidget: widget]; }
#endif
@end

