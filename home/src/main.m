/* Home (com.apple.Home) as a program on the Mac's AppKit: the window the original shows when no iCloud account is signed in
 * (1024 x 698, the icon, "You must be signed into iCloud to use Home", the explanation, the iCloud Preferences button) with the
 * original's menu bar (File: Add Scene / Automation / Room / People; Edit: Edit Home / Edit Room; View: Home, Automation, Discover).
 * Written for pearOS (docs/development/DEFAULT-APPS.md).  The accessories, rooms, scenes and automations need HomeKit
 * (homed, iCloud): not available, so the signed-in window (sidebar, rooms, accessory tiles) is not built.  The icon is our own. */
#import "menu.h"

@interface HMApp : NSObject <NSApplicationDelegate> @end
@implementation HMApp { NSWindow *_win; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	PMenuBuild(@"Home\n  About Home\n  ---\n  ---\n  Services\n    No Services Apply\n    Services Settings…\n  ---\n  Hide Home\n  Hide Others\n  Show All\n  ---\n  Quit Home\n  Quit and Keep Windows\n"
		"File\n  Add Scene\n  Add Automation\n  Add Room\n  Add People\n  ---\n  ---\n  ---\n  Close\n  Close All\n  ---\n  Duplicate\n  Move\n  Rename…\n  Export As…\n  ---\n"
		"Edit\n  Cut\n  Copy\n  Paste\n  Paste and Match Style\n  Delete\n  Select All\n  ---\n  Edit Home…\n  Edit Room…\n  ---\n  Spelling and Grammar\n    Show Spelling and Grammar\n    Check Document Now\n    ---\n    Check Spelling While Typing\n    Check Grammar With Spelling\n    Correct Spelling Automatically\n  Substitutions\n    Smart Substitutions\n    ---\n    Smart Copy/Paste\n    Smart Quotes\n    Smart Dashes\n    Smart Links\n    Text Replacement\n  Transformations\n    Make Upper Case\n    Make Lower Case\n    Capitalize\n  ---\n  AutoFill\n    Contact…\n    Passwords…\n    Credit Card…\n  Start Dictation…\n  Emoji & Symbols\n"
		"View\n  Home\n  Automation\n  Discover\n  ---\n  Hide Toolbar\n  Customize Toolbar…\n  ---\n  ---\n  Hide Sidebar\n  Enter Full Screen\n"
		"Window\n  Minimize\n  Zoom\n  ---\n  Bring All to Front\n"
		"Help\n  Home Help\n  ---\n  About Home…\n", self, @{});
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 698) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Home"; _win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(520, 420); _win.titlebarAppearsTransparent = YES;
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1024, 698)]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _win.contentView = v;
	NSView *c = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 340, 470)]; c.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; c.frame = NSMakeRect((1024 - 340) / 2, (698 - 470) / 2 - 8 - 64, 340, 470); [v addSubview: c];
	NSView *icon = [[NSView alloc] initWithFrame: NSMakeRect(90, 314, 160, 160)]; icon.wantsLayer = YES; icon.layer.cornerRadius = 36; icon.layer.backgroundColor = [NSColor colorWithWhite: 0.93 alpha: 1].CGColor; [c addSubview: icon];
	NSImageView *h = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"house.fill" accessibilityDescription: nil]]; h.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 84 weight: NSFontWeightRegular]; h.contentTintColor = [NSColor colorWithRed: 1 green: 0.62 blue: 0.04 alpha: 1]; h.frame = NSMakeRect(0, 0, 160, 160); [icon addSubview: h];
	NSTextField *t = [NSTextField labelWithString: @"You must be signed into iCloud to use Home"]; t.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(-90, 250, 520, 18); [c addSubview: t];
	NSTextField *d = [NSTextField wrappingLabelWithString: @"To sign in, open iCloud Preferences and enter your Apple Account and password."]; d.font = [NSFont systemFontOfSize: 13]; d.textColor = NSColor.secondaryLabelColor; d.alignment = NSTextAlignmentCenter; d.frame = NSMakeRect(24, 208, 293, 36); [c addSubview: d];
	NSButton *b = [NSButton buttonWithTitle: @"iCloud Preferences…" target: self action: @selector(prefs:)]; b.bezelStyle = NSBezelStyleRounded; b.controlSize = NSControlSizeLarge; b.frame = NSMakeRect(74, 140, 193, 40); [c addSubview: b];
	[_win setFrame: NSMakeRect(128, 800 - 31 - 698, 1024, 698) display: NO]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)prefs: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"x-apple.systempreferences:com.apple.preferences.AppleIDPrefPane"]]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("home: signed-out window only\n"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; HMApp *d = [HMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
