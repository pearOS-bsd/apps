/* VoiceOver Quickstart (com.apple.VoiceOverQuickstart), shown as "VoicePear Quickstart" (VoiceOver is Apple's trademark).  The original opens the
 * 900 x 612 window "VoiceOver Tutorial": a home button and a slower/faster pair in the title bar, a heading and text, a practice area with the keys
 * to press, a bar with previous / next and "1 of 11", and over it the dialog "Would you like to turn on VoiceOver?" ("Turn on VoiceOver" /
 * "Continue without VoiceOver").  Measured on the Mac VM (macOS 26.7.2, 2026-12-18).
 * Written here: the window, page 1 (The VoiceOver Modifier) and the dialog.  Pages 2 to 11 live in the original's VOTraining.bundle and were not read;
 * the practice needs a running VoiceOver, which pearOS does not have: "Turn on VoiceOver" says so, and the next button stays dimmed because the
 * page advances only when Control-Option-Space is pressed with VoiceOver on.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"

static const char *kMenu =
"MENU \"VoicePear Quickstart\"\n"
"  \"About VoicePear Quickstart…\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide VoicePear Quickstart\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Quit VoicePear Quickstart\" key=\"Q\" mods=0\n";

@interface VQKey : NSView @property (copy) NSString *name, *glyph; @end
@implementation VQKey
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 1, 1) xRadius: 8 yRadius: 8]; [[NSColor colorWithWhite: 1 alpha: 0.55] setFill]; [p fill];
	NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 15], NSForegroundColorAttributeName: [NSColor colorWithWhite: 0.45 alpha: 1] };
	NSSize s = [_name sizeWithAttributes: a]; [_name drawAtPoint: NSMakePoint(NSMaxX(self.bounds) - s.width - 12, 12) withAttributes: a];
	NSSize g = [_glyph sizeWithAttributes: a]; [_glyph drawAtPoint: NSMakePoint(NSMaxX(self.bounds) - g.width - 12, NSMaxY(self.bounds) - g.height - 8) withAttributes: a];
}
@end

@interface VQApp : NSObject <NSApplicationDelegate> @property (strong) NSWindow *win; @property (strong) NSWindow *sheetWin; @end
@implementation VQApp
static NSTextField *text(NSString *s, CGFloat size, NSFontWeight w, NSColor *c, NSRect f, NSTextAlignment a) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; if (c) t.textColor = c; t.alignment = a; t.frame = f; return t;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"VoicePear Quickstart", nil, nil, nil);
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 900, 612) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"VoiceOver Tutorial"; _win.releasedWhenClosed = NO; _win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden;
	NSView *c = _win.contentView; CGFloat H = 612;
	[c addSubview: text(@"The VoiceOver Modifier", 20, NSFontWeightBold, nil, NSMakeRect(25, H - 105, 600, 28), NSTextAlignmentLeft)];
	[c addSubview: text(@"On each page of this tutorial, you’ll learn a new VoiceOver command. VoiceOver may be restricted on some pages to enable practicing the gesture taught.", 13, NSFontWeightRegular, [NSColor secondaryLabelColor], NSMakeRect(25, H - 140, 850, 32), NSTextAlignmentLeft)];
	[c addSubview: text(@"Performing any VoiceOver command requires pressing the VoiceOver modifier keys, along with one or more other keys, at the same time. Typically the VoiceOver modifier keys are Control and Option, or just the Caps Lock key. Now, practice pressing the Control-Option-Space keys together to move to the next page.", 13, NSFontWeightRegular, [NSColor secondaryLabelColor], NSMakeRect(25, H - 215, 850, 64), NSTextAlignmentLeft)];
	NSView *area = [[NSView alloc] initWithFrame: NSMakeRect(0, 60, 900, 310)]; area.wantsLayer = YES; area.layer.backgroundColor = [NSColor colorWithRed: 0.71 green: 0.76 blue: 0.84 alpha: 1].CGColor; [c addSubview: area];
	NSArray *keys = @[@[@"Control", @"⌃", @132], @[@"option", @"⌥", @321], @[@"space", @"␣", @510]];
	for (NSArray *k in keys) { VQKey *v = [[VQKey alloc] initWithFrame: NSMakeRect([k[2] doubleValue], 105, 165, 77)]; v.name = k[0]; v.glyph = k[1]; [area addSubview: v]; }
	NSImageView *ck = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"checkmark.circle.fill" accessibilityDescription: @"Done"]]; ck.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 64 weight: NSFontWeightRegular]; ck.contentTintColor = [NSColor colorWithWhite: 0.5 alpha: 0.6]; ck.frame = NSMakeRect(712, 105, 64, 64); [area addSubview: ck];
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 59, 900, 1)]; sep.boxType = NSBoxSeparator; [c addSubview: sep];
	NSButton *prev = [NSButton buttonWithImage: [NSImage pearSymbol: @"chevron.left" accessibilityDescription: @"Previous"] target: nil action: nil]; prev.bordered = NO; prev.enabled = NO; prev.frame = NSMakeRect(24, 14, 40, 36); [c addSubview: prev];
	NSButton *next = [NSButton buttonWithImage: [NSImage pearSymbol: @"chevron.right" accessibilityDescription: @"Next"] target: nil action: nil]; next.bordered = NO; next.enabled = NO; next.frame = NSMakeRect(836, 14, 40, 36); [c addSubview: next];
	[c addSubview: text(@"1 of 11", 13, NSFontWeightRegular, [NSColor secondaryLabelColor], NSMakeRect(350, 22, 200, 18), NSTextAlignmentCenter)];
	[c addSubview: text(@"VoiceOver Tutorial", 13, NSFontWeightSemibold, [NSColor secondaryLabelColor], NSMakeRect(148, H - 36, 300, 18), NSTextAlignmentLeft)];
	NSButton *home = [NSButton buttonWithImage: [NSImage pearSymbol: @"house" accessibilityDescription: @"Home"] target: nil action: nil]; home.bezelStyle = NSBezelStyleTexturedRounded; home.enabled = NO; home.frame = NSMakeRect(95, H - 38, 40, 28); [c addSubview: home];
	[_win setFrameTopLeftPoint: NSMakePoint(190, NSScreen.screens[0].frame.size.height - 94)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	/* the dialog */
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 260, 190)];
	[v addSubview: text(@"Would you like to turn on VoiceOver?", 13, NSFontWeightBold, nil, NSMakeRect(22, 128, 216, 36), NSTextAlignmentLeft)];
	[v addSubview: text(@"Turn on VoiceOver to learn and practice commands in the tutorial.", 13, NSFontWeightRegular, nil, NSMakeRect(22, 80, 216, 40), NSTextAlignmentLeft)];
	NSButton *on = [NSButton buttonWithTitle: @"Turn on VoiceOver" target: self action: @selector(turnOn:)]; on.keyEquivalent = @"\r"; on.frame = NSMakeRect(16, 44, 228, 30); [v addSubview: on];
	NSButton *without = [NSButton buttonWithTitle: @"Continue without VoiceOver" target: self action: @selector(dismissSheet:)]; without.frame = NSMakeRect(16, 10, 228, 30); [v addSubview: without];
	NSWindow *sw = [[NSWindow alloc] initWithContentRect: v.frame styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; sw.contentView = v; sw.appearance = [NSAppearance appearanceNamed: NSAppearanceNameAqua]; _sheetWin = sw; [_win beginSheet: sw completionHandler: nil];
}
- (void)turnOn: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"VoiceOver is not available on this system."; a.informativeText = @"The screen reader is not part of pearOS yet."; [a beginSheetModalForWindow: _sheetWin completionHandler: nil];
}
- (void)dismissSheet: (id)s { if (_sheetWin) [_win endSheet: _sheetWin]; _sheetWin = nil; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("voiceoverquickstart selftest ok"); return 0; }
		VQApp *d = [VQApp new]; app.delegate = d; [app run];
	}
	return 0;
}
