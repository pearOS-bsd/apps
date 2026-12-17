/* Peeform (the Freeform app, bundle id com.apple.freeform) as a program on the Mac's AppKit: the welcome dialog of a first run
 * (879 x 691 at 200, 40) and then the board browser window of 660 x 699 at 0, 30 with the sidebar of the original (Boards:
 * All Boards, Recents, Shared, Favorites, each with its count) and the empty content area it shows with no board.  Frames are those
 * the accessibility tree reports on the Mac VM (2026-12-17).  The counts are real (the boards in our folder, none for now); the
 * boards are not written: the canvas, the objects and the original's board format and sync are not done.  The picture of the
 * original's welcome page is its own artwork: ours is a plain dark gradient.  The wording is ours.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface FFFlip : NSView @end
@implementation FFFlip - (BOOL)isFlipped { return YES; } @end

@interface FFApp : NSObject <NSApplicationDelegate>
@end
@implementation FFApp { NSWindow *_welcome, *_main; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Freeform", @{}, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	if ([NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]) [self openMain]; else [self openWelcome];
	[NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
- (void)openWelcome {
	_welcome = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 800 - 40 - 691, 879, 691) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_welcome.titlebarAppearsTransparent = YES; _welcome.titleVisibility = NSWindowTitleHidden; _welcome.releasedWhenClosed = NO; _welcome.restorable = NO; _welcome.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua];
	[_welcome standardWindowButton: NSWindowCloseButton].hidden = YES; [_welcome standardWindowButton: NSWindowMiniaturizeButton].hidden = YES; [_welcome standardWindowButton: NSWindowZoomButton].hidden = YES;
	NSView *v = [[FFFlip alloc] initWithFrame: NSMakeRect(0, 0, 879, 691)]; v.wantsLayer = YES; _welcome.contentView = v;
	CAGradientLayer *g = [CAGradientLayer layer]; g.frame = v.bounds; g.colors = @[(id)[NSColor colorWithWhite: 0.30 alpha: 1].CGColor, (id)[NSColor colorWithWhite: 0.0 alpha: 1].CGColor]; g.startPoint = CGPointMake(0.5, 1); g.endPoint = CGPointMake(0.5, 0.35); [v.layer addSublayer: g];
	NSTextField *h = [NSTextField labelWithString: @"Welcome to Peeform"]; h.font = [NSFont systemFontOfSize: 20 weight: NSFontWeightBold]; h.textColor = NSColor.whiteColor; h.frame = NSMakeRect(171, 451, 400, 26); [v addSubview: h];
	NSTextField *t = [NSTextField wrappingLabelWithString: @"Peeform keeps your boards on this computer.  Nothing is sent to any service."]; t.font = [NSFont systemFontOfSize: 11]; t.textColor = [NSColor colorWithWhite: 0.85 alpha: 1]; t.frame = NSMakeRect(172, 538, 536, 40); [v addSubview: t];
	NSButton *b = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(next:)]; b.bordered = NO; b.wantsLayer = YES; b.frame = NSMakeRect(283, 597, 314, 38); b.layer.cornerRadius = 19; b.layer.backgroundColor = [NSColor colorWithRed: 0.0 green: 0.74 blue: 0.88 alpha: 1].CGColor;
	b.attributedTitle = [[NSAttributedString alloc] initWithString: @"Continue" attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.whiteColor}]; [v addSubview: b];
	[_welcome makeKeyAndOrderFront: nil];
}
- (void)next: (id)s { [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"]; [_welcome orderOut: nil]; [self openMain]; }
- (NSInteger)countIn: (NSString *)dir { return [[NSFileManager.defaultManager contentsOfDirectoryAtPath: dir error: nil] filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"pathExtension == 'freeform'"]].count; }
- (void)openMain {
	_main = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 800 - 30 - 699, 660, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_main.title = @"Untitled"; _main.titleVisibility = NSWindowTitleHidden; _main.titlebarAppearsTransparent = YES; _main.releasedWhenClosed = NO; _main.restorable = NO; _main.minSize = NSMakeSize(500, 300);
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around the sidebar's view */
	NSView *bg = [[FFFlip alloc] initWithFrame: NSMakeRect(0, 0, 420, 699)]; bg.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *sv = [[FFFlip alloc] initWithFrame: NSMakeRect(0, 0, 256, 699)];  /* flipped: the rows below are placed from the top, as in the visual effect view before */ sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSString *dir = [@"~/Library/Application Support/Peeform" stringByExpandingTildeInPath]; NSInteger all = [self countIn: dir];
	NSTextField *bt = [NSTextField labelWithString: @"Boards"]; bt.font = [NSFont systemFontOfSize: 11 weight: NSFontWeightSemibold]; bt.textColor = NSColor.secondaryLabelColor; bt.frame = NSMakeRect(15, 70, 100, 16); [sv addSubview: bt];
	NSArray *rows = @[@[@"All Boards", @"square.on.square", @(all)], @[@"Recents", @"clock", @0], @[@"Shared", @"person.2", @0], @[@"Favorites", @"heart", @0]];
	NSArray *cols = @[NSColor.systemTealColor, NSColor.systemOrangeColor, NSColor.systemBlueColor, NSColor.systemRedColor];
	for (NSInteger i = 0; i < 4; i++) {
		CGFloat y = 92 + i * 36; NSView *chip = [[FFFlip alloc] initWithFrame: NSMakeRect(18, y + 5, 26, 26)]; chip.wantsLayer = YES; chip.layer.cornerRadius = 13; chip.layer.backgroundColor = [cols[i] colorWithAlphaComponent: 0.55].CGColor; [sv addSubview: chip];
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: rows[i][1] accessibilityDescription: nil]]; iv.contentTintColor = NSColor.whiteColor; iv.frame = NSMakeRect(5, 5, 16, 16); [chip addSubview: iv];
		NSTextField *l = [NSTextField labelWithString: rows[i][0]]; l.font = [NSFont systemFontOfSize: 13]; l.frame = NSMakeRect(57, y + 9, 130, 18); [sv addSubview: l];
		NSTextField *c = [NSTextField labelWithString: [rows[i][2] stringValue]]; c.font = [NSFont systemFontOfSize: 13]; c.textColor = NSColor.tertiaryLabelColor; c.alignment = NSTextAlignmentRight; c.frame = NSMakeRect(190, y + 9, 30, 18); [sv addSubview: c];
	}
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = bg;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 220; si.maximumThickness = 320; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _main.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"FFTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _main.toolbar = tb; _main.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_main.contentViewController = svc; [_main setFrame: keep display: NO];
	[_main makeKeyAndOrderFront: nil];
}
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; FFApp *d = [FFApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
