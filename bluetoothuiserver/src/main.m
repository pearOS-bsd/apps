/* BluetoothUIServer (com.apple.BluetoothUIServer): the windows of a Bluetooth pairing request.
 * LAYOUT MEASURED (Mac VM, macOS 26.7.2, 2026-12-18): the windows are the nibs of the Mac's own bundle, loaded at run time (common/SystemNib.h, nothing copied):
 *   JustWorksWindowController      panel 497 x 191 "Security Request": icon 64 x 64, "Connection Request from:" + device name, text, Cancel, Connect (default), "Ignore this device"
 *   NumericComparisonWindowController  window 515 x 262 "Security Request": the same plus the number to compare (133 x 43, "123456" in the nib)
 *   PasskeyWindowController        window 520 x 252 "Security Request" (passcode field, "Passcode:", Connect, Cancel, "Ignore this device"); its second panel 515 x 174
 *                                   "Pairing Request" (Pair / Cancel) and third panel 515 x 258 (type the passcode on the keyboard)
 *   InsecureDeviceWindowController panel 515 x 164 "Unsecured Bluetooth Connection Request": text with the device name (%@), Don't Allow, Allow
 * Where the bundle is missing (pearOS without Apple files) the same questions are asked with a plain NSAlert (layout NOT the original's).
 * Not measured: which controller shows when (the XPC requests of com.apple.bluetoothUIServer), the SMP variants, the failure windows.
 * Started as  BluetoothUIServer --mode justworks|passkey|compare|keyboard|insecure --device NAME [--code 123456]  .  The answer is written to standard output as
 * pairResponse=accept|reject;...  pearOS has no IOBluetooth / bluetoothd yet (planned, no code), so nothing is paired.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"
#import "SystemNib.h"

static NSString *const kApp = @"/System/Library/CoreServices/BluetoothUIServer.app";
static NSString *T(NSString *k, NSString *fb) { return PearBundleString(kApp, @"Localizable", k, fb); }

@interface H : NSObject @property (nonatomic) NSModalResponse answer; @end
@implementation H
- (void)pressed: (NSButton *)b {
	NSString *t = b.title;
	BOOL yes = [@[@"Connect", @"Pair", @"Allow", @"Send"] containsObject: t];
	self.answer = yes ? NSAlertFirstButtonReturn : NSAlertSecondButtonReturn; [NSApp stopModalWithCode: self.answer];
}
@end

static int RunNib(NSString *mode, NSString *dev, NSString *code) {
	NSString *nibName = [mode isEqual: @"justworks"] ? @"JustWorksWindowController" : [mode isEqual: @"compare"] ? @"NumericComparisonWindowController" : [mode isEqual: @"insecure"] ? @"InsecureDeviceWindowController" : @"PasskeyWindowController";
	NSArray *objs = PearSystemNib(kApp, nibName); NSWindow *w = nil;
	for (NSUInteger i = 0; (w = PearNibWindow(objs, i)) != nil; i++) {   /* PasskeyWindowController holds three windows, in no fixed order: pick by content */
		if (![nibName isEqual: @"PasskeyWindowController"]) break;
		BOOL secure = PearFind(w.contentView, [NSSecureTextField class], nil) != nil;
		BOOL typeIt = NO; for (NSView *v in w.contentView.subviews) if ([v isKindOfClass: [NSTextField class]] && [[(NSTextField *)v stringValue] containsString: @"type following passcode"]) typeIt = YES;
		if ([mode isEqual: @"passkey"] ? secure : [mode isEqual: @"keyboard"] ? typeIt : NO) break;
	}
	if (!w) return -1;
	H *h = [H new]; NSView *root = w.contentView; NSMutableArray<NSTextField *> *ph = [NSMutableArray array]; __block NSTextField *fromLabel = nil;
	PearWalk(root, ^(NSView *v) {
		if ([v isKindOfClass: [NSButton class]] && ![[(NSButton *)v title] isEqual: @"Ignore this device"] && [(NSButton *)v bezelStyle] != 0 && ((NSButton *)v).title.length) { ((NSButton *)v).target = h; ((NSButton *)v).action = @selector(pressed:); }
		if (![v isKindOfClass: [NSTextField class]]) return;
		NSTextField *f = (NSTextField *)v; NSString *s = f.stringValue;
		if ([s containsString: @"from:"]) fromLabel = f;
		if ([s isEqual: @"123456"]) f.stringValue = code;
		else if ([s hasPrefix: @"<"] && [s hasSuffix: @">"] && ![s isEqual: @"<Loc>"]) [ph addObject: f];
		else if ([s isEqual: @"<Loc>"]) f.stringValue = @"";
		else if ([s containsString: @"%@"]) f.stringValue = [s stringByReplacingOccurrencesOfString: @"%@" withString: dev];
	});
	for (NSTextField *f in ph) {   /* the placeholder on the row of "...from:" is the device name, any other one the passcode to type */
		BOOL row = fromLabel && fabs(NSMidY(f.frame) - NSMidY(fromLabel.frame)) < 8;
		f.stringValue = (row || ph.count == 1) ? dev : code;
	}
	for (NSView *v in root.subviews) if ([v isKindOfClass: [NSProgressIndicator class]]) v.hidden = YES;
	[w center]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSModalResponse r = [NSApp runModalForWindow: w];
	NSSecureTextField *sf = PearFind(root, [NSSecureTextField class], nil); NSButton *ig = PearFind(root, [NSButton class], @"Ignore this device");
	BOOL accept = [mode isEqual: @"keyboard"] ? NO : r == NSAlertFirstButtonReturn;
	printf("pairResponse=%s;mode=%s;device=%s;layout=nib", accept ? "accept" : "reject", mode.UTF8String, dev.UTF8String);
	if (sf && accept) printf(";passkey=%s", sf.stringValue.UTF8String);
	if (ig && ig.state == NSControlStateValueOn) printf(";ignore=1");
	printf("\n"); fflush(stdout); return accept ? 0 : 1;
}

