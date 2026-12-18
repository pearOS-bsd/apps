/* BluetoothUIServer (com.apple.BluetoothUIServer): the windows of a Bluetooth pairing request.
 * LAYOUT MEASURED (Mac VM, macOS 26.7.2, 2026-12-19) by walking the live view tree of the nibs of the Mac's own bundle; the result is OUR data file layout/BluetoothUIServer.json
 * (frames, classes, texts as shown, fonts, key equivalents; no Apple nib or picture), built into windows by common/PearLayout.h.  Windows (content size):
 *   justworks  497 x 159 "Security Request": icon 64 x 64, "Connection Request from:" + device name, text, Cancel, Connect (default), "Ignore this device"
 *   compare    515 x 231 "Security Request": the same plus the number to compare (133 x 43, 36 pt, "123456" in the nib)
 *   passkey    520 x 224 "Security Request" (passcode field, "Passcode:", Connect, Cancel, "Ignore this device")
 *   pair       515 x 142 "Pairing Request" (Pair / Cancel); keyboard 515 x 226 "Pairing Request" (type the passcode on the keyboard, Cancel)
 *   insecure   515 x 132 "Unsecured Bluetooth Connection Request": text with the device name (%@), Don't Allow, Allow
 * Dev switch: PEAR_APPLE_RESOURCES=1 loads the nib of the Mac's bundle instead (common/SystemNib.h) to compare; the output then says layout=nib, else layout=own.
 * Not measured: which controller shows when (the XPC requests of com.apple.bluetoothUIServer), the SMP variants, the failure windows.
 * Started as  BluetoothUIServer --mode justworks|passkey|compare|keyboard|insecure --device NAME [--code 123456]  .  The answer is written to standard output as
 * pairResponse=accept|reject;...  pearOS has no IOBluetooth / bluetoothd yet (planned, no code), so nothing is paired.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"
#import "SystemNib.h"
#import "PearLayout.h"

static NSString *const kApp = @"/System/Library/CoreServices/BluetoothUIServer.app";

@interface H : NSObject @property (nonatomic) NSModalResponse answer; @end
@implementation H
- (void)pressed: (NSButton *)b {
	NSString *t = b.title;
	BOOL yes = [@[@"Connect", @"Pair", @"Allow", @"Send"] containsObject: t];
	self.answer = yes ? NSAlertFirstButtonReturn : NSAlertSecondButtonReturn; [NSApp stopModalWithCode: self.answer];
}
@end

/* the window of `mode` from the Mac's nib (dev comparison only) */
static NSWindow *AppleWindow(NSString *mode) {
	NSString *nibName = [mode isEqual: @"justworks"] ? @"JustWorksWindowController" : [mode isEqual: @"compare"] ? @"NumericComparisonWindowController" : [mode isEqual: @"insecure"] ? @"InsecureDeviceWindowController" : @"PasskeyWindowController";
	NSArray *objs = PearSystemNib(kApp, nibName); NSWindow *w = nil;
	for (NSUInteger i = 0; (w = PearNibWindow(objs, i)) != nil; i++) {   /* PasskeyWindowController holds three windows, in no fixed order: pick by content */
		if (![nibName isEqual: @"PasskeyWindowController"]) break;
		BOOL secure = PearFind(w.contentView, [NSSecureTextField class], nil) != nil;
		BOOL typeIt = NO; for (NSView *v in w.contentView.subviews) if ([v isKindOfClass: [NSTextField class]] && [[(NSTextField *)v stringValue] containsString: @"type following passcode"]) typeIt = YES;
		if ([mode isEqual: @"passkey"] ? secure : [mode isEqual: @"keyboard"] ? typeIt : NO) break;
	}
	return w;
}
/* the window of `mode` from OUR layout file; "pair" is the Pair / Cancel request that has no mode name of its own here */
static NSWindow *OwnWindow(NSString *mode) {
	NSDictionary *L = PearLayoutLoad(@"BluetoothUIServer");
	return PearLayoutWindow(L, [@[@"justworks", @"compare", @"insecure", @"passkey", @"keyboard", @"pair"] containsObject: mode] ? mode : @"passkey", nil);
}

static BOOL gOwn;
static int RunNib(NSString *mode, NSString *dev, NSString *code) {
	NSWindow *w = PearAppleResources() ? AppleWindow(mode) : nil;
	if (!w) { w = OwnWindow(mode); gOwn = YES; }
	if (!w) { fprintf(stderr, "BluetoothUIServer: layout/BluetoothUIServer.json not found\n"); return 3; }
	H *h = [H new]; NSView *root = w.contentView; NSMutableArray<NSTextField *> *ph = [NSMutableArray array]; __block NSTextField *fromLabel = nil, *locLabel = nil;
	PearWalk(root, ^(NSView *v) {
		if ([v isKindOfClass: [NSButton class]] && ![[(NSButton *)v title] isEqual: @"Ignore this device"] && [(NSButton *)v bezelStyle] != 0 && ((NSButton *)v).title.length) { ((NSButton *)v).target = h; ((NSButton *)v).action = @selector(pressed:); }
		if (![v isKindOfClass: [NSTextField class]]) return;
		NSTextField *f = (NSTextField *)v; NSString *s = f.stringValue;
		if ([s containsString: @"from:"]) fromLabel = f;
		if ([s isEqual: @"123456"]) f.stringValue = code;
		else if ([s hasPrefix: @"<"] && [s hasSuffix: @">"] && ![s isEqual: @"<Loc>"] && ![s hasPrefix: @"<<"]) [ph addObject: f];
		else if ([s isEqual: @"<Loc>"]) { f.stringValue = @""; locLabel = f; }
		else if ([s containsString: @"%@"]) {   /* the nib's text carries a "do not localize" tag, a literal \n and a stray quote */
			s = [s stringByReplacingOccurrencesOfString: @"<<Do not localize>>" withString: @""]; s = [s stringByReplacingOccurrencesOfString: @" \\n" withString: @"\n"];
			if ([s hasSuffix: @"\""]) s = [s substringToIndex: s.length - 1];
			f.stringValue = [s stringByReplacingOccurrencesOfString: @"%@" withString: dev];
		}
	});
	for (NSTextField *f in ph) {   /* the placeholder on the row of "...from:" is the device name, any other one the passcode to type */
		BOOL row = fromLabel && fabs(NSMidY(f.frame) - NSMidY(fromLabel.frame)) < 8;
		f.stringValue = (row || ph.count == 1) ? dev : code;
		NSRect r = f.frame;
		if (locLabel && fabs(NSMidY(locLabel.frame) - NSMidY(r)) < 8) {   /* the emptied "<Loc>" label keeps 4 points and the name follows it 4 points on, to the right edge (as Apple's auto layout puts it) */
			NSRect lf = locLabel.frame; CGFloat right = NSMaxX(r); lf.size.width = 4; locLabel.frame = lf; r.origin.x = NSMaxX(lf) + 4; r.size.width = right - r.origin.x;
		} else if (NSMaxX(r) < NSWidth(root.frame) - 24) r.size.width = ceil([f.cell cellSizeForBounds: NSMakeRect(0, 0, 10000, r.size.height)].width);   /* a one-line label is as wide as its text, unless it runs to the right margin */
		f.frame = r;
	}
	for (NSView *v in root.subviews) if ([v isKindOfClass: [NSProgressIndicator class]]) v.hidden = YES;
	[w center]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; PearDumpTree(w);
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
