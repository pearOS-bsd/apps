/* Magnifier (com.apple.Magnifier) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-18, a Mac with no camera): a 900 x 450 window at (190,155) titled "Untitled", a sidebar
 * with a "Live" tile and a round capture button, an inspector-toggle button at the right of the toolbar, and in the content the camera glyph
 * with "No cameras found".  Menus: Magnifier, File, Edit, View, Camera, Image, Window, Help (MenuSpecData.h, read with the accessibility API).
 * Real behaviour: the cameras are the AVFoundation video devices; with none the content says "No cameras found" as the original does; with one the
 * live picture is shown.  Not written: capture, the image adjustments and filters, detection mode (their menu items are disabled).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface MGFlip : NSView @end
@implementation MGFlip - (BOOL)isFlipped { return YES; } @end

@interface MGSide : NSViewController @end
@implementation MGSide
- (void)loadView {
	NSView *v = [MGFlip new]; v.frame = NSMakeRect(0, 0, 180, 450); self.view = v;
	NSView *tile = [MGFlip new]; tile.wantsLayer = YES; tile.layer.cornerRadius = 14; tile.layer.backgroundColor = [NSColor systemBlueColor].CGColor; tile.frame = NSMakeRect(18, 52, 146, 102); [v addSubview: tile];
	NSView *inner = [MGFlip new]; inner.wantsLayer = YES; inner.layer.cornerRadius = 10; inner.layer.backgroundColor = NSColor.whiteColor.CGColor; inner.frame = NSMakeRect(7, 7, 132, 72); [tile addSubview: inner];
	NSProgressIndicator *p = [NSProgressIndicator new]; p.style = NSProgressIndicatorStyleSpinning; p.controlSize = NSControlSizeRegular; p.frame = NSMakeRect(50, 20, 32, 32); [inner addSubview: p]; [p startAnimation: nil];
	NSTextField *t = [NSTextField labelWithString: @"Live"]; t.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; t.textColor = NSColor.whiteColor; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(0, 82, 146, 14); [tile addSubview: t];
	NSButton *cap = [NSButton buttonWithImage: [NSImage pearSymbol: @"camera.fill" accessibilityDescription: @"Capture"] target: nil action: nil]; cap.bordered = NO; cap.wantsLayer = YES; cap.layer.cornerRadius = 30; cap.layer.backgroundColor = [NSColor systemBlueColor].CGColor; cap.contentTintColor = NSColor.whiteColor; cap.enabled = NO; cap.frame = NSMakeRect(60, 366, 61, 61); cap.autoresizingMask = NSViewMinYMargin; [v addSubview: cap];
}
@end

@interface MGMain : NSViewController @end
@implementation MGMain {
	AVCaptureSession *_session;
}
- (void)loadView {
	NSView *v = [MGFlip new]; v.frame = NSMakeRect(0, 0, 720, 450); v.wantsLayer = YES; v.layer.backgroundColor = [NSColor colorWithWhite: 0.88 alpha: 1].CGColor; self.view = v;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"camera.fill" accessibilityDescription: nil]]; iv.contentTintColor = NSColor.secondaryLabelColor; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 28 weight: NSFontWeightRegular];
	NSTextField *t = [NSTextField labelWithString: @"No cameras found"]; t.font = [NSFont systemFontOfSize: 13]; t.textColor = NSColor.secondaryLabelColor;
	for (NSView *x in @[iv, t]) { x.translatesAutoresizingMaskIntoConstraints = NO; [v addSubview: x]; }
	[NSLayoutConstraint activateConstraints: @[[iv.centerXAnchor constraintEqualToAnchor: v.centerXAnchor], [iv.centerYAnchor constraintEqualToAnchor: v.centerYAnchor constant: -12], [t.centerXAnchor constraintEqualToAnchor: v.centerXAnchor], [t.topAnchor constraintEqualToAnchor: iv.bottomAnchor constant: 6]]];
	/* the cameras are looked up off the main thread (the lookup can wait for the camera service): the window shows the empty state at once */
	dispatch_async(dispatch_get_global_queue(0, 0), ^{
		AVCaptureDeviceDiscoverySession *ds = [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes: @[AVCaptureDeviceTypeBuiltInWideAngleCamera, AVCaptureDeviceTypeExternal] mediaType: AVMediaTypeVideo position: AVCaptureDevicePositionUnspecified];
		AVCaptureDevice *cam = ds.devices.firstObject; if (!cam) return;
		dispatch_async(dispatch_get_main_queue(), ^{
			for (NSView *x in @[iv, t]) x.hidden = YES;
			self->_session = [AVCaptureSession new]; NSError *e = nil; AVCaptureDeviceInput *in = [AVCaptureDeviceInput deviceInputWithDevice: cam error: &e];
			if (in && [self->_session canAddInput: in]) [self->_session addInput: in];
			AVCaptureVideoPreviewLayer *pl = [AVCaptureVideoPreviewLayer layerWithSession: self->_session]; pl.videoGravity = AVLayerVideoGravityResizeAspect; pl.frame = v.bounds; pl.autoresizingMask = kCALayerWidthSizable | kCALayerHeightSizable; [v.layer addSublayer: pl];
			dispatch_async(dispatch_get_global_queue(0, 0), ^{ [self->_session startRunning]; });
		});
	});
}
@end

@interface MGApp : NSObject <NSApplicationDelegate, NSToolbarDelegate> @end
@implementation MGApp { NSWindow *_win; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	@try { [self launch]; } @catch (NSException *e) { NSLog(@"Magnifier: launch failed: %@ %@", e, e.callStackSymbols); }
}
- (void)launch {
	NSSplitViewController *sp = [NSSplitViewController new];
	NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController: [MGSide new]]; side.minimumThickness = 160; side.maximumThickness = 260; side.canCollapse = YES;
	[sp addSplitViewItem: side]; [sp addSplitViewItem: [NSSplitViewItem contentListWithViewController: [MGMain new]]];
	_win = [NSWindow windowWithContentViewController: sp];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.title = @"Untitled"; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"MagnifierToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(900, 450)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(190, NSMaxY(sf) - 155)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Magnifier", @{}, nil, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Magnifier: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, NSToolbarToggleInspectorItemIdentifier]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; MGApp *d = [MGApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
