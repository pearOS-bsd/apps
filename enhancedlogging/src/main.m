/* Enhanced Logging (com.apple.EnhancedLogging 1.0, URL schemes diags and diagnostics): started with no session it shows one window 800 x 632 at
 * (240,47), titled "Enhanced Logging" (title not drawn, transparent title bar), a scroll area with the app picture, the bold text "Enhanced Logging"
 * and the splash text, a large Continue button at the bottom right, and over it a sheet 260 x 154 on a Mac that cannot log:
 * "This Mac does not support Enhanced Logging." / "Please contact Apple Support for further assistance." / OK.  Measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18).  Menus: app (About, Services, Hide, Hide Others, Show All, Quit) and Window.
 * Ours: the same window; every text comes from the system app's Localizable.loctable at run time (keys SPLASH_BODY, UNSUPPORTED_DEVICE_MESSAGE,
 * UNSUPPORTED_DEVICE_INFORMATIVE, CONTINUE, OK) with the short English ones as fallback.  The sheet is shown because pearOS has no Enhanced Logging
 * support (no Apple support session, no log collection service): that is the original's own answer for such a Mac.  OK quits (the original's
 * action on OK was not observed).  The picture is a ring with a pulse symbol, drawn here (Apple's asset is not copied).
 * Not done: the supported flow (consent text, collecting, review, upload): it needs a support session link and Apple's log upload service.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"
#import "SystemBundle.h"

static const char *kMenu =
"MENU \"Enhanced Logging\"\n"
"  \"About Enhanced Logging\"\n"
"  null\n"
"  \"Hide Enhanced Logging\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Enhanced Logging\" key=\"Q\" mods=0\n"
"MENU \"Window\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n";

static NSString *T(NSString *k, NSString *fb) { return PearSystemString(@"Enhanced Logging", @"Localizable", k, fb); }

@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(240, 121, 800, 632) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Enhanced Logging"; w.titlebarAppearsTransparent = YES; w.titleVisibility = NSWindowTitleHidden; w.releasedWhenClosed = NO; self.win = w;
	[w standardWindowButton: NSWindowZoomButton].enabled = NO;
	NSView *c = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 800, 632)]; w.contentView = c;
	NSImage *ring = [NSImage imageWithSize: NSMakeSize(80, 80) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		[[NSColor.controlAccentColor colorWithAlphaComponent: 0.9] set]; NSBezierPath *p = [NSBezierPath bezierPathWithOvalInRect: NSInsetRect(r, 3, 3)]; p.lineWidth = 4; [p stroke];
		NSImage *s = [NSImage pearSymbol: @"waveform.path.ecg" accessibilityDescription: nil]; NSImage *t = [s imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: 38 weight: NSFontWeightRegular]];
		[t drawInRect: NSInsetRect(r, 18, 22) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; return YES; }];
	NSImageView *iv = [NSImageView imageViewWithImage: ring]; iv.frame = NSMakeRect(174, 103, 80, 80); [c addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: T(@"ENHANCED_LOGGING", @"Enhanced Logging")]; t.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; t.frame = NSMakeRect(174, 215, 452, 23); [c addSubview: t];
	NSTextField *b = [NSTextField wrappingLabelWithString: T(@"SPLASH_BODY", @"")]; b.font = [NSFont systemFontOfSize: 17]; b.textColor = NSColor.secondaryLabelColor; b.frame = NSMakeRect(174, 238, 452, 64); [c addSubview: b];
	NSButton *cont = [NSButton buttonWithTitle: T(@"CONTINUE", @"Continue") target: nil action: nil]; cont.controlSize = NSControlSizeLarge; cont.keyEquivalent = @"\r"; cont.frame = NSMakeRect(651, 575, 130, 38); [c addSubview: cont];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSAlert *a = [NSAlert new]; a.messageText = T(@"UNSUPPORTED_DEVICE_MESSAGE", @"This Mac does not support Enhanced Logging."); a.informativeText = T(@"UNSUPPORTED_DEVICE_INFORMATIVE", @"Please contact Apple Support for further assistance.");
	[a addButtonWithTitle: T(@"OK", @"OK")];
	[a beginSheetModalForWindow: w completionHandler: ^(NSModalResponse r) { [NSApp terminate: nil]; }];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		app.mainMenu = MSBuild(kMenu, @"Enhanced Logging", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
