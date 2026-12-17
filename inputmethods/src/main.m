/* The container applications of Apple's input methods (KoreanIM, SCIM, TCIM, TYIM, VietnameseIM, PressAndHold, TrackpadIM,
 * TransliterationIM, EmojiFunctionRowIM): each is a plain AppKit application whose only window is an empty 480 x 392 window
 * titled with the container's name (read on the Mac VM, macOS 26.7.2, 2026-12-17), with the menu bar of an empty document
 * application.  The container is a shell for the input method's extension: there is no content to show.
 * The container name (the title of the window and the name inside the menu items) comes from the Info.plist key IMCContainerName,
 * which is ours.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"

static NSString *Spec(void) {
	return @"MENU \"%@\"\n"
	"  \"About %@\" key=\"missing value\" mods=8\n"
	"  null\n"
	"  \"Settings…\" key=\",\" mods=0\n"
	"  null\n"
	"  \"Services\" key=\"missing value\" mods=8\n"
	"  null\n"
	"  \"Hide %@\" key=\"H\" mods=0\n"
	"  \"Hide Others\" key=\"H\" mods=2\n"
	"  \"Show All\" key=\"missing value\" mods=8\n"
	"  null\n"
	"  \"Quit %@\" key=\"Q\" mods=0\n"
	"MENU \"File\"\n"
	"  \"New\" key=\"N\" mods=0\n"
	"  \"Open…\" key=\"O\" mods=0\n"
	"  \"Open Recent\" key=\"missing value\" mods=8\n"
	"  null\n"
	"  \"Close\" key=\"W\" mods=0\n"
	"  \"Close All\" key=\"W\" mods=2\n"
	"  \"Save…\" key=\"S\" mods=0\n"
	"  \"Save As…\" key=\"S\" mods=1\n"
	"  null\n"
	"  \"Page Setup…\" key=\"P\" mods=1\n"
	"  \"Print…\" key=\"P\" mods=0\n"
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
	"MENU \"View\"\n"
	"  \"Show Toolbar\" key=\"T\" mods=2\n"
	"  \"Customize Toolbar…\" key=\"missing value\" mods=8\n"
	"MENU \"Window\"\n"
	"  \"Minimize\" key=\"M\" mods=0\n"
	"  \"Zoom\" key=\"missing value\" mods=8\n"
	"  null\n"
	"  \"Bring All to Front\" key=\"missing value\" mods=8\n"
	"MENU \"Help\"\n"
	"  \"%@ Help\" key=\"missing value\" mods=0\n";
}

@interface IMApp : NSObject <NSApplicationDelegate>
@property (copy) NSString *container;
@end
@implementation IMApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSString *c = _container, *name = NSBundle.mainBundle.infoDictionary[@"CFBundleName"] ?: c;
	NSString *spec = [Spec() stringByReplacingOccurrencesOfString: @"MENU \"%@\"" withString: [NSString stringWithFormat: @"MENU \"%@\"", name]];
	spec = [spec stringByReplacingOccurrencesOfString: @"%@" withString: c];
	NSApp.mainMenu = MSBuild(spec.UTF8String, c, @{ @"Settings…": @"orderFrontStandardAboutPanel:" }, nil, nil);
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(186, 220, 480, 360) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = c; w.releasedWhenClosed = NO; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSString *c = NSBundle.mainBundle.infoDictionary[@"IMCContainerName"] ?: @"InputMethod";
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; IMApp *d = [IMApp new]; d.container = c; app.delegate = d; [app run];
	}
	return 0;
}
