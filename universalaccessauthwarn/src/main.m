/* universalAccessAuthWarn (com.apple.accessibility.universalAccessAuthWarn): "“App” would like to control this computer using accessibility features."
 * What was measured (Mac VM, macOS 26.7.2, 2026-12-18; the Localizable.loctable of the app only, the dialog was NOT raised there): message.title.formatter.{accessibility,
 * events,listenevents,screencapture,remotedesktop}, message.details.{standard,remotedesktop}, window.title.{accessibility,events,listenevents,screencapture,remotedesktop},
 * unknown.application.  Mach service of the Mac job: com.apple.universalaccessAuthWarn.  The window's size, the buttons and the XPC message were NOT seen: the buttons
 * here ("Open System Settings", "Deny") are what macOS shows from memory, not a measurement.
 * Started as  universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME  (d/darwin/tccd answers the TCC check; nothing there asks
 * this program yet).  "Open System Settings" opens the Privacy & Security pane of that service (x-apple.systempreferences:com.apple.preference.security?Privacy_...).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

static NSString *T(NSString *k, NSString *fb) {
	NSBundle *b = [NSBundle bundleWithPath: @"/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/universalAccessAuthWarn.app"];
	NSString *miss = @"\x01m"; NSString *s = b ? [b localizedStringForKey: k value: miss table: @"Localizable"] : nil; return (s && ![s isEqual: miss]) ? s : fb;
}
int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *type = @"accessibility", *name = T(@"unknown.application", @"Application");
		for (int i = 1; i + 1 < argc; i++) { if (!strcmp(argv[i], "--type")) type = @(argv[i + 1]); if (!strcmp(argv[i], "--app")) name = @(argv[i + 1]); }
		NSDictionary *fb = @{ @"accessibility": @"“%@” would like to control this computer using accessibility features.", @"events": @"“%@” would like to control this computer using accessibility features.",
			@"listenevents": @"“%@” would like to receive keystrokes from any application.", @"screencapture": @"“%@” would like to record this computer’s screen and audio.", @"remotedesktop": @"“%@” would like to allow for this computer to be controlled remotely" };
		NSDictionary *pane = @{ @"accessibility": @"Privacy_Accessibility", @"events": @"Privacy_Accessibility", @"listenevents": @"Privacy_ListenEvent", @"screencapture": @"Privacy_ScreenCapture", @"remotedesktop": @"Privacy_RemoteDesktop" };
		NSAlert *al = [NSAlert new];
		al.messageText = [NSString stringWithFormat: T([@"message.title.formatter." stringByAppendingString: type], fb[type] ?: fb[@"accessibility"]), name];
		al.informativeText = [type isEqual: @"remotedesktop"] ? T(@"message.details.remotedesktop", @"This will allow anyone using this app to view or control your computer. Only allow access if you trust the person who may be viewing or controlling your computer with this app. You can control access in Privacy & Security settings.") : T(@"message.details.standard", @"Grant access to this application in Privacy & Security settings, located in System Settings.");
		[al addButtonWithTitle: @"Open System Settings"]; [al addButtonWithTitle: @"Deny"];
		[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole];
		[NSApp activateIgnoringOtherApps: YES];
		if ([al runModal] == NSAlertFirstButtonReturn) [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: [@"x-apple.systempreferences:com.apple.preference.security?" stringByAppendingString: pane[type] ?: @"Privacy_Accessibility"]]];
	}
	return 0;
}