static int RunFallback(NSString *mode, NSString *dev, NSString *code) {
	NSAlert *al = [NSAlert new]; NSTextField *field = nil; NSString *from = [NSString stringWithFormat: @"Pairing request from: %@", dev];
	al.icon = [NSImage imageNamed: NSImageNameBluetoothTemplate];
	if ([mode isEqual: @"insecure"]) {
		al.messageText = T(@"kBTUIServerInsecureHandlingTitle", @"Unsecured Bluetooth Pairing Request");
		al.informativeText = [NSString stringWithFormat: T(@"kBTUIServerInsecureDeviceTextField", @"%@ is trying to connect using an unsecured Bluetooth connection. Unsecured Bluetooth accessories can be used to control your computer or gain access to your data."), dev];
		[al addButtonWithTitle: @"Don’t Allow"]; [al addButtonWithTitle: @"Allow"];
	} else if ([mode isEqual: @"passkey"]) {
		al.messageText = @"Security Request"; al.informativeText = [from stringByAppendingString: @"\n\nPlease enter a passcode to use with this device."];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: @"Cancel"];
		field = [[NSSecureTextField alloc] initWithFrame: NSMakeRect(0, 0, 200, 24)]; al.accessoryView = field;
	} else if ([mode isEqual: @"keyboard"]) {
		al.messageText = @"Security Request"; al.informativeText = [from stringByAppendingFormat: @"\n\nPlease type following passcode on the keyboard followed by the Return key:\n\n%@", code]; [al addButtonWithTitle: @"Cancel"];
	} else if ([mode isEqual: @"compare"]) {
		al.messageText = @"Security Request"; al.informativeText = [from stringByAppendingFormat: @"\n\nMake sure the number below matches the number on that device.\n\n%@", code];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: @"Cancel"];
	} else {
		al.messageText = @"Security Request"; al.informativeText = [from stringByAppendingString: @"\n\nTo connect to the device, click Connect to complete the connection process.\n\nTo reject the connection with the device, click Cancel."];
		[al addButtonWithTitle: @"Connect"]; [al addButtonWithTitle: @"Cancel"];
	}
	[NSApp activateIgnoringOtherApps: YES]; NSModalResponse r = [al runModal];
	BOOL accept = [mode isEqual: @"insecure"] ? r == NSAlertSecondButtonReturn : ([mode isEqual: @"keyboard"] ? NO : r == NSAlertFirstButtonReturn);
	printf("pairResponse=%s;mode=%s;device=%s;layout=fallback", accept ? "accept" : "reject", mode.UTF8String, dev.UTF8String);
	if (field && accept) printf(";passkey=%s", field.stringValue.UTF8String);
	printf("\n"); fflush(stdout); return accept ? 0 : 1;
}

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *mode = @"justworks", *dev = @"Device", *code = @"123456";
		for (int i = 1; i + 1 < argc; i++) { if (!strcmp(argv[i], "--mode")) mode = @(argv[i + 1]); if (!strcmp(argv[i], "--device")) dev = @(argv[i + 1]); if (!strcmp(argv[i], "--code")) code = @(argv[i + 1]); }
		int rc = RunNib(mode, dev, code); if (rc < 0) rc = RunFallback(mode, dev, code);
		return rc;
	}
}
