/* Pear Store (the App Store app, bundle id com.apple.AppStore) as a program on the Mac's AppKit: the window of 1138 x 699 with
 * the sidebar panel (search field, Discover, Arcade, Create, Work, Play, Develop, Categories, Updates, the account row) and the
 * page title on the right.  Frames from a screenshot of the original on the Mac VM (2026-12-17).  The pages are Apple's store
 * (editorial stories, charts, downloads, updates): there is no such service for us, so every page shows only its title and a
 * line saying so, the account row offers Sign In (dimmed) and nothing is invented (no apps, ratings or stories).  Updates is the
 * one page that could be real (the packages of this system) and is not written yet.  The wording of the notes is ours.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface PSFlip : NSView @end
@implementation PSFlip - (BOOL)isFlipped { return YES; } @end

@interface PSRow : PSFlip @property (copy) NSString *title, *symbol; @property BOOL on; @property (weak) id target; @property NSInteger page; @end
@implementation PSRow
- (void)drawRect: (NSRect)r {
	if (_on) { [[NSColor colorWithWhite: 0.5 alpha: 0.18] setFill]; [[NSBezierPath bezierPathWithRoundedRect: self.bounds xRadius: 10 yRadius: 10] fill]; }
	NSColor *fg = _on ? NSColor.controlAccentColor : NSColor.labelColor; NSImage *im = [NSImage imageWithSystemSymbolName: _symbol accessibilityDescription: nil];
	if (im) { NSImage *t = [im copy]; [t lockFocus]; [fg set]; NSRectFillUsingOperation(NSMakeRect(0, 0, t.size.width, t.size.height), NSCompositingOperationSourceIn); [t unlockFocus]; [t drawInRect: NSMakeRect(10, 8, 18, 18) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }
	[_title drawAtPoint: NSMakePoint(38, 8) withAttributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: fg}];
}
- (void)mouseDown: (NSEvent *)e { [_target performSelector: @selector(pick:) withObject: self]; }
@end

@interface PSApp : NSObject <NSApplicationDelegate>
@end
@implementation PSApp { NSWindow *_win; NSArray<PSRow *> *_rows; NSTextField *_title, *_note; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Pear Store", @{}, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(70, 800 - 30 - 699, 1138, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Pear Store"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(700, 400);
	/* the standard AppKit layout: an NSSplitViewController with a sidebar item; AppKit draws the floating glass panel around the sidebar's view */
	NSView *bg = [[PSFlip alloc] initWithFrame: NSMakeRect(0, 0, 910, 699)]; bg.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *sv = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 228, 699)]; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSView *l = [[PSFlip alloc] initWithFrame: sv.bounds]; l.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [sv addSubview: l];
	NSSearchField *s = [[NSSearchField alloc] initWithFrame: NSMakeRect(10, 52, 200, 28)]; s.placeholderString = @"Search"; s.enabled = NO; [l addSubview: s];
	NSArray *names = @[@"Discover", @"Arcade", @"Create", @"Work", @"Play", @"Develop", @"Categories", @"Updates"], *syms = @[@"star", @"gamecontroller", @"paintbrush.pointed", @"paperplane", @"gamecontroller", @"hammer", @"square.grid.2x2", @"arrow.down.app"];
	NSMutableArray *rows = [NSMutableArray array];
	for (NSInteger i = 0; i < 8; i++) { PSRow *r = [[PSRow alloc] initWithFrame: NSMakeRect(8, 96 + i * 38, 204, 36)]; r.title = names[i]; r.symbol = syms[i]; r.target = self; r.page = i; [l addSubview: r]; [rows addObject: r]; }
	_rows = rows;
	NSTextField *acc = [NSTextField labelWithString: @"Sign In"]; acc.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; acc.textColor = NSColor.disabledControlTextColor; acc.frame = NSMakeRect(56, 640, 150, 18); acc.autoresizingMask = NSViewMinYMargin; [l addSubview: acc];
	NSImageView *av = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"person.crop.circle.fill" accessibilityDescription: nil]]; av.contentTintColor = NSColor.tertiaryLabelColor; av.frame = NSMakeRect(16, 630, 36, 36); av.autoresizingMask = NSViewMinYMargin; [l addSubview: av];
	_title = [NSTextField labelWithString: @""]; _title.font = [NSFont systemFontOfSize: 28 weight: NSFontWeightBold]; _title.frame = NSMakeRect(42, 56, 500, 40); [bg addSubview: _title];
	_note = [NSTextField wrappingLabelWithString: @"The store is not available on this system: there is no store service to ask."]; _note.font = [NSFont systemFontOfSize: 13]; _note.textColor = NSColor.secondaryLabelColor; _note.frame = NSMakeRect(42, 110, 500, 36); [bg addSubview: _note];
	NSViewController *sideVC = [NSViewController new]; sideVC.view = sv; NSViewController *mainVC = [NSViewController new]; mainVC.view = bg;
	NSSplitViewController *svc = [NSSplitViewController new]; NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: sideVC]; si.minimumThickness = 200; si.maximumThickness = 320; [svc addSplitViewItem: si]; [svc addSplitViewItem: [NSSplitViewItem splitViewItemWithViewController: mainVC]];
	NSRect keep = _win.frame; NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PSTB"]; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb; _win.toolbarStyle = NSWindowToolbarStyleUnified;  /* unified (empty) toolbar: the panel runs up to the top of the window */
	_win.contentViewController = svc; [_win setFrame: keep display: NO];
	[self show: 0]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
- (void)pick: (PSRow *)r { [self show: r.page]; }
- (void)show: (NSInteger)p { for (PSRow *r in _rows) { r.on = r.page == p; [r setNeedsDisplay: YES]; } _title.stringValue = _rows[p].title; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PSApp *d = [PSApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
