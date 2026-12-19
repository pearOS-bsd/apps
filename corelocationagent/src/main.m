/* CoreLocationAgent (com.apple.CoreLocationAgent): the permission prompt "“App” would like to use your current location."
 * MEASURED on the Mac VM (macOS 26.7.2, 2026-12-19; Location Services switched on in locationd's preferences, a small test app calling requestWhenInUseAuthorization):
 * a window of CoreLocationAgent 260 x 218 at (510, 153), window level 25, no title: an icon (the blue location arrow with a hand badge) top left, a help button "?" top right,
 * the bold header "“LocTest” would like to use your current location.", the app's usage description under it in the regular font, and two buttons side by side,
 * "Don't Allow" and "Allow" (Allow is not the highlighted default).  Mach service of the Mac job: com.apple.CoreLocation.agent (XPC not captured).  Picture
 * corelocationagent-window.png.  A denied app got kCLErrorDomain 1 at once; with Location Services off no prompt is shown (measured 2026-12-18).
 * Started as  CoreLocationAgent --app NAME --reason TEXT  : prints  locationAuth=allow|deny .  There is no location service on pearOS (no locationd): nothing asks this program yet.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface G : NSObject @end
@implementation G
- (void)help: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mh35873"]]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *name = @"App", *reason = nil; for (int i = 1; i + 1 < argc; i++) { if (!strcmp(argv[i], "--app")) name = @(argv[i + 1]); if (!strcmp(argv[i], "--reason")) reason = @(argv[i + 1]); }
		G *g = [G new]; NSAlert *al = [NSAlert new];
		al.messageText = [NSString stringWithFormat: @"“%@” would like to use your current location.", name]; al.informativeText = reason ?: @"";
		[al addButtonWithTitle: @"Allow"]; [al addButtonWithTitle: @"Don’t Allow"];   /* NSAlert puts the first button on the right: Don't Allow ends up on the left, as on the Mac */
		al.buttons[0].keyEquivalent = @""; al.buttons[1].keyEquivalent = @"";   /* neither is the default button */
		al.icon = [NSImage imageWithSystemSymbolName: @"location.fill" accessibilityDescription: @"location"];
		[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole]; [al layout];
		NSView *cv = al.window.contentView; NSButton *h = [NSButton buttonWithTitle: @"" target: g action: @selector(help:)]; h.bezelStyle = NSBezelStyleHelpButton;
		h.frame = NSMakeRect(NSWidth(cv.frame) - 40, NSHeight(cv.frame) - 40, 28, 28); h.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [cv addSubview: h];
		[NSApp activateIgnoringOtherApps: YES];
		BOOL allow = [al runModal] == NSAlertFirstButtonReturn;
		printf("locationAuth=%s\n", allow ? "allow" : "deny"); fflush(stdout); return allow ? 0 : 1;
	}
}
