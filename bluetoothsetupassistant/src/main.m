/* BluetoothSetupAssistant (com.apple.BluetoothSetupAssistant): the assistant that pairs a keyboard, mouse or trackpad.
 * LAYOUT MEASURED FROM THE BUNDLE (Mac VM, macOS 26.7.2, 2026-12-18): the nibs of the Mac's own bundle, loaded at run time (common/SystemNib.h): MainWindowController, window
 * "Bluetooth Setup Assistant" 707 x 477 (content 707 x 445): a picture on the left (284 x 343 at (-36, 63)), a box 515 x 469 at (192, 0) holding a panel title
 * ("<Panel Name>", 458 x 16) over a sub-panel box 452 x 323, and the buttons "Passkey Options…" (177 x 32, hidden), "Go Back" (93 x 32) and "Continue" (98 x 32, default);
 * a second panel "Passcode Options" 450 x 352 (a radio matrix: automatically generate a passcode / use a specific passcode (field "0000") / do not use a passcode, OK, Cancel);
 * AutoPairWindowController.  Where the bundle is missing our own window with the same geometry is drawn.
 * NOT measured: the panels' contents and the order of the steps (they are built by the Mac's code: "<Panel Name>" is a placeholder in the nib), the texts of
 * the Localizable.loctable keys (kPair_*), the Mach service com.apple.btsa.  pearOS has no IOBluetooth / bluetoothd, so no device is ever found: the window
 * says so and Continue stays disabled; that sentence is ours, not Apple's.
 * UPDATE 2026-12-19: the window is built from OUR layout/BluetoothSetupAssistant.json (common/PearLayout.h); the Mac's nib is read only with PEAR_APPLE_RESOURCES=1 (dev comparison).  See README.md.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemNib.h"
#import "PearLayout.h"

static NSString *const kApp = @"/System/Library/CoreServices/BluetoothSetupAssistant.app";

@interface B : NSObject <NSApplicationDelegate> @end
@implementation B
- (void)back: (id)s { [NSApp terminate: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = nil; BOOL own = NO;
	if (PearAppleResources()) for (id o in PearSystemNib(kApp, @"MainWindowController")) if ([o isKindOfClass: [NSWindow class]] && NSWidth([o frame]) > 600) w = o;   /* dev comparison only */
	if (!w) {   /* OUR window from layout/BluetoothSetupAssistant.json (707 x 445 content: the picture, the box with the panel title, Passkey Options, Go Back, Continue) */
		w = PearLayoutWindow(PearLayoutLoad(@"BluetoothSetupAssistant"), @"main", nil); own = YES;
		if (!w) { fprintf(stderr, "BluetoothSetupAssistant: layout/BluetoothSetupAssistant.json not found\n"); exit(3); }
	}
	NSButton *back = PearFind(w.contentView, [NSButton class], @"Go Back"), *cont = PearFind(w.contentView, [NSButton class], @"Continue"), *pk = PearFind(w.contentView, [NSButton class], @"Passkey Options…");
	back.target = self; back.action = @selector(back:); cont.enabled = NO; pk.hidden = YES;
	if (own) PearWalk(w.contentView, ^(NSView *v) { if ([v isKindOfClass: [NSTextField class]] && [[(NSTextField *)v stringValue] hasPrefix: @"<Panel Name>"]) [(NSTextField *)v setStringValue: @""]; });   /* the nib's placeholder: the Mac's code fills in the panel title */
	NSTextField *msg = [NSTextField wrappingLabelWithString: @"No Bluetooth controller was found on this computer, so no device can be set up."];   /* ours */
	msg.frame = NSMakeRect(220, 250, 440, 40); [w.contentView addSubview: msg];
	if (own) fprintf(stderr, "BluetoothSetupAssistant: layout=own\n");
	[w center]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; PearDumpTree(w);
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool { NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; B *d = [B new]; app.delegate = d; [app run]; }
	return 0;
}
