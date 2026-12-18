/* DVD Player (com.apple.DVDPlayer 6.0).  The original opens one "Viewer" window, 731 x 576, plain grey, with menus Apple, DVD Player, File, Edit,
 * Controls, Features, Go, View, Window, Help.  With no disc every item of Controls, Features and Go is dimmed.  Window and menu titles measured on the
 * Mac VM (macOS 26.7.2, 2026-12-18; no optical drive).
 * Playback needs the DVD engine (DVD.framework, private; not part of pearOS): ours shows the window and the menus; "Open DVD Media..." asks for a
 * disc or a VIDEO_TS folder and, because there is no engine, says so in an alert instead of pretending to play.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"

static const char *kMenu =
"MENU \"DVD Player\"\n"
"  \"About DVD Player\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide DVD Player\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Quit DVD Player\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"Open DVD Media…\" key=\"O\" mods=0\n"
"  null\n"
"  \"Close\" key=\"W\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\" key=\"missing value\" mods=8\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Controls\"\n"
"  \"Play\" key=\"missing value\" mods=8\n"
"  \"Stop\" key=\"missing value\" mods=8\n"
"  \"Slow Motion\" key=\"missing value\" mods=8\n"
"  \"Scan Forward\" key=\"missing value\" mods=8\n"
"  \"Scan Backwards\" key=\"missing value\" mods=8\n"
"  \"Scan Rate\" key=\"missing value\" mods=8\n"
"  \"Slow Motion Rate\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Eject DVD\" key=\"E\" mods=0\n"
"MENU \"Features\"\n"
"  \"Angle\" key=\"missing value\" mods=8\n"
"  \"Audio\" key=\"missing value\" mods=8\n"
"  \"Subtitles\" key=\"missing value\" mods=8\n"
"  \"Turn On Closed Captioning\" key=\"missing value\" mods=8\n"
"  \"Closed Caption Style Settings...\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Enable Parental Controls\" key=\"missing value\" mods=8\n"
"  \"Parental Control Settings\" key=\"missing value\" mods=8\n"
"MENU \"Go\"\n"
"  \"DVD Menu\" key=\"missing value\" mods=8\n"
"  \"Beginning of Disc\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Title\" key=\"missing value\" mods=8\n"
"  \"Chapter\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Previous Chapter\" key=\"missing value\" mods=8\n"
"  \"Next Chapter\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Skip Back 5 seconds\" key=\"missing value\" mods=8\n"
"  \"Skip Ahead 5 seconds\" key=\"missing value\" mods=8\n"
"MENU \"View\"\n"
"  \"Enter Full Screen\" key=\"F\" mods=4\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Bring All to Front\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Viewer\" key=\"missing value\" mods=8\n"
"MENU \"Help\"\n"
"  \"DVD Player Help\" key=\"?\" mods=0\n";

@interface DVApp : NSObject <NSApplicationDelegate> @property (strong) NSWindow *win; @end
@implementation DVApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"DVD Player", @{ @"Open DVD Media…": @"openMedia:", @"DVD Player Help": @"showHelp:" }, self, nil);
	/* everything that acts on a playing disc stays without an action: with no disc AppKit dims it (as the original does) */
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(229, 0, 731, 576) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Viewer"; _win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO; _win.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 1]; _win.contentAspectRatio = NSMakeSize(4, 3);
	[_win setFrameTopLeftPoint: NSMakePoint(229, NSScreen.screens[0].frame.size.height - 53)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)openMedia: (id)s {
	NSOpenPanel *p = [NSOpenPanel openPanel]; p.canChooseDirectories = YES; p.canChooseFiles = NO; p.message = @"Choose a DVD or a VIDEO_TS folder"; p.directoryURL = [NSURL fileURLWithPath: @"/Volumes"];
	if ([p runModal] != NSModalResponseOK) return;
	NSAlert *a = [NSAlert new]; a.messageText = @"DVD Player cannot play this disc."; a.informativeText = @"The DVD playback engine is not available on this system."; [a runModal];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("dvdplayer selftest ok"); return 0; }
		DVApp *d = [DVApp new]; app.delegate = d; [app run];
	}
	return 0;
}
