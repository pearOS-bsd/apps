/* Quick Look Simulator (com.apple.quicklook.QuickLookSimulator 1.0, inside QuickLookUI.framework): no window at launch (measured on the
 * Mac VM, macOS 26.7.2, 2026-12-18: menus Quick Look Simulator, File, Edit, Format, View, Window, Help and no window after 12 s).
 * File > Open... (Cmd-O) chooses a file and shows its Quick Look preview (QLPreviewView) in a window titled with the file name.
 * The menu titles are the measured ones.  Not measured and not written: the preview window's size and toolbar, Open Recent contents,
 * Save, Print, the Format menu items beyond the system ones.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <Quartz/Quartz.h>
#import "MenuSpec.h"

static const char *kMenu =
"MENU \"Quick Look Simulator\"\n"
"  \"About Quick Look Simulator\"\n"
"  null\n"
"  \"Settings…\" key=\",\" mods=0\n"
"  null\n"
"  \"Hide Quick Look Simulator\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit Quick Look Simulator\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"New\" key=\"N\" mods=0\n"
"  \"Open…\" key=\"O\" mods=0\n"
"  \"Open Recent\"\n"
"  null\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Format\"\n"
"  \"Font\"\n"
"  \"Text\"\n"
"MENU \"View\"\n"
"  \"Show Toolbar\" key=\"T\" mods=3\n"
"  \"Customize Toolbar…\"\n"
"  null\n"
"  \"Enter Full Screen\" key=\"F\" mods=4\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n";

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSMutableArray *wins; @end
@implementation AppDelegate
- (void)show: (NSURL *)u {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 200, 600, 480) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.title = u.lastPathComponent; w.representedURL = u;
	QLPreviewView *p = [[QLPreviewView alloc] initWithFrame: NSMakeRect(0, 0, 600, 480) style: QLPreviewViewStyleNormal]; p.previewItem = u; p.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	w.contentView = p; [w center]; [w makeKeyAndOrderFront: nil]; [_wins addObject: w]; [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL: u];
}
- (void)openDocument: (id)s {
	NSOpenPanel *op = [NSOpenPanel openPanel]; op.allowsMultipleSelection = YES;
	if ([op runModal] == NSModalResponseOK) for (NSURL *u in op.URLs) [self show: u];
}
- (void)newDocument: (id)s { [self openDocument: s]; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self show: [NSURL fileURLWithPath: f]]; return YES; }
- (void)applicationDidFinishLaunching: (NSNotification *)n { [NSApp activateIgnoringOtherApps: YES]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		AppDelegate *d = [AppDelegate new]; d.wins = [NSMutableArray array]; app.delegate = d;
		app.mainMenu = MSBuild(kMenu, @"Quick Look Simulator", @{@"Open…": @"openDocument:", @"New": @"newDocument:"}, d, nil);
		[app run];
	}
	return 0;
}
