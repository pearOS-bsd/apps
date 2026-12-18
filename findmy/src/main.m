/* FindIt (the Find My app, bundle id com.apple.findmy) as a program on the Mac's AppKit: the window of 1024 x 699, the floating
 * sidebar panel with the People, Devices and Items tabs and the signed-out page ("Sign In", a line of text, System Settings), the
 * map controls (map type, location, 3D, zoom, compass) on the right.  Frames from the accessibility tree and a screenshot of the
 * original on the Mac VM (2026-12-17).  The map is Apple's map service and the lists come from the account's location service:
 * we have no account service, so the lists are empty and the controls are dimmed.  The map is MapKit's own view (2026-12-18; it needs Apple's map service, so on pearOS it stays an empty field).
 * The wording of the signed-out page is ours.  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#import <MapKit/MapKit.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface FIFlip : NSView @end
@implementation FIFlip - (BOOL)isFlipped { return YES; } @end

@interface FIApp : NSObject <NSApplicationDelegate>
@end
@implementation FIApp { NSWindow *_win; NSSegmentedControl *_tabs; NSTextField *_head, *_text; NSView *_panel; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"FindIt", @{ @"Close": @"performClose:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(128, 800 - 30 - 699, 1024, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"FindIt"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(700, 400);
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around the sidebar's view.  The map colour is the split view's own layer (behind the panel too) */
	NSView *bg = [[FIFlip alloc] initWithFrame: NSMakeRect(0, 0, 724, 699)]; bg.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *sv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 300, 699)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; _panel = sv;
	NSSegmentedControl *tabs = [NSSegmentedControl segmentedControlWithLabels: @[@"People", @"Devices", @"Items"] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(tab:)]; tabs.selectedSegment = 0; tabs.segmentStyle = NSSegmentStyleCapsule; tabs.selectedSegmentBezelColor = NSColor.whiteColor; tabs.frame = NSMakeRect(10, 628, 272, 30); tabs.autoresizingMask = NSViewMinYMargin; [sv addSubview: tabs]; _tabs = tabs;
	_head = [NSTextField labelWithString: @"Sign In"]; _head.font = [NSFont systemFontOfSize: 20 weight: NSFontWeightBold]; _head.textColor = NSColor.labelColor; _head.alignment = NSTextAlignmentCenter; _head.frame = NSMakeRect(0, 330, 292, 26); _head.autoresizingMask = NSViewMinYMargin | NSViewMaxYMargin; [sv addSubview: _head];
	_text = [NSTextField wrappingLabelWithString: @""]; _text.font = [NSFont systemFontOfSize: 12]; _text.textColor = NSColor.labelColor; _text.alignment = NSTextAlignmentCenter; _text.frame = NSMakeRect(40, 282, 212, 34); _text.autoresizingMask = NSViewMinYMargin | NSViewMaxYMargin; [sv addSubview: _text];
	NSButton *ss = [NSButton buttonWithTitle: @"System Settings" target: self action: @selector(settings:)]; ss.bezelStyle = NSBezelStyleRounded; ss.controlSize = NSControlSizeSmall; ss.frame = NSMakeRect(86, 240, 120, 24); ss.autoresizingMask = NSViewMinYMargin | NSViewMaxYMargin; [sv addSubview: ss];
	[self tab: tabs];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = bg;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 240; si.maximumThickness = 340; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FITB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_win.contentViewController = svc; [_win setFrame: keep display: NO];
	svc.view.wantsLayer = YES; svc.view.layer.backgroundColor = [NSColor colorWithRed: 0.90 green: 0.93 blue: 0.95 alpha: 1].CGColor;
	/* the map: MapKit's own view (the original draws Apple's map the same way); the controls on it are drawn as the original's white pills */
	MKMapView *map = [[MKMapView alloc] initWithFrame: bg.bounds]; map.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [map setRegion: MKCoordinateRegionMake(CLLocationCoordinate2DMake(10, 15), MKCoordinateSpanMake(110, 140)) animated: NO]; [bg addSubview: map positioned: NSWindowBelow relativeTo: nil];
	/* map controls (dimmed: no map service) */
	NSView *ctl = [[FIFlip alloc] initWithFrame: NSMakeRect(724 - 8 - 112, 12, 112, 34)]; ctl.autoresizingMask = NSViewMinXMargin; ctl.wantsLayer = YES; ctl.layer.cornerRadius = 17; ctl.layer.backgroundColor = [NSColor colorWithWhite: 1 alpha: 0.55].CGColor; [bg addSubview: ctl];
	NSArray *syms = @[@"map", @"location", @"view.3d"]; for (NSInteger i = 0; i < 3; i++) { NSButton *b = [NSButton buttonWithImage: [NSImage pearSymbol: syms[i] accessibilityDescription: nil] target: nil action: NULL]; b.bordered = NO; b.enabled = NO; b.frame = NSMakeRect(i * 37, 4, 36, 26); [ctl addSubview: b]; }
	NSButton *zi = [NSButton buttonWithTitle: @"+" target: nil action: NULL]; zi.enabled = NO; zi.bezelStyle = NSBezelStyleCircular; zi.frame = NSMakeRect(724 - 60, 699 - 110, 44, 44); zi.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [bg addSubview: zi];
	NSButton *zo = [NSButton buttonWithTitle: @"−" target: nil action: NULL]; zo.enabled = NO; zo.bezelStyle = NSBezelStyleCircular; zo.frame = NSMakeRect(724 - 60, 699 - 66, 44, 44); zo.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [bg addSubview: zo];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
- (void)tab: (NSSegmentedControl *)s {
	NSArray *t = @[@"Start sharing your location with friends or family members.", @"Sign in to see your devices.", @"Sign in to see your items."]; _text.stringValue = t[s.selectedSegment];
}
- (void)settings: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"x-apple.systempreferences:com.apple.preferences.AppleIDPrefPane"]]; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; FIApp *d = [FIApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
