/* The panel of the clock.  The request comes from ControlCenter over NSXPC, com.apple.notificationcenterui.menu (../controlcenter-cocoa/CCNotificationMenu.h).  The panel shows the delivered notifications (the list of pearOS's usernoted, asked over NSXPC
 * `com.apple.usernoted`, WSUserNotificationRequests allDeliveredWithReply:; d/bsd/usernoted keeps it; on a Mac that service does not exist and the list is empty: the Mac's own list is in
 * Apple's usernoted database, not read here) above the "Edit Widgets" pill.  The pill's place is that of
 * apps/topbar/NotificationCenter.m (measured on the Mac): 16 from the right edge of a 344 wide panel that starts 46 under the top. */
#import "NCPanel.h"
#import "NCDraw.h"
#import "../controlcenter-cocoa/CCNotificationMenu.h"

#ifdef FC_OPEN_HEADERS	/* AppKit API that the compat headers do not declare yet */
@interface NSWindow (NCKey) - (void)resignKeyWindow; @end
@interface NSView (NCKeys) - (void)keyDown:(NSEvent *)e; @end
@interface NSEvent (NCCharacters) @property (readonly, copy) NSString *characters; @end
#endif

static const CGFloat kWidth = 344, kTop = 46, kRight = 16, kPillH = 23, kHeight = 46, kRowH = 62, kHeadH = 30, kMaxRows = 6;

/* usernoted's list of delivered notifications (newest first): uid, appName, title, subtitle, body, date */
@protocol NCUserNotifications <NSObject>
- (void)allDeliveredWithReply:(void (^)(NSArray *notifications))reply;
- (void)dismissNotification:(NSString *)uid;
- (void)clearAllNotifications;
- (void)activateNotification:(NSString *)uid action:(NSString *)action;
@end
static void drawFit(NSString *s, NSPoint at, NSDictionary *attrs, CGFloat width)         /* one line, cut with an ellipsis to the width */
{
	NSString *t = [[s stringByReplacingOccurrencesOfString: @"\n" withString: @" "] copy];
	if ([t sizeWithAttributes: attrs].width > width) { NSUInteger n = t.length; while (n > 1 && [[[t substringToIndex: n] stringByAppendingString: @"…"] sizeWithAttributes: attrs].width > width) n--; t = [[t substringToIndex: n] stringByAppendingString: @"…"]; }
	[t drawAtPoint: at withAttributes: attrs];
}
static NSXPCConnection *sUN;
static id<NCUserNotifications> userNotifications(void)
{
	if (!sUN) { sUN = [[NSXPCConnection alloc] initWithMachServiceName: @"com.apple.usernoted" options: 0]; sUN.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol: @protocol(NCUserNotifications)]; [sUN resume]; }
	return [sUN remoteObjectProxy];
}

