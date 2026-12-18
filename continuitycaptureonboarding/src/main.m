/* ContinuityCaptureOnboardingUI (com.apple.ContinuityCaptureOnboardingUI 1.0, CoreMediaIO.framework Resources): the "Use iPhone as a Webcam"
 * page that the system shows the first time an iPhone is used as a camera.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18; launched
 * directly, no arguments): one borderless window 482 x 546 at (400,104), window level 200, title "Untitled", rounded corners, white;
 * title, text, the rows "Automatically Connect" and "Desk View", the footer and "Learn More", "Remind Me Later" and a disabled
 * "Continue".  Strings are the original's ContinuityCaptureOnboarding.loctable ("en").  LSUIElement (no Dock icon).
 * Not done: the original is a UIKit view service (ContinuityCaptureRemoteAlertViewController) started by the system with an XPC
 * context; "Try it Now", the video-effects page and the enabling of Continue depend on that context.  "Learn More" opens nothing (its
 * URL is not known).  "Remind Me Later" closes the window (assumed).  A second 1 x 1 window that the original also has is not made.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static const char *kMenu =
"MENU \"ContinuityCaptureOnboardingUI\"\n"
"  \"About ContinuityCaptureOnboardingUI\"\n"
"  null\n"
"  \"Services\"\n"
"  null\n"
"  \"Hide ContinuityCaptureOnboardingUI\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit ContinuityCaptureOnboardingUI\" key=\"Q\" mods=0\n"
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
- (instancetype)initWithTitle: (NSString *)t frame: (NSRect)f bold: (BOOL)bold enabled: (BOOL)en {
	if (!(self = [super initWithFrame: f])) return nil;
	self.bordered = NO; self.wantsLayer = YES; self.layer.cornerRadius = f.size.height / 2; self.layer.backgroundColor = [NSColor colorWithWhite: en ? 0.96 : 0.985 alpha: 1].CGColor;
	NSColor *c = en ? NSColor.labelColor : [NSColor colorWithWhite: 0.8 alpha: 1];
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = NSTextAlignmentCenter;
	self.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: bold ? NSFontWeightSemibold : NSFontWeightRegular], NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: ps}];
	self.enabled = en; return self;
}
@end

/* the Desk View picture: a blue camera head on a stand over a line */
static NSImage *DeskViewIcon(void) {
	return [NSImage imageWithSize: NSMakeSize(34, 36) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		[[NSColor systemBlueColor] setFill]; [[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(7, 15, 20, 20) xRadius: 4 yRadius: 4] fill];
		NSBezierPath *st = [NSBezierPath bezierPath]; [st moveToPoint: NSMakePoint(12, 3)]; [st lineToPoint: NSMakePoint(22, 3)]; [st lineToPoint: NSMakePoint(20, 11)]; [st lineToPoint: NSMakePoint(14, 11)]; [st closePath]; [st fill];
		NSBezierPath *ln = [NSBezierPath bezierPathWithRect: NSMakeRect(0, 0, 34, 1.5)]; [ln fill]; return YES; }];
}

static NSTextField *Text(NSString *s, NSRect f, CGFloat size, NSFontWeight w, NSColor *c) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.frame = f; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c; return t;
}

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)dismiss: (id)s { [NSApp terminate: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	CGFloat sh = NSScreen.screens.firstObject.frame.size.height;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(400, sh - 104 - 546, 482, 546) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.level = 200; w.title = @"Untitled"; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES; _win = w;
	NSView *cv = w.contentView; cv.wantsLayer = YES; cv.layer.cornerRadius = 26; cv.layer.masksToBounds = YES; cv.layer.backgroundColor = NSColor.whiteColor.CGColor; CGFloat H = 546;
	#define TOP(t, h) (H - (t) - (h))
	NSColor *gray = [NSColor colorWithWhite: 0.5 alpha: 1];
	[cv addSubview: Text(@"Use iPhone as a Webcam", NSMakeRect(60, TOP(65, 24), 360, 24), 17, NSFontWeightBold, NSColor.labelColor)];
	[cv addSubview: Text(@"Continuity Camera lets your iPhone be a webcam for your Mac when both devices are near each other.", NSMakeRect(60, TOP(88, 62), 345, 62), 17, NSFontWeightRegular, gray)];
	NSArray *rows = @[@[@"iphone.landscape", @"Automatically Connect", @"Put your iPhone in a horizontal and stable position in the stand to connect it to supported apps.", @185, @52],
		@[@"", @"Desk View", @"Get a top-down camera view, without the extra equipment.", @268, @36]];
	for (NSArray *r in rows) {
		NSImageView *iv = [NSImageView imageViewWithImage: [(NSString *)r[0] length] ? [NSImage pearSymbol: r[0] accessibilityDescription: nil] : DeskViewIcon()]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightRegular];
		iv.contentTintColor = [NSColor systemBlueColor]; iv.frame = NSMakeRect(68, TOP([r[3] doubleValue], 34), 34, 34); [cv addSubview: iv];
		[cv addSubview: Text(r[1], NSMakeRect(116, TOP([r[3] doubleValue], 17), 290, 17), 13, NSFontWeightBold, NSColor.labelColor)];
		[cv addSubview: Text(r[2], NSMakeRect(116, TOP([r[3] doubleValue] + 17, [r[4] doubleValue]), 300, [r[4] doubleValue]), 13, NSFontWeightRegular, gray)];
	}
	[cv addSubview: Text(@"You can turn this off in iPhone Settings.", NSMakeRect(116, TOP(335, 17), 290, 17), 13, NSFontWeightRegular, gray)];
	NSButton *lm = [NSButton buttonWithTitle: @"" target: nil action: nil]; lm.bordered = NO; lm.frame = NSMakeRect(105, TOP(355, 18), 90, 18);
	lm.attributedTitle = [[NSAttributedString alloc] initWithString: @"Learn More" attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.linkColor}]; [cv addSubview: lm];
	Pill *rem = [[Pill alloc] initWithTitle: @"Remind Me Later" frame: NSMakeRect(20, TOP(491, 34), 120, 34) bold: YES enabled: YES]; rem.target = self; rem.action = @selector(dismiss:); [cv addSubview: rem];
	[cv addSubview: [[Pill alloc] initWithTitle: @"Continue" frame: NSMakeRect(379, TOP(491, 34), 83, 34) bold: NO enabled: NO]];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication;
		NSMenu *bar = MSBuild(kMenu, @"ContinuityCaptureOnboardingUI", @{}, nil, nil);
		for (NSMenuItem *x in bar.itemArray.firstObject.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; app.servicesMenu = sv; }
		app.mainMenu = bar; app.windowsMenu = [bar itemWithTitle: @"Window"].submenu; app.helpMenu = bar.itemArray.lastObject.submenu;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
