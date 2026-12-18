/* Bluetooth File Exchange (com.apple.BluetoothFileExchange 9.0 / 1) on the Mac's AppKit and IOBluetooth.  Measured on the Mac VM (macOS 26.7.2, the VM has
 * no Bluetooth controller, power state off): the program opens one alert, 481 x 165, "Bluetooth Hardware is Off" / "In order to use this application, the
 * Bluetooth hardware must be on. Do you want to turn it on?" with Leave Bluetooth Off and Turn Bluetooth On, and its menus Send File..., Browse Device...,
 * Close, Close All, Settings... are all disabled.  Ours asks the controller's power state (IOBluetoothPreferenceGetControllerPowerState) and does the
 * same; Turn Bluetooth On sets it (IOBluetoothPreferenceSetControllerPowerState).  With the controller on the original's menus enable Send File and
 * Browse Device: those are not written (they need a paired device to compare with), the items stay disabled.
 * Written for pearOS (docs/development/apps/bluetoothfileexchange.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/QuickMenu.h"

extern int IOBluetoothPreferenceGetControllerPowerState(void);
extern void IOBluetoothPreferenceSetControllerPowerState(int state);

@interface BTApp : NSObject <NSApplicationDelegate> @property (strong) NSPanel *panel; @end
@implementation BTApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Bluetooth File Exchange", @[ @[ @"File", @"Send File…", @"Browse Device…", @"-", @"Close", @"Close All" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a" ] ], @"Bluetooth Help", self);
	if (IOBluetoothPreferenceGetControllerPowerState()) return; dispatch_async(dispatch_get_main_queue(), ^{ [self askPower]; }); }
- (void)askPower {
	[NSApp activateIgnoringOtherApps: YES];
	NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 481, 165) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; p.releasedWhenClosed = NO; self.panel = p; NSView *c = p.contentView;
	NSImageView *iv = [NSImageView imageViewWithImage: NSApp.applicationIconImage]; iv.frame = NSMakeRect(24, 56, 64, 64); [c addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: @"Bluetooth Hardware is Off"]; t.font = [NSFont boldSystemFontOfSize: 13]; t.frame = NSMakeRect(104, 98, 360, 17); [c addSubview: t];
	NSTextField *m = [NSTextField wrappingLabelWithString: @"In order to use this application, the Bluetooth hardware must be on. Do you want to turn it on?"]; m.font = [NSFont systemFontOfSize: 11]; m.frame = NSMakeRect(104, 54, 360, 40); [c addSubview: m];
	NSButton *off = [NSButton buttonWithTitle: @"Leave Bluetooth Off" target: self action: @selector(leaveOff:)]; off.frame = NSMakeRect(152, 14, 151, 32); [c addSubview: off];
	NSButton *on = [NSButton buttonWithTitle: @"Turn Bluetooth On" target: self action: @selector(turnOn:)]; on.frame = NSMakeRect(312, 14, 153, 32); on.keyEquivalent = @"\r"; [c addSubview: on];
	NSRect sf = NSScreen.screens[0].frame; [p setFrame: NSMakeRect(319, NSMaxY(sf) - 417 - 165, 481, 165) display: YES]; [p makeKeyAndOrderFront: nil];
}
- (void)leaveOff: (id)s { [NSApp terminate: nil]; }
- (void)turnOn: (id)s { IOBluetoothPreferenceSetControllerPowerState(1); [self.panel close]; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("bluetooth power state: %d\n", IOBluetoothPreferenceGetControllerPowerState()); return 0; }
		NSApplication *a = NSApplication.sharedApplication; BTApp *d = [BTApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a run];
	}
	return 0;
}
