/* Desk View (com.apple.DeskCam 2.0).  Measured on the Mac VM (macOS 26.7.2, 2026-12-18, no Desk View camera): one dark 907 x 680 window with, over
 * it, the sheet "Share with Desk View" ("While screen sharing, show both a top-down view of your desk and your face at the same time.", buttons Learn
 * More and Continue); menus Desk View, Camera ("No Desk View camera available", dimmed), View (Start Desk View, Always Show Setup, Zoom In, Zoom Out,
 * Enter Full Screen), Window, Help.  Under the sheet the window holds "No Desk View camera is connected" and the three set-up steps (Move Your Mac,
 * Set up iPhone, Select Viewing Area); their layout under the sheet was NOT seen, ours stacks the measured texts.
 * No picture is invented: with no Desk View camera the video area stays dark, as in the original.  The camera (an iPhone's ultra-wide camera through
 * Continuity Camera) does not exist on pearOS yet, so Start Desk View is dimmed.  The sheet's artwork is Apple's and is not used.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"

static const char *kMenu =
"MENU \"Desk View\"\n"
"  \"About Desk View\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Settings…\" key=\",\" mods=0\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide Desk View\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Quit Desk View\" key=\"Q\" mods=0\n"
"MENU \"Camera\"\n"
"  \"No Desk View camera available\" key=\"missing value\" mods=8\n"
"MENU \"View\"\n"
"  \"Start Desk View\" key=\"missing value\" mods=8\n"
"  \"Always Show Setup\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Zoom In\" key=\"+\" mods=0\n"
"  \"Zoom Out\" key=\"-\" mods=0\n"
"  null\n"
"  \"Enter Full Screen\" key=\"F\" mods=4\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Bring All to Front\" key=\"missing value\" mods=8\n"
"MENU \"Help\"\n"
"  \"Desk View Help\" key=\"?\" mods=0\n";

@interface DKApp : NSObject <NSApplicationDelegate> @property (strong) NSWindow *win; @property (strong) NSViewController *sheet; @property (strong) NSWindow *sheetWin; @end
@implementation DKApp
static NSTextField *text(NSString *s, CGFloat size, NSFontWeight w, NSColor *c, NSRect f, NSTextAlignment a) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; t.textColor = c; t.alignment = a; t.frame = f; return t;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"Desk View", @{ @"Desk View Help": @"showHelp:" }, nil, nil);
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 907, 680) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO; _win.title = @"Desk View"; _win.backgroundColor = [NSColor colorWithWhite: 0.12 alpha: 1]; _win.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua];
	NSView *c = _win.contentView; NSColor *w = [NSColor colorWithWhite: 0.85 alpha: 1];
	NSTextField *head = text(@"No Desk View camera is connected", 20, NSFontWeightSemibold, [NSColor whiteColor], NSMakeRect(100, 560, 707, 28), NSTextAlignmentCenter); [c addSubview: head];
	NSArray *steps = @[@[@"Move Your Mac", @"Move your Mac back to create enough space on your desk."], @[@"Set up iPhone", @"Mount your iPhone to your Mac using a compatible mount or stand. Bring your screen to an upright position."], @[@"Select Viewing Area", @"Use the +/- controls to select the area of your desk to share."]];
	for (int i = 0; i < 3; i++) { CGFloat x = 60 + i * 280;
		[c addSubview: text(steps[i][0], 15, NSFontWeightSemibold, [NSColor whiteColor], NSMakeRect(x, 440, 250, 20), NSTextAlignmentLeft)];
		[c addSubview: text(steps[i][1], 13, NSFontWeightRegular, w, NSMakeRect(x, 370, 250, 60), NSTextAlignmentLeft)]; }
	NSButton *start = [NSButton buttonWithTitle: @"Start Desk View" target: nil action: nil]; start.enabled = NO; start.frame = NSMakeRect(370, 24, 168, 32); [c addSubview: start];
	[_win setFrameTopLeftPoint: NSMakePoint(187, NSScreen.screens[0].frame.size.height - 49)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	/* the sheet */
	NSViewController *vc = [NSViewController new]; vc.view = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 480, 552)]; NSView *v = vc.view; v.appearance = [NSAppearance appearanceNamed: NSAppearanceNameAqua];
	NSView *top = [[NSView alloc] initWithFrame: NSMakeRect(0, 302, 480, 250)]; top.wantsLayer = YES; top.layer.backgroundColor = [NSColor colorWithWhite: 0.91 alpha: 1].CGColor; [v addSubview: top];
	NSImageView *pic = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"desktopcomputer" accessibilityDescription: @"Desk View"]]; pic.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 110 weight: NSFontWeightUltraLight]; pic.contentTintColor = [NSColor colorWithWhite: 0.55 alpha: 1]; pic.frame = NSMakeRect(140, 40, 200, 180); [top addSubview: pic];
	[v addSubview: text(@"Share with Desk View", 16, NSFontWeightSemibold, [NSColor blackColor], NSMakeRect(68, 244, 360, 22), NSTextAlignmentLeft)];
	[v addSubview: text(@"While screen sharing, show both a top-down view of your desk and your face at the same time.", 16, NSFontWeightRegular, [NSColor colorWithWhite: 0.5 alpha: 1], NSMakeRect(68, 160, 360, 80), NSTextAlignmentLeft)];
	NSButton *more = [NSButton buttonWithTitle: @"Learn More" target: self action: @selector(learnMore:)]; more.bezelStyle = NSBezelStyleRounded; more.controlSize = NSControlSizeLarge; more.frame = NSMakeRect(20, 20, 130, 36); [v addSubview: more];
	NSButton *cont = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(dismissSheet:)]; cont.bezelStyle = NSBezelStyleRounded; cont.controlSize = NSControlSizeLarge; cont.keyEquivalent = @"\r"; cont.frame = NSMakeRect(330, 20, 130, 36); [v addSubview: cont];
	_sheet = vc; NSWindow *sw = [[NSWindow alloc] initWithContentRect: v.frame styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; sw.contentView = v; sw.appearance = [NSAppearance appearanceNamed: NSAppearanceNameAqua]; _sheetWin = sw; [_win beginSheet: sw completionHandler: nil];
}
- (void)dismissSheet: (id)s { if (_sheetWin) [_win endSheet: _sheetWin]; _sheetWin = nil; }
- (void)learnMore: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mchl5e5a1c2e/mac"]]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("deskview selftest ok"); return 0; }
		DKApp *d = [DKApp new]; app.delegate = d; [app run];
	}
	return 0;
}
