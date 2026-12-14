/* The panel of the clock.  The request comes from ControlCenter over NSXPC, com.apple.notificationcenterui.menu (../controlcenter-cocoa/CCNotificationMenu.h); the list comes from usernoted (d/bsd/usernoted), which also tells
 * SystemUIServer (apps/topbar) to draw the banners.  The geometry is that of apps/topbar/NotificationCenter.m (measured on the Mac): cards 344 wide, 16 from the right edge, 46 under the top, 6 apart. */
#import "NCPanel.h"
#import "NCDraw.h"
#import "../controlcenter-cocoa/CCNotificationMenu.h"

#ifdef FC_OPEN_HEADERS	/* AppKit API that the compat headers do not declare yet */
@interface NSWindow (NCKey) - (void)resignKeyWindow; @end
@interface NSView (NCKeys) - (void)keyDown:(NSEvent *)e; @end
@interface NSEvent (NCCharacters) @property (readonly, copy) NSString *characters; @end
@interface NSString (NCInRect) - (void)drawInRect:(NSRect)r withAttributes:(NSDictionary *)a; @end
#endif

static const CGFloat kWidth = 344, kGap = 6, kTop = 46, kRight = 16, kPillH = 23;

/* the part of usernoted's protocol that the panel uses (SDK wsbsd/WSUserNotifications.h) */
@protocol NCUserNotifications <NSObject>
- (void)allDeliveredWithReply:(void (^)(NSArray *notifications))reply;
- (void)activateNotification:(NSString *)identifier action:(NSString *)action;
@end

static NSXPCConnection *sDaemon;
static id<NCUserNotifications> daemonProxy(void)
{
	if (!sDaemon) {
		sDaemon = [[NSXPCConnection alloc] initWithMachServiceName: @"com.apple.usernoted" options: 0]; sDaemon.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol: @protocol(NCUserNotifications)];
		sDaemon.invalidationHandler = ^{ sDaemon = nil; }; sDaemon.interruptionHandler = ^{ sDaemon = nil; }; [sDaemon resume];
	}
	return [sDaemon remoteObjectProxyWithErrorHandler: ^(NSError *e) { NSLog(@"NC: usernoted: %@", e); sDaemon = nil; }];
}

static CGFloat cardHeight(NSDictionary *n) { CGFloat h = 25, lines = 0; for (NSString *k in @[ @"title", @"subtitle", @"body" ]) if ([n[k] length]) lines += 17; return h + (lines ?: 17); }

@interface NCPanelView : NSView { @public NSArray *list; __weak NCHost *host; } @end
@interface NCPanelWindow : NSWindow @end

static NCPanelWindow *sWindow;
static NCPanelView *sView;
static NSDate *sClosed;                 /* when the panel last went because another window took the key: the click on the clock that did it must not open it again */
static BOOL sWasOpen;
static void closePanel(void) { [sWindow orderOut: nil]; }

@implementation NCPanelWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)resignKeyWindow { [super resignKeyWindow]; if (self.visible) { sClosed = [NSDate date]; closePanel(); } }
- (void)keyDown:(NSEvent *)e { if ([e.characters isEqual: @"\x1b"]) closePanel(); }
@end

static void card(NSRect r, CGFloat radius)
{
	BOOL dark = NCIsDark(); NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(r, 0.5, 0.5) xRadius: radius yRadius: radius];
	[(dark ? [NSColor colorWithWhite: 0.12 alpha: 0.92] : [NSColor colorWithWhite: 0.96 alpha: 0.92]) setFill]; [p fill]; [[NSColor colorWithWhite: dark ? 1 : 0 alpha: 0.14] setStroke]; [p stroke];
}
static NSDictionary *ink(NSFontWeight w, CGFloat size, CGFloat alpha) { return @{ NSFontAttributeName: [NSFont systemFontOfSize: size weight: w], NSForegroundColorAttributeName: [NSColor colorWithWhite: NCIsDark() ? 1 : 0 alpha: alpha] }; }

