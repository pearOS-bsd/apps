/* BluetoothUIServer (com.apple.BluetoothUIServer): the windows of a Bluetooth pairing request.
 * What was measured (Mac VM, macOS 26.7.2, 2026-12-18; resources and strings of the bundle; `open` raised no window, no Bluetooth controller on the VM):
 * window controllers PasskeyWindowController(SMP), JustWorksWindowController(SMP), NumericComparisonWindowController(SMP), InsecureDeviceWindowController, each with a
 * loctable of nib strings; Localizable.loctable keys kBTUIServerInsecureHandlingTitle "Unsecured Bluetooth Pairing Request",
 * kBTUIServerInsecureHandlingInformativeText "%@ is trying to pair using an unsecured Bluetooth connection", kBTUIServerInsecureDeviceTextField, ...ActionButtonTitle "Don't Allow",
 * ...OtherButtonTitle "Allow", kBTUIServerJustWorksTextField "To connect to the device, click Connect to complete the connection process.\n\nTo reject connection to the
 * device, click Cancel.", kBTUIServerFailedTitle "Connection to this device was unsuccessful."; the nib strings exist only in non-English loctables of the bundle, so
 * THE LAYOUT OF THE FOUR WINDOWS AND THEIR ENGLISH NIB TEXTS WERE NOT SEEN; the windows below follow the Hebrew / Korean nib strings' structure (a text, the device name
 * under "Pairing request from:", a passkey field "Passkey:" or the number to compare, Connect and Cancel, "Ignore this device") with English wording written here.
 * Started as  BluetoothUIServer --mode justworks|passkey|compare|keyboard|insecure --device NAME [--code 123456]  .  The answer (the typed passkey, connect / cancel,
 * allow / don't allow) is written to standard output as  pairResponse=...;  pearOS has no IOBluetooth / bluetoothd yet (planned, no code) so nothing is paired: that
 * is the honest state, the Mach service com.apple.bluetoothUIServer and the pairing itself are not served.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"

static NSString *T(NSString *k, NSString *fb) { return PearBundleString(@"/System/Library/CoreServices/BluetoothUIServer.app", @"Localizable", k, fb); }

@interface B : NSObject <NSApplicationDelegate> @end
@implementation B
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSArray *a = NSProcessInfo.processInfo.arguments; NSString *mode = @"justworks", *dev = @"Device", *code = @"123456";
	for (NSUInteger i = 1; i + 1 < a.count; i++) { if ([a[i] isEqual: @"--mode"]) mode = a[i + 1]; if ([a[i] isEqual: @"--device"]) dev = a[i + 1]; if ([a[i] isEqual: @"--code"]) code = a[i + 1]; }
	NSAlert *al = [NSAlert new]; NSTextField *field = nil; NSModalResponse ok = NSAlertFirstButtonReturn;
	al.icon = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/BluetoothUIServer.app/Contents/Resources/ServerBluetoothLogo.icns"] ?: [NSImage imageNamed: NSImageNameBluetoothTemplate];
	NSString *from = [NSString stringWithFormat: @"Pairing request from: %@", dev];
	if ([mode isEqual: @"insecure"]) {
		al.messageText = T(@"kBTUIServerInsecureHandlingTitle", @"Unsecured Bluetooth Pairing Request");
		al.informativeText = [NSString stringWithFormat: T(@"kBTUIServerInsecureDeviceTextField", @"%@ is trying to connect using an unsecured Bluetooth connection. Unsecured Bluetooth accessories can be used to control your computer or gain access to your data."), dev];
		[al addButtonWithTitle: T(@"kBTUIServerInsecureHandlingActionButtonTitle", @"Don’t Allow")]; [al addButtonWithTitle: T(@"kBTUIServerInsecureHandlingOtherButtonTitle", @"Allow")];
	} else if ([mode isEqual: @"passkey"]) {
		al.messageText = @"Bluetooth Security Request";
		al.informativeText = [from stringByAppendingString: @"\n\nPlease enter a passkey for use with this device. To complete connecting to the Bluetooth device you must enter a passkey. Passkeys for Bluetooth devices are usually 4 digits, but can be longer."];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: T(@"kBTUIServerCancelButton", @"Cancel")];
		field = [[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)]; field.placeholderString = @"Passkey"; al.accessoryView = field;
	} else if ([mode isEqual: @"keyboard"]) {
		al.messageText = @"Bluetooth Security Request";
		al.informativeText = [from stringByAppendingFormat: @"\n\nPlease type the following passkey on the keyboard, and then press Return:\n\n%@", code];
		[al addButtonWithTitle: T(@"kBTUIServerCancelButton", @"Cancel")];
	} else if ([mode isEqual: @"compare"]) {
		al.messageText = @"Bluetooth Security Request";
		al.informativeText = [from stringByAppendingFormat: @"\n\nTo connect to the device, make sure the number below matches the number on the device.\n\nIf the numbers match, click Connect to complete the connection process.\n\n%@", code];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: T(@"kBTUIServerCancelButton", @"Cancel")];
	} else {
		al.messageText = @"Bluetooth Security Request";
		al.informativeText = [from stringByAppendingString: @"\n\n" "To connect to the device, click Connect to complete the connection process.\n\nTo reject connection to the device, click Cancel."];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: T(@"kBTUIServerCancelButton", @"Cancel")];
	}
	[NSApp activateIgnoringOtherApps: YES];
	NSModalResponse r = [al runModal];
	BOOL accept = [mode isEqual: @"insecure"] ? r == NSAlertSecondButtonReturn : ([mode isEqual: @"keyboard"] ? NO : r == ok);
	printf("pairResponse=%s;mode=%s;device=%s", accept ? "accept" : "reject", mode.UTF8String, dev.UTF8String);
	if (field && accept) printf(";passkey=%s", field.stringValue.UTF8String);
	printf("\n"); fflush(stdout); exit(accept ? 0 : 1);
}
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory; B *d = [B new]; app.delegate = d; [app run]; }
	return 0;
}
