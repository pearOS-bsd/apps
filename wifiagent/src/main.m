/* WiFiAgent (com.apple.wifi.WiFiAgent): the Wi-Fi password sheet and the Wi-Fi banners.
 * What was measured (Mac VM, macOS 26.7.2, 2026-12-18; strings and the Localizable.loctable of the agent; `open` raised no window and the VM has no Wi-Fi
 * hardware): the agent serves entitled XPC requests JOIN, USER DID JOIN / CONFIRM JOIN / DISMISS JOIN UI (entitlement com.apple.private.wifi-ui.join-delegate) and
 * QUERY / SET / DELETE USER KEYCHAIN PASSWORD, plus notification delegates com.apple.wifi.usernotifications.{join,recommend,diagnostics,autohotspot}.  The loctable has
 * the alert texts kAirPortAlertPanelTimeoutTitle "Unable to join the network “%@”.", kAirPortAlertPanelNotFoundDescription "The network could not be found.",
 * kAirPortAlertPanelTimeoutCancel "Cancel" and the recommendation texts (kWiFiLoc*).  THE PASSWORD SHEET'S LAYOUT AND TEXT WERE NOT SEEN (the nib is MainMenu.nib
 * only, the sheet comes from CoreWLANKit); the sheet here follows what macOS shows from memory of its behaviour and is NOT a measurement.
 * Started as  WiFiAgent --ssid NAME [--security WPA2]  it asks for the password and joins through CoreWLAN (CWInterface associateToNetwork:password:); where there
 * is no Wi-Fi interface (a VM, or CoreWLAN without a driver) the sheet's Join is disabled and says so (kAirPortNoNetworkKey is not what the Mac says there: the
 * text is ours).  With --notice FAILED / NOTFOUND it shows the alert texts above.  The password is not stored in a keychain (QUERY / SET / DELETE not done).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <CoreWLAN/CoreWLAN.h>
#import "SystemBundle.h"

static NSString *T(NSString *k, NSString *fb) { return PearBundleString(@"/System/Library/CoreServices/WiFiAgent.app", @"Localizable", k, fb); }

@interface W : NSObject <NSApplicationDelegate> @property (strong) NSString *ssid; @end
@implementation W
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments; NSString *notice = nil;
	for (NSUInteger i = 1; i + 1 < a.count; i++) { if ([a[i] isEqual: @"--ssid"]) self.ssid = a[i + 1]; if ([a[i] isEqual: @"--notice"]) notice = a[i + 1]; }
	if (!self.ssid) { fprintf(stderr, "usage: WiFiAgent --ssid NAME [--notice FAILED|NOTFOUND]\n"); exit(2); }
	[NSApp activateIgnoringOtherApps: YES];
	if (notice) {
		NSAlert *al = [NSAlert new]; al.messageText = [NSString stringWithFormat: T(@"kAirPortAlertPanelTimeoutTitle", @"Unable to join the network “%@”."), self.ssid];
		if ([notice isEqual: @"NOTFOUND"]) al.informativeText = T(@"kAirPortAlertPanelNotFoundDescription", @"The network could not be found.");
		[al addButtonWithTitle: T(@"kAirPortAlertPanelTimeoutCancel", @"Cancel")]; [al runModal]; exit(0);
	}
	CWInterface *wifi = [[CWWiFiClient sharedWiFiClient] interface];
	NSAlert *al = [NSAlert new];
	al.messageText = [NSString stringWithFormat: @"The Wi-Fi network “%@” requires a password.", self.ssid];
	al.informativeText = wifi ? @"Enter the password to join this network." : @"This computer has no Wi-Fi interface, so the network cannot be joined.";
	NSButton *join = [al addButtonWithTitle: @"Join"]; [al addButtonWithTitle: T(@"kAirPortAlertPanelTimeoutCancel", @"Cancel")];
	join.enabled = wifi != nil;
	NSView *acc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 260, 24)];
	NSSecureTextField *f = [[NSSecureTextField alloc] initWithFrame: NSMakeRect(0, 0, 260, 24)]; f.placeholderString = @"Password"; [acc addSubview: f]; al.accessoryView = acc;
	[al layout]; [al.window makeFirstResponder: f];
	if ([al runModal] != NSAlertFirstButtonReturn) exit(1);
	NSError *err = nil; BOOL ok = NO;
	NSSet *nets = [wifi scanForNetworksWithName: self.ssid error: &err];
	CWNetwork *net = nets.anyObject;
	if (net) ok = [wifi associateToNetwork: net password: f.stringValue error: &err];
	if (!ok) {
		NSAlert *e = [NSAlert new]; e.messageText = [NSString stringWithFormat: T(@"kAirPortAlertPanelTimeoutTitle", @"Unable to join the network “%@”."), self.ssid];
		e.informativeText = net ? (err.localizedDescription ?: @"") : T(@"kAirPortAlertPanelNotFoundDescription", @"The network could not be found.");
		[e addButtonWithTitle: T(@"kAirPortAlertPanelTimeoutCancel", @"Cancel")]; [e runModal]; exit(1);
	}
	exit(0);
}
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; W *d = [W new]; app.delegate = d; [app run]; }
	return 0;
}
