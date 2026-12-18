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

/* our own windows with the geometry of the Mac's nibs (measured on the Mac VM; the texts are ours).  The place of the passcode in the keyboard window and the
 * Cancel button there were not in the part of the nib read, they are GUESSED. */
static NSWindow *OwnWindow(NSString *mode) {
	NSString *I = @"i|%@|bluetooth"; (void)I;
	if ([mode isEqual: @"justworks"]) return PearFallbackWindow(@"Security Request", NSMakeSize(497, 159), NSWindowStyleMaskTitled, @[
		@"db|398,12,86,32|Connect", @"b|306,12,89,32|Cancel", @"l|97,128,173,16|Connection Request from:", @"i|24,80,64,64|wave.3.right.circle", @"l|269,128,116,16|<Do Not Localize>",
		@"lw|97,47,382,66|To connect to the device, click Connect to complete the connection process.\n\nTo reject the connection with the device, click Cancel.", @"c|18,21,134,18|Ignore this device"]);
	if ([mode isEqual: @"compare"]) return PearFallbackWindow(@"Security Request", NSMakeSize(515, 231), NSWindowStyleMaskTitled, @[
		@"db|411,13,91,32|Connect", @"b|322,13,91,32|Cancel", @"l|90,191,173,16|Connection Request from:", @"i|20,143,64,64|wave.3.right.circle", @"big|191,48,133,43|123456", @"l|267,191,116,16|<Do Not Localize>",
		@"c|18,19,134,22|Ignore this device", @"lw|90,99,407,84|To connect to the device, make sure the number below matches the number on that device.\n\nIf the number matches, click Connect to complete the connection process.\n\nIf the number doesn’t match, click Cancel."]);
	if ([mode isEqual: @"insecure"]) return PearFallbackWindow(@"Unsecured Bluetooth Connection Request", NSMakeSize(515, 132), NSWindowStyleMaskTitled, @[
		@"db|402,12,100,32|Allow", @"b|296,12,103,32|Don’t Allow", @"i|24,53,64,64|wave.3.right.circle", @"lw|94,48,403,69|%@ is trying to connect using an insecure Bluetooth connection.\nInsecure Bluetooth accessories can be used to control your computer or gain access to your data."]);
	if ([mode isEqual: @"keyboard"]) return PearFallbackWindow(@"Pairing Request", NSMakeSize(515, 226), NSWindowStyleMaskTitled, @[
		@"lw|90,153,407,28|Please type following passcode on the keyboard followed by the Return key:", @"l|90,189,147,17|Pairing Request from:", @"l|241,189,256,17|<Do Not Localize>", @"i|20,142,64,64|wave.3.right.circle",
		@"big|191,100,133,43|123456", @"b|414,13,88,32|Cancel", @"p|157,23,16,16|hidden"]);
	return PearFallbackWindow(@"Security Request", NSMakeSize(520, 224), NSWindowStyleMaskTitled, @[   /* passkey */
		@"b|421,13,86,32|Connect", @"b|337,13,86,32|Cancel", @"l|142,183,360,17|< DO NOT LOC >", @"i|20,136,64,64|wave.3.right.circle", @"p|159,22,16,16|hidden",
		@"lw|90,92,412,84|Please enter a passcode to use with this device.\n\nTo complete connection with another Bluetooth device you need to enter a passcode. Passcodes are only used once, and they do not need to be remembered.",
		@"l|148,63,65,17|Passcode:", @"s|219,61,151,22|", @"c|18,21,135,18|Ignore this device"]);
}

static BOOL gOwn;
static int RunNib(NSString *mode, NSString *dev, NSString *code) {
	NSString *nibName = [mode isEqual: @"justworks"] ? @"JustWorksWindowController" : [mode isEqual: @"compare"] ? @"NumericComparisonWindowController" : [mode isEqual: @"insecure"] ? @"InsecureDeviceWindowController" : @"PasskeyWindowController";
	NSArray *objs = PearSystemNib(kApp, nibName); NSWindow *w = nil;
	for (NSUInteger i = 0; (w = PearNibWindow(objs, i)) != nil; i++) {   /* PasskeyWindowController holds three windows, in no fixed order: pick by content */
		if (![nibName isEqual: @"PasskeyWindowController"]) break;
		BOOL secure = PearFind(w.contentView, [NSSecureTextField class], nil) != nil;
		BOOL typeIt = NO; for (NSView *v in w.contentView.subviews) if ([v isKindOfClass: [NSTextField class]] && [[(NSTextField *)v stringValue] containsString: @"type following passcode"]) typeIt = YES;
		if ([mode isEqual: @"passkey"] ? secure : [mode isEqual: @"keyboard"] ? typeIt : NO) break;
	}
	if (!w) { w = OwnWindow(mode); gOwn = YES; }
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
	printf("pairResponse=%s;mode=%s;device=%s;layout=%s", accept ? "accept" : "reject", mode.UTF8String, dev.UTF8String, gOwn ? "own" : "nib");
	if (sf && accept) printf(";passkey=%s", sf.stringValue.UTF8String);
	if (ig && ig.state == NSControlStateValueOn) printf(";ignore=1");
	printf("\n"); fflush(stdout); return accept ? 0 : 1;
}

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *mode = @"justworks", *dev = @"Device", *code = @"123456";
		for (int i = 1; i + 1 < argc; i++) { if (!strcmp(argv[i], "--mode")) mode = @(argv[i + 1]); if (!strcmp(argv[i], "--device")) dev = @(argv[i + 1]); if (!strcmp(argv[i], "--code")) code = @(argv[i + 1]); }
		return RunNib(mode, dev, code);
	}
}
