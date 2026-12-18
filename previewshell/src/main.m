/* PreviewShell (com.apple.PreviewShell, bundle name "Xcode Previews", an iPad app run on the Mac): the shell Xcode drives to show SwiftUI previews.
 * Started on its own it shows one black window "Xcode Previews", 1024 x 699 at (128,30), no traffic lights drawn: centred a 98 x 98 picture and the
 * text "Preview from Xcode", and at the bottom the blue link button "How do I preview from Xcode" with a Safari symbol.  Measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18; the picture itself was hidden behind another window in the capture, only its frame 98 x 98 at (590,311) is known).
 * Menus: Xcode Previews (About, Services, Hide, Hide Others, Show All, Quit), File, Edit, Format, View, Window, Help.
 * Ours: the same window, texts and menus.  Not done: the picture (unknown), what the link opens (its URL is in the original's private framework and was
 * not found: the button does nothing here, it is not guessed), and everything Xcode connects for (the pipes com.apple.preview-shell.*-pipe: the
 * original waits for an incoming Xcode connection and times out otherwise, "Timed out after %f seconds waiting for any incoming Xcode connection").
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static const char *kMenu =
"MENU \"Xcode Previews\"\n"
"  \"About Xcode Previews\"\n"
"  null\n"
"  \"Hide Xcode Previews\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Xcode Previews\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  null\n"
"  \"Duplicate\"\n"
"  \"Move\"\n"
"  \"Rename…\"\n"
"  \"Export As…\"\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Format\"\n"
"MENU \"View\"\n"
"  \"Show Toolbar\"\n"
"  \"Customize Toolbar…\"\n"
"  null\n"
"  \"Show Sidebar\"\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"Xcode Previews Help\" key=\"?\" mods=0\n";

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 71, 1024, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	w.title = @"Xcode Previews"; w.titlebarAppearsTransparent = YES; w.titleVisibility = NSWindowTitleHidden; w.releasedWhenClosed = NO; w.backgroundColor = NSColor.blackColor; w.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua]; self.win = w;
	for (NSWindowButton b = NSWindowCloseButton; b <= NSWindowZoomButton; b++) [w standardWindowButton: b].hidden = YES;
	NSView *c = w.contentView;
	NSTextField *t = [NSTextField labelWithString: @"Preview from Xcode"]; t.font = [NSFont systemFontOfSize: 13]; t.textColor = NSColor.whiteColor; t.alignment = NSTextAlignmentCenter; t.translatesAutoresizingMaskIntoConstraints = NO;
	NSButton *l = [NSButton buttonWithTitle: @"How do I preview from Xcode" target: nil action: nil]; l.bordered = NO; l.contentTintColor = NSColor.systemBlueColor; l.image = [NSImage pearSymbol: @"safari" accessibilityDescription: @"Safari"]; l.imagePosition = NSImageTrailing; l.translatesAutoresizingMaskIntoConstraints = NO;
	[c addSubview: t]; [c addSubview: l];
	[NSLayoutConstraint activateConstraints: @[[t.centerXAnchor constraintEqualToAnchor: c.centerXAnchor], [t.centerYAnchor constraintEqualToAnchor: c.centerYAnchor constant: 52], [l.centerXAnchor constraintEqualToAnchor: c.centerXAnchor], [l.bottomAnchor constraintEqualToAnchor: c.bottomAnchor constant: -10]]];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		app.mainMenu = MSBuild(kMenu, @"Xcode Previews", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
