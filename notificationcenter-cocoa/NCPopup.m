#import "NCPopup.h"
#import "NCDraw.h"

static const NSWindowLevel kMenuLevel = 101;       /* NSPopUpMenuWindowLevel; the catcher below it is at 100 */
static const CGFloat kRow = 22, kSep = 9, kPad = 5, kLeft = 22;

@interface NCPopupWindow : NSWindow @end
@implementation NCPopupWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface NCPopupView : NSView { @public NSArray *items; NSInteger hover, pressed; } @end
@implementation NCPopupView
- (BOOL)isFlipped { return YES; }
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSRect)rowRect:(NSInteger)i { CGFloat y = kPad; for (NSInteger k = 0; k < i; k++) y += [items[k][@"separator"] boolValue] ? kSep : kRow; return NSMakeRect(kPad, y, NSWidth(self.bounds) - 2 * kPad, [items[i][@"separator"] boolValue] ? kSep : kRow); }
- (NSInteger)rowAt:(NSPoint)p { for (NSInteger i = 0; i < (NSInteger)items.count; i++) if (NSPointInRect(p, [self rowRect: i]) && ![items[i][@"separator"] boolValue] && ![items[i][@"disabled"] boolValue]) return i; return -1; }
- (void)drawRect:(NSRect)dirty
{
	BOOL dark = NCIsDark(); NSRect b = NSInsetRect(self.bounds, 0.5, 0.5);
	[(dark ? [NSColor colorWithWhite: 0.16 alpha: 0.96] : [NSColor colorWithWhite: 0.97 alpha: 0.97]) setFill]; NSBezierPath *bg = [NSBezierPath bezierPathWithRoundedRect: b xRadius: 10 yRadius: 10]; [bg fill];
	[(dark ? [NSColor colorWithWhite: 1 alpha: 0.18] : [NSColor colorWithWhite: 0 alpha: 0.18]) setStroke]; bg.lineWidth = 1; [bg stroke];
	for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
		NSDictionary *it = items[i]; NSRect r = [self rowRect: i];
		if ([it[@"separator"] boolValue]) { [(dark ? [NSColor colorWithWhite: 1 alpha: 0.15] : [NSColor colorWithWhite: 0 alpha: 0.15]) setFill]; NSRectFill(NSMakeRect(NSMinX(r) + 6, NSMidY(r), NSWidth(r) - 12, 1)); continue; }
		BOOL off = [it[@"disabled"] boolValue], hl = i == hover && !off;
		if (hl) { [[NSColor colorWithSRGBRed: 0.04 green: 0.52 blue: 1 alpha: 1] setFill]; [[NSBezierPath bezierPathWithRoundedRect: r xRadius: 5 yRadius: 5] fill]; }
		NSColor *tc = hl ? [NSColor whiteColor] : [NSColor colorWithWhite: dark ? 1 : 0 alpha: off ? 0.35 : 0.9];
		NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightRegular], NSForegroundColorAttributeName: tc };
		NSSize ts = [it[@"title"] sizeWithAttributes: at]; [it[@"title"] drawAtPoint: NSMakePoint(NSMinX(r) + kLeft, NSMidY(r) - ts.height / 2) withAttributes: at];
		if ([it[@"checked"] boolValue]) { NSSize cs = [@"✓" sizeWithAttributes: at]; [@"✓" drawAtPoint: NSMakePoint(NSMinX(r) + 6, NSMidY(r) - cs.height / 2) withAttributes: at]; }
	}
}
- (void)mouseMoved:(NSEvent *)e { NSInteger h = [self rowAt: [self convertPoint: e.locationInWindow fromView: nil]]; if (h != hover) { hover = h; [self setNeedsDisplay: YES]; } }
- (void)mouseDown:(NSEvent *)e { pressed = hover = [self rowAt: [self convertPoint: e.locationInWindow fromView: nil]]; [self setNeedsDisplay: YES]; }
- (void)mouseDragged:(NSEvent *)e { [self mouseMoved: e]; }
- (void)mouseUp:(NSEvent *)e
{
	NSInteger i = [self rowAt: [self convertPoint: e.locationInWindow fromView: nil]]; void (^act)(void) = i >= 0 && i == pressed ? items[i][@"action"] : nil; pressed = -1;
	if (i >= 0 && act) { [NCPopup dismiss]; act(); }
}
@end

/* the window that sits under the menu over the whole screen and ends it on any click */
@interface NCCatcherView : NSView @end
@implementation NCCatcherView
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)mouseDown:(NSEvent *)e { [NCPopup dismiss]; }
- (void)rightMouseDown:(NSEvent *)e { [NCPopup dismiss]; }
@end

@implementation NCPopup
static NSWindow *sMenu, *sCatcher;
+ (void)dismiss { [sMenu orderOut: nil]; [sMenu close]; [sCatcher orderOut: nil]; [sCatcher close]; sMenu = sCatcher = nil; }
+ (void)showItems:(NSArray<NSDictionary *> *)items atPoint:(NSPoint)p
{
	[self dismiss]; NSRect sf = NSScreen.mainScreen.frame; CGFloat w = 150, h = 2 * kPad; NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightRegular] };
	for (NSDictionary *it in items) { if ([it[@"separator"] boolValue]) { h += kSep; continue; } h += kRow; w = MAX(w, [it[@"title"] sizeWithAttributes: at].width + kLeft + 24); }
	NSRect fr = NSMakeRect(p.x, p.y - h, w, h); if (NSMaxX(fr) > NSMaxX(sf) - 4) fr.origin.x = NSMaxX(sf) - 4 - w; if (fr.origin.y < 4) fr.origin.y = p.y;
	sCatcher = [[NCPopupWindow alloc] initWithContentRect: sf styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: NSScreen.mainScreen];
	sCatcher.level = kMenuLevel - 1; sCatcher.opaque = NO; sCatcher.backgroundColor = [NSColor colorWithWhite: 0 alpha: 0.01]; sCatcher.hasShadow = NO; sCatcher.releasedWhenClosed = NO; sCatcher.title = @"NotificationCenter menu catcher";
	sCatcher.contentView = [[NCCatcherView alloc] initWithFrame: NSMakeRect(0, 0, sf.size.width, sf.size.height)]; [sCatcher orderFront: nil];
	sMenu = [[NCPopupWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: NSScreen.mainScreen];
	sMenu.level = kMenuLevel; sMenu.opaque = NO; sMenu.backgroundColor = NSColor.clearColor; sMenu.hasShadow = YES; sMenu.releasedWhenClosed = NO; sMenu.title = @"NotificationCenter menu"; sMenu.acceptsMouseMovedEvents = YES;
	NCPopupView *v = [[NCPopupView alloc] initWithFrame: NSMakeRect(0, 0, w, h)]; v->items = items; v->hover = v->pressed = -1; sMenu.contentView = v; [sMenu orderFront: nil];
}
@end
