/* CoreServicesUIAgent (com.apple.coreservices.uiagent): the Gatekeeper alert "“App” Not Opened".
 * Measured on the Mac VM (macOS 26.7.2, 2026-12-18; an ad hoc signed app with a Safari quarantine attribute opened with `open`; AX tree, screen dump):
 *   alert 260 x 268 at (510, 138), AXSystemDialog, level 8: caution image 66 x 66 at (19, 19); bold header "“Quarry” Not Opened"; message "Apple could
 *   not verify “Quarry” is free of malware that may harm your Mac or compromise your privacy."; Help button 30 x 30 at the top right (219, 11);
 *   buttons stacked, 230 x 30: "Move to Trash" (default) and "Done".  `open` fails with -128 (cancelled) until Done.
 * Mach services of the Mac job: com.apple.coreservices.quarantine-resolver and com.apple.coreservices.code-evaluation; the texts are not in a loctable of the
 * agent (it has none), they come from the framework that asks; the English ones are used here.  The XPC messages of those services were captured only
 * if docs apps/coreservicesuiagent.md says so.
 * This program is started with  --app /path/Name.app  (what the requesting side passes after its assessment) and does the two things the buttons say:
 * Move to Trash (NSWorkspace recycleURLs) and Done.  It does not decide anything itself.
 *
 * Started without arguments by its launchd job, it is also the confirmation window for a change of default handler (handler.m).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "handler.h"

@interface G : NSObject <NSApplicationDelegate> @end
@implementation G
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments; NSString *path = nil;
	for (NSUInteger i = 1; i + 1 < a.count; i++) if ([a[i] isEqual: @"--app"]) path = a[i + 1];
	if (!path) { fprintf(stderr, "usage: CoreServicesUIAgent --app /path/Name.app\n"); exit(2); }
	NSString *name = [[NSFileManager defaultManager] displayNameAtPath: path];
	if ([name hasSuffix: @".app"]) name = [name stringByDeletingPathExtension];
	NSAlert *al = [NSAlert new];
	al.messageText = [NSString stringWithFormat: @"“%@” Not Opened", name];
	al.informativeText = [NSString stringWithFormat: @"Apple could not verify “%@” is free of malware that may harm your Mac or compromise your privacy.", name];
	[al addButtonWithTitle: @"Move to Trash"]; [al addButtonWithTitle: @"Done"];
	al.icon = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/AlertCautionBadgeIcon.icns"] ?: [NSImage imageNamed: NSImageNameCaution];
	[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole];
	[al layout];
	NSView *cv = al.window.contentView;
	NSButton *help = [NSButton buttonWithTitle: @"" target: self action: @selector(help:)]; help.bezelStyle = NSBezelStyleHelpButton;
	help.frame = NSMakeRect(NSWidth(cv.frame) - 40, NSHeight(cv.frame) - 40, 28, 28);   /* AX frame comes out 2 points larger: 30 x 30 at (219, 11) as on the Mac */ help.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [cv addSubview: help];
	[NSApp activateIgnoringOtherApps: YES];
	NSModalResponse r = [al runModal];
	if (r == NSAlertFirstButtonReturn) {
		NSError *e = nil; [[NSWorkspace sharedWorkspace] recycleURLs: @[[NSURL fileURLWithPath: path]] completionHandler: ^(NSDictionary *u, NSError *err) { if (err) fprintf(stderr, "CoreServicesUIAgent: %s\n", err.localizedDescription.UTF8String); [NSApp terminate: nil]; }];
		(void)e; return;
	}
	[NSApp terminate: nil];
}
- (void)help: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mh40617"]]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		if (argc < 2) HandlerListen(); else { static G *d; d = [G new]; app.delegate = d; } [app run]; }
	return 0;
}
