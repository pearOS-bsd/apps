/* Expansion Slot Utility (com.apple.ExpansionSlotUtility 2.0) as a program on the Mac's AppKit.  The original advises on the PCIe slots of the Mac Pro
 * models it knows (its VideoCardTable); on every other machine, the pearOS ones included, it shows one alert and quits.  That alert is what this
 * program does (observed on the Mac VM, macOS 26.7.2, 2026-12-18: window 260 x 218, caution icon with the app icon on its corner, bold
 * "Expansion Slot Utility", "Expansion Slot Utility is not intended to run on this system.", one button "Quit"; menu bar: Expansion Slot Utility, File with
 * Page Setup... and Print...).  The slot panels are not written: no machine here has them.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("expansionslotutility selftest ok"); return 0; }
		NSString *n = @"Expansion Slot Utility";
		NSMenu *bar = [NSMenu new]; NSMenuItem *ai = [bar addItemWithTitle: n action: nil keyEquivalent: @""]; NSMenu *am = [[NSMenu alloc] initWithTitle: n]; ai.submenu = am;
		[am addItemWithTitle: [@"About " stringByAppendingString: n] action: @selector(orderFrontStandardAboutPanel:) keyEquivalent: @""]; [am addItem: NSMenuItem.separatorItem];
		[am addItemWithTitle: [@"Hide " stringByAppendingString: n] action: @selector(hide:) keyEquivalent: @"h"];
		NSMenuItem *ho = [am addItemWithTitle: @"Hide Others" action: @selector(hideOtherApplications:) keyEquivalent: @"h"]; ho.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
		[am addItemWithTitle: @"Show All" action: @selector(unhideAllApplications:) keyEquivalent: @""]; [am addItem: NSMenuItem.separatorItem];
		[am addItemWithTitle: [@"Quit " stringByAppendingString: n] action: @selector(terminate:) keyEquivalent: @"q"];
		NSMenuItem *fi = [bar addItemWithTitle: @"File" action: nil keyEquivalent: @""]; NSMenu *fm = [[NSMenu alloc] initWithTitle: @"File"]; fi.submenu = fm;
		NSMenuItem *ps = [fm addItemWithTitle: @"Page Setup…" action: @selector(runPageLayout:) keyEquivalent: @"P"]; ps.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
		[fm addItemWithTitle: @"Print…" action: @selector(print:) keyEquivalent: @"p"];
		app.mainMenu = bar;
		[app activateIgnoringOtherApps: YES];
		NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleWarning;
		a.messageText = n; a.informativeText = @"Expansion Slot Utility is not intended to run on this system.";
		NSImage *cau = [NSImage imageNamed: NSImageNameCaution], *appIcon = NSApp.applicationIconImage; NSImage *ic = [[NSImage alloc] initWithSize: NSMakeSize(64, 64)];
		[ic lockFocus]; [cau drawInRect: NSMakeRect(0, 0, 64, 64)]; [appIcon drawInRect: NSMakeRect(32, 0, 32, 32)]; [ic unlockFocus]; a.icon = ic;
		[a addButtonWithTitle: @"Quit"];
		[a runModal];
	}
	return 0;
}
