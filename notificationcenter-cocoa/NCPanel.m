/* The panel of the clock.  The request comes from ControlCenter over NSXPC, com.apple.notificationcenterui.menu (../controlcenter-cocoa/CCNotificationMenu.h).  The panel has the "Edit Widgets" pill only: the list of
 * delivered notifications is not there yet (usernoted's list is served to the programs of SystemUIServer's side only, not to a Mach program; d/darwin/usernoted is the Dock's part).  The pill's place is that of
 * apps/topbar/NotificationCenter.m (measured on the Mac): 16 from the right edge of a 344 wide panel that starts 46 under the top. */
#import "NCPanel.h"
#import "NCDraw.h"
#import "../controlcenter-cocoa/CCNotificationMenu.h"

#ifdef FC_OPEN_HEADERS	/* AppKit API that the compat headers do not declare yet */
@interface NSWindow (NCKey) - (void)resignKeyWindow; @end
@interface NSView (NCKeys) - (void)keyDown:(NSEvent *)e; @end
@interface NSEvent (NCCharacters) @property (readonly, copy) NSString *characters; @end
#endif

static const CGFloat kWidth = 344, kTop = 46, kRight = 16, kPillH = 23, kHeight = 46;

@interface NCPanelView : NSView { @public __weak NCHost *host; } @end
@interface NCPanelWindow : NSWindow @end

static NCPanelWindow *sWindow;
static NSDate *sClosed;                 /* when the panel last went because another window took the key: the click on the clock that did it must not open it again */
static BOOL sWasOpen;
static void closePanel(void) { [sWindow orderOut: nil]; }

@implementation NCPanelWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)resignKeyWindow { [super resignKeyWindow]; if (self.visible) { sClosed = [NSDate date]; closePanel(); } }
- (void)keyDown:(NSEvent *)e { if ([e.characters isEqual: @"\x1b"]) closePanel(); }
@end

@implementation NCPanelView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (NSRect)pillRect { return NSMakeRect(kWidth - 94 - 15, 7, 94, kPillH); }
- (void)drawRect:(NSRect)dirty
{
	BOOL dark = NCIsDark(); NSRect pill = [self pillRect]; NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(pill, 0.5, 0.5) xRadius: kPillH / 2 yRadius: kPillH / 2];
	[(dark ? [NSColor colorWithWhite: 0.12 alpha: 0.92] : [NSColor colorWithWhite: 0.96 alpha: 0.92]) setFill]; [p fill]; [[NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.14] setStroke]; [p stroke];
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightRegular], NSForegroundColorAttributeName: [NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.95] };
	NSSize s = [@"Edit Widgets" sizeWithAttributes: at]; [@"Edit Widgets" drawAtPoint: NSMakePoint(NSMidX(pill) - s.width / 2, NSMidY(pill) - s.height / 2) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e { if (NSPointInRect([self convertPoint: e.locationInWindow fromView: nil], [self pillRect])) { closePanel(); [host editWidgets: nil]; } }
@end

@interface NCPanel () <NSXPCListenerDelegate, NCNotificationCenterMenu> @end
@implementation NCPanel
{ __weak NCHost *host; NSXPCListener *listener; }
+ (void)startWithHost:(NCHost *)h
{
	static NCPanel *p; if (p) return; p = [NCPanel new]; p->host = h;
	p->listener = [[NSXPCListener alloc] initWithMachServiceName: CCNotificationMenuService]; p->listener.delegate = p; [p->listener resume];
}
- (BOOL)listener:(NSXPCListener *)l shouldAcceptNewConnection:(NSXPCConnection *)c
{
	c.exportedInterface = [NSXPCInterface interfaceWithProtocol: @protocol(NCNotificationCenterMenu)]; c.exportedObject = self; [c resume]; return YES;
}
- (void)ncMenuMouseDown { dispatch_async(dispatch_get_main_queue(), ^{ sWasOpen = sWindow.visible || (sClosed && -[sClosed timeIntervalSinceNow] < 0.5); }); }
/* the panel opens and closes on the release (which of the two events the real one acts on is not known) */
- (void)ncMenuMouseUp
{
	dispatch_async(dispatch_get_main_queue(), ^{
		sClosed = nil; if (sWasOpen) { closePanel(); return; }
		NSRect screen = NSScreen.mainScreen.frame, frame = NSMakeRect(screen.size.width - kRight - kWidth, screen.size.height - kTop - kHeight, kWidth, kHeight);
		if (!sWindow) {
			sWindow = [[NCPanelWindow alloc] initWithContentRect: frame styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
			sWindow.opaque = NO; sWindow.backgroundColor = NSColor.clearColor; sWindow.hasShadow = NO; sWindow.level = 22; sWindow.releasedWhenClosed = NO; sWindow.title = @"Notification Center";
			NCPanelView *v = [[NCPanelView alloc] initWithFrame: NSMakeRect(0, 0, kWidth, kHeight)]; v->host = self->host; sWindow.contentView = v;
		}
		[sWindow setFrame: frame display: YES]; [NSApp activateIgnoringOtherApps: YES]; [sWindow makeKeyAndOrderFront: nil];
	});
}
@end