@implementation NCPanelView
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (CGFloat)listHeight { CGFloat y = 0; for (NSDictionary *n in list) y += cardHeight(n) + kGap; return y; }
- (NSRect)cardRect:(NSUInteger)i { CGFloat y = 0; for (NSUInteger k = 0; k < i; k++) y += cardHeight(list[k]) + kGap; return NSMakeRect(0, y, kWidth, cardHeight(list[i])); }
- (NSRect)pillRect { return NSMakeRect(kWidth - 94 - 15, [self listHeight] + 7, 94, kPillH); }
- (void)drawRect:(NSRect)dirty
{
	for (NSUInteger i = 0; i < list.count; i++) {
		NSDictionary *n = list[i]; NSRect r = [self cardRect: i]; card(r, 20);
		NSString *path = n[@"appPath"]; if (path.length) [[[NSWorkspace sharedWorkspace] iconForFile: path] drawInRect: NSMakeRect(14, NSMidY(r) - 16, 32, 32) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
		CGFloat y = r.origin.y + 12; NSString *t = n[@"title"]; if (![t length] && ![n[@"subtitle"] length] && ![n[@"body"] length]) t = n[@"appName"];
		if (t.length) { [t drawInRect: NSMakeRect(58, y, 265, 16) withAttributes: ink(NSFontWeightBold, 13, 0.92)]; y += 17; }
		if ([n[@"subtitle"] length]) { [n[@"subtitle"] drawInRect: NSMakeRect(58, y, 265, 16) withAttributes: ink(NSFontWeightBold, 13, 0.92)]; y += 17; }
		if ([n[@"body"] length]) [n[@"body"] drawInRect: NSMakeRect(58, y, 265, 16) withAttributes: ink(NSFontWeightRegular, 13, 0.86)];
	}
	NSRect pill = [self pillRect]; card(pill, kPillH / 2); NSDictionary *at = ink(NSFontWeightRegular, 11, 0.95); NSSize s = [@"Edit Widgets" sizeWithAttributes: at];
	[@"Edit Widgets" drawAtPoint: NSMakePoint(NSMidX(pill) - s.width / 2, NSMidY(pill) - s.height / 2) withAttributes: at];
}
- (void)mouseDown:(NSEvent *)e
{
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	if (NSPointInRect(p, [self pillRect])) { closePanel(); [host editWidgets: nil]; return; }
	for (NSUInteger i = 0; i < list.count; i++) if (NSPointInRect(p, [self cardRect: i])) { [daemonProxy() activateNotification: list[i][@"uid"] action: nil]; closePanel(); return; }
}
@end

static void layoutPanel(void)
{
	NSRect screen = NSScreen.mainScreen.frame; CGFloat h = [sView listHeight] + 7 + kPillH + 16;
	[sWindow setFrame: NSMakeRect(screen.size.width - kRight - kWidth, screen.size.height - kTop - h, kWidth, h) display: YES]; [sView setFrame: NSMakeRect(0, 0, kWidth, h)]; [sView setNeedsDisplay: YES];
}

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
		if (!sWindow) {
			sWindow = [[NCPanelWindow alloc] initWithContentRect: NSMakeRect(0, 0, kWidth, 60) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
			sWindow.opaque = NO; sWindow.backgroundColor = NSColor.clearColor; sWindow.hasShadow = NO; sWindow.level = 22; sWindow.releasedWhenClosed = NO; sWindow.title = @"Notification Center";
			sView = [[NCPanelView alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 60)]; sView->list = @[]; sView->host = self->host; sWindow.contentView = sView;
		}
		layoutPanel(); [NSApp activateIgnoringOtherApps: YES]; [sWindow makeKeyAndOrderFront: nil];
		[daemonProxy() allDeliveredWithReply: ^(NSArray *a) { dispatch_async(dispatch_get_main_queue(), ^{ sView->list = a ?: @[]; layoutPanel(); }); }];
	});
}
@end