@interface NCPanelView : NSView { @public __weak NCHost *host; NSArray *items; } - (void)setItems:(NSArray *)a; - (CGFloat)contentHeight; @end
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
- (NSUInteger)shown { return MIN(items.count, (NSUInteger)kMaxRows); }
- (CGFloat)listHeight { return items.count ? kHeadH + [self shown] * kRowH + 6 : 0; }
- (CGFloat)contentHeight { return kHeight + [self listHeight]; }
- (void)setItems:(NSArray *)a { items = a; [self setFrameSize: NSMakeSize(kWidth, [self contentHeight])]; [self setNeedsDisplay: YES]; }
- (NSRect)pillRect { return NSMakeRect(kWidth - 94 - 15, 7 + [self listHeight], 94, kPillH); }
- (NSRect)clearRect { return NSMakeRect(kWidth - 70 - 15, 5, 70, 20); }
- (NSRect)rowRect:(NSUInteger)i { return NSMakeRect(8, kHeadH + i * kRowH, kWidth - 16, kRowH - 4); }
- (void)drawRect:(NSRect)dirty
{
	BOOL dark = NCIsDark(); NSColor *ink = [NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.95], *dim = [NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.6]; NSRect pill = [self pillRect];
	if (items.count) {                          /* the list: a header with "Clear All", then a card for each notification */
		NSDictionary *hd = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightBold], NSForegroundColorAttributeName: ink }, *cl = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: dim };
		[@"Notifications" drawAtPoint: NSMakePoint(16, 7) withAttributes: hd]; NSRect c = [self clearRect]; NSSize cs = [@"Clear All" sizeWithAttributes: cl]; [@"Clear All" drawAtPoint: NSMakePoint(NSMaxX(c) - cs.width, NSMidY(c) - cs.height / 2) withAttributes: cl];
		for (NSUInteger i = 0; i < [self shown]; i++) {
			NSDictionary *n = items[i]; NSRect r = [self rowRect: i]; NSBezierPath *card = [NSBezierPath bezierPathWithRoundedRect: r xRadius: 12 yRadius: 12];
			[(dark ? [NSColor colorWithWhite: 0.12 alpha: 0.92] : [NSColor colorWithWhite: 0.96 alpha: 0.92]) setFill]; [card fill];
			NSDictionary *app = @{ NSFontAttributeName: [NSFont systemFontOfSize: 10 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: dim }, *ti = @{ NSFontAttributeName: [NSFont systemFontOfSize: 12 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: ink },
				*bo = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: ink };
			CGFloat x = r.origin.x + 12, w = r.size.width - 24; NSString *t = n[@"title"] ?: @"", *b = [n[@"subtitle"] length] ? [NSString stringWithFormat: @"%@ %@", n[@"subtitle"], n[@"body"] ?: @""] : (n[@"body"] ?: @"");
			drawFit([(n[@"appName"] ?: @"") uppercaseString], NSMakePoint(x, r.origin.y + 6), app, w);
			drawFit(t, NSMakePoint(x, r.origin.y + 19), ti, w); drawFit(b, NSMakePoint(x, r.origin.y + 35), bo, w);
		}
	} 
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(pill, 0.5, 0.5) xRadius: kPillH / 2 yRadius: kPillH / 2];
	[(dark ? [NSColor colorWithWhite: 0.12 alpha: 0.92] : [NSColor colorWithWhite: 0.96 alpha: 0.92]) setFill]; [p fill]; [[NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.14] setStroke]; [p stroke];
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightRegular], NSForegroundColorAttributeName: ink };
	NSSize s = [@"Edit Widgets" sizeWithAttributes: at]; [@"Edit Widgets" drawAtPoint: NSMakePoint(NSMidX(pill) - s.width / 2, NSMidY(pill) - s.height / 2) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	if (NSPointInRect(p, [self pillRect])) { closePanel(); [host editWidgets: nil]; return; }
	if (!items.count) return;
	if (NSPointInRect(p, [self clearRect])) { [userNotifications() clearAllNotifications]; [self setItems: @[]]; [sWindow setFrame: NSMakeRect(sWindow.frame.origin.x, sWindow.frame.origin.y + sWindow.frame.size.height - kHeight, kWidth, kHeight) display: YES]; return; }
	for (NSUInteger i = 0; i < [self shown]; i++) if (NSPointInRect(p, [self rowRect: i])) { NSString *uid = items[i][@"uid"]; closePanel(); if (uid) [userNotifications() activateNotification: uid action: nil]; return; }
}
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
		[userNotifications() allDeliveredWithReply: ^(NSArray *list) { dispatch_async(dispatch_get_main_queue(), ^{      /* the answer comes later (or never, without usernoted): the panel grows when it does */
			NCPanelView *v = sWindow.contentView; if (![v isKindOfClass: [NCPanelView class]]) return; [v setItems: list ?: @[]];
			NSRect sc = NSScreen.mainScreen.frame; CGFloat h = [v contentHeight]; [sWindow setFrame: NSMakeRect(sc.size.width - kRight - kWidth, sc.size.height - kTop - h, kWidth, h) display: YES];
		}); }];
	});
}
@end
