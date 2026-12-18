/* CinematicFramingOnboardingUI (com.apple.CMViewSrvc 1.0, CoreMediaIO.framework Resources): the "Center Stage" page the system shows when an
 * app starts using Center Stage.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18; launched directly, no arguments): one borderless
 * window 494 x 560 at (394,104), level 200, title "Untitled", rounded corners, white; the Center Stage symbol, "Center Stage", the line
 * "(null) is now using Center Stage." (the original prints the format with no app name: DETAIL_APP_NAME_MAC of its
 * CinematicFramingRemoteAlert.loctable "en", split at the blank line), the detail, "About Camera and ARKit & Privacy...", the button
 * "Change via the menu bar Video button" and a disabled "Continue".  LSUIElement.
 * Not done: the original is a UIKit view service (CinematicFramingRemoteAlertViewController) started by the system with an XPC context
 * that carries the app name and enables Continue; "About Camera and ARKit & Privacy..." and "Change via the menu bar Video button" open
 * nothing here (their actions are not known).  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static const char *kMenu =
"MENU \"CinematicFramingOnboardingUI\"\n"
"  \"About CinematicFramingOnboardingUI\"\n"
"  null\n"
"  \"Services\"\n"
"  null\n"
"  \"Hide CinematicFramingOnboardingUI\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit CinematicFramingOnboardingUI\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Format\"\n"
"MENU \"View\"\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n";

@interface Pill : NSButton @end
@implementation Pill
- (instancetype)initWithTitle: (NSString *)t frame: (NSRect)f enabled: (BOOL)en {
	if (!(self = [super initWithFrame: f])) return nil;
	self.bordered = NO; self.wantsLayer = YES; self.layer.cornerRadius = f.size.height / 2; self.layer.backgroundColor = [NSColor colorWithWhite: en ? 0.97 : 0.93 alpha: 1].CGColor;
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;
	self.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: en ? NSFontWeightRegular : NSFontWeightSemibold], NSForegroundColorAttributeName: en ? NSColor.labelColor : NSColor.whiteColor, NSParagraphStyleAttributeName: ps}];
	self.enabled = en; return self;
}
@end

/* the Center Stage picture: a light blue frame, four corner brackets and a person */
static NSImage *CenterStageIcon(void) {
	return [NSImage imageWithSize: NSMakeSize(57, 45) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		NSColor *light = [NSColor colorWithRed: 0.6 green: 0.78 blue: 1 alpha: 1]; [light setStroke]; NSBezierPath *f = [NSBezierPath bezierPathWithRoundedRect: NSMakeRect(2, 2, 53, 41) xRadius: 8 yRadius: 8]; f.lineWidth = 3.5; [f stroke];
		NSBezierPath *b = [NSBezierPath bezierPath]; b.lineWidth = 2; CGFloat x0 = 14, x1 = 43, y0 = 11, y1 = 34, l = 6;
		[b moveToPoint: NSMakePoint(x0, y1 - l)]; [b lineToPoint: NSMakePoint(x0, y1)]; [b lineToPoint: NSMakePoint(x0 + l, y1)]; [b moveToPoint: NSMakePoint(x1 - l, y1)]; [b lineToPoint: NSMakePoint(x1, y1)]; [b lineToPoint: NSMakePoint(x1, y1 - l)];
		[b moveToPoint: NSMakePoint(x0, y0 + l)]; [b lineToPoint: NSMakePoint(x0, y0)]; [b lineToPoint: NSMakePoint(x0 + l, y0)]; [b moveToPoint: NSMakePoint(x1 - l, y0)]; [b lineToPoint: NSMakePoint(x1, y0)]; [b lineToPoint: NSMakePoint(x1, y0 + l)]; [b stroke];
		[[NSColor systemBlueColor] setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(25, 24, 7, 7)] fill];
		NSBezierPath *sh = [NSBezierPath bezierPathWithRoundedRect: NSMakeRect(22, 14, 13, 8) xRadius: 4 yRadius: 4]; [sh fill]; return YES; }];
}

static NSTextField *Text(NSString *s, NSRect f, CGFloat size, NSFontWeight w, NSColor *c, NSTextAlignment a) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.frame = f; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c; t.alignment = a; return t;
}

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	CGFloat sh = NSScreen.screens.firstObject.frame.size.height, H = 560;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(394, sh - 104 - H, 494, H) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.level = 200; w.title = @"Untitled"; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES; _win = w;
	NSView *cv = w.contentView; cv.wantsLayer = YES; cv.layer.cornerRadius = 26; cv.layer.masksToBounds = YES; cv.layer.backgroundColor = NSColor.whiteColor.CGColor;
	#define TOP(t, h) (H - (t) - (h))
	NSColor *gray = [NSColor colorWithWhite: 0.5 alpha: 1];
	NSImageView *iv = [NSImageView imageViewWithImage: CenterStageIcon()]; iv.frame = NSMakeRect(218, TOP(80, 45), 57, 45); iv.accessibilityLabel = @"Center Stage"; [cv addSubview: iv];
	NSString *detail = [NSString stringWithFormat: @"%@ is now using Center Stage.\n\nCenter Stage automatically adjusts the camera to keep everyone in the frame during video calls.", (NSString *)nil];
	NSArray *parts = [detail componentsSeparatedByString: @"\n\n"];
	[cv addSubview: Text(@"Center Stage", NSMakeRect(46, TOP(167, 24), 410, 24), 17, NSFontWeightBold, NSColor.labelColor, NSTextAlignmentLeft)];
	[cv addSubview: Text(parts[0], NSMakeRect(46, TOP(189, 22), 410, 22), 17, NSFontWeightRegular, gray, NSTextAlignmentLeft)];
	[cv addSubview: Text(parts[1], NSMakeRect(46, TOP(222, 50), 420, 50), 17, NSFontWeightRegular, gray, NSTextAlignmentLeft)];
	[cv addSubview: Text(@"About Camera and ARKit & Privacy…", NSMakeRect(20, TOP(447, 17), 454, 17), 13, NSFontWeightRegular, gray, NSTextAlignmentCenter)];
	[cv addSubview: [[Pill alloc] initWithTitle: @"Change via the menu bar Video button" frame: NSMakeRect(20, TOP(505, 34), 252, 34) enabled: YES]];
	[cv addSubview: [[Pill alloc] initWithTitle: @"Continue" frame: NSMakeRect(400, TOP(505, 34), 74, 34) enabled: NO]];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication;
		NSMenu *bar = MSBuild(kMenu, @"CinematicFramingOnboardingUI", @{}, nil, nil);
		for (NSMenuItem *x in bar.itemArray.firstObject.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; }
		app.mainMenu = bar; app.windowsMenu = [bar itemWithTitle: @"Window"].submenu; app.helpMenu = bar.itemArray.lastObject.submenu;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
