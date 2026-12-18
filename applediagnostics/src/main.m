/* Apple Diagnostics (com.apple.DiagnosticsModeAssistant 1.0): started without an AppleCare Diagnostics session it shows one untitled window
 * 800 x 600 at (240,55) with no title bar buttons (rounded panel): a scroll area (537 high) with the bold heading "Terms & Conditions", the consent
 * text and a link to the privacy policy, a small "Personal Data Use" text with a button, and the buttons Disagree and Agree (130 x 38) at the
 * bottom right.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18).  Menus: app (About, Services, Hide, Hide Others, Show All, Quit, Quit and Keep
 * Windows) and Window.
 * Ours: the same layout.  Heading and consent text come from the system app's Localizable.loctable at run time (DMA_TERMS_AND_CONDITIONS_TITLE,
 * DMA_TERMS_AND_CONDITIONS_CONTENT); the Mac VM showed "By tapping" where that table says "By clicking" (the shown text is built elsewhere in the
 * original: our wording follows the table).  Without the system app the text view is empty.  Disagree and Agree quit: the original goes on
 * to "Connecting to Apple Support..." / the restart consent only with a session (DMA_NO_SESSION_ERROR_BODY: "You must have an active AppleCare
 * Diagnostics session to use this app."), and a session needs Apple's service.
 * Not done: the "Personal Data Use" text and button above the buttons (its text is not in the app's tables: it comes from a privacy framework),
 * the link to the privacy policy, the session pages (restart consent, the check itself).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SystemBundle.h"

static const char *kMenu =
"MENU \"Apple Diagnostics\"\n"
"  \"About Apple Diagnostics\"\n"
"  null\n"
"  \"Hide Apple Diagnostics\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Apple Diagnostics\" key=\"Q\" mods=0\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n";

static NSString *T(NSString *k, NSString *fb) { return PearSystemString(@"Apple Diagnostics", @"Localizable", k, fb); }

@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end
@interface KeyWindow : NSWindow @end
@implementation KeyWindow - (BOOL)canBecomeKeyWindow { return YES; } - (BOOL)canBecomeMainWindow { return YES; } @end

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)quit: (id)s { [NSApp terminate: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[KeyWindow alloc] initWithContentRect: NSMakeRect(240, 145, 800, 600) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES; self.win = w;
	NSView *c = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 800, 600)]; c.wantsLayer = YES; c.layer.cornerRadius = 26; c.layer.masksToBounds = YES;
	c.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; w.contentView = c;
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 800, 537)]; sc.hasVerticalScroller = YES; sc.drawsBackground = NO; sc.borderType = NSNoBorder;
	NSView *doc = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 800, 620)]; sc.documentView = doc;
	NSTextField *h = [NSTextField labelWithString: T(@"DMA_TERMS_AND_CONDITIONS_TITLE", @"Terms & Conditions")]; h.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; h.frame = NSMakeRect(174, 63, 452, 23); [doc addSubview: h];
	NSString *body = T(@"DMA_TERMS_AND_CONDITIONS_CONTENT", @"");
	NSTextField *b = [NSTextField wrappingLabelWithString: body]; b.font = [NSFont systemFontOfSize: 17]; b.textColor = NSColor.labelColor; b.frame = NSMakeRect(174, 103, 452, 353); [doc addSubview: b];
	[c addSubview: sc];
	NSButton *dis = [NSButton buttonWithTitle: T(@"DMA_DISAGREE", @"Disagree") target: self action: @selector(quit:)]; dis.controlSize = NSControlSizeLarge; dis.frame = NSMakeRect(507, 543, 130, 38);
	NSButton *agr = [NSButton buttonWithTitle: T(@"DMA_AGREE", @"Agree") target: self action: @selector(quit:)]; agr.controlSize = NSControlSizeLarge; agr.keyEquivalent = @"\r"; agr.frame = NSMakeRect(651, 543, 130, 38);
	[c addSubview: dis]; [c addSubview: agr];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		app.mainMenu = MSBuild(kMenu, @"Apple Diagnostics", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
