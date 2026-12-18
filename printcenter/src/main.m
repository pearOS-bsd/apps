/* Print Center (com.apple.printcenter) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-18, a Mac with no printer): a 900 x 450 window at (190,155), source-list sidebar (250 wide)
 * with the row "All Jobs" and a "+" button at its foot, window title "No Printers", and in the content three grey placeholder bars.  Menus:
 * Print Center, File, Edit, View, Printer, Job, Window, Help (MenuSpecData.h, read with the accessibility API).
 * Not written: printers and jobs (they come from the printing system's daemon), so every Printer and Job item is disabled and "+" does nothing.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface PCFlip : NSView @end
@implementation PCFlip - (BOOL)isFlipped { return YES; } @end

@interface PCSide : NSViewController @end
@implementation PCSide
- (void)loadView {
	NSView *v = [PCFlip new]; v.frame = NSMakeRect(0, 0, 250, 450); self.view = v;
	NSView *row = [PCFlip new]; row.wantsLayer = YES; row.layer.cornerRadius = 10; row.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.25].CGColor; row.frame = NSMakeRect(10, 52, 230, 30); row.autoresizingMask = NSViewWidthSizable; [v addSubview: row];
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"list.bullet.rectangle" accessibilityDescription: @"All Jobs"]]; iv.frame = NSMakeRect(8, 5, 20, 20); [row addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: @"All Jobs"]; t.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold]; t.frame = NSMakeRect(36, 6, 150, 17); [row addSubview: t];
	NSButton *add = [NSButton buttonWithImage: [NSImage pearSymbol: @"plus" accessibilityDescription: @"Add Printer"] target: nil action: nil]; add.bordered = NO; add.enabled = NO; add.frame = NSMakeRect(8, 422, 20, 20); add.autoresizingMask = NSViewMinYMargin; [v addSubview: add];
}
@end

@interface PCMain : NSViewController @end
@implementation PCMain
- (void)loadView {
	NSView *v = [PCFlip new]; v.frame = NSMakeRect(0, 0, 650, 450); self.view = v;
	for (int i = 0; i < 3; i++) { NSView *b = [PCFlip new]; b.wantsLayer = YES; b.layer.cornerRadius = 8; b.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.10].CGColor; b.frame = NSMakeRect(10, 123 + i * 120, 632, 58); b.autoresizingMask = NSViewWidthSizable; [v addSubview: b]; }
}
@end

@interface PCApp : NSObject <NSApplicationDelegate, NSToolbarDelegate> @end
@implementation PCApp { NSWindow *_win; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSSplitViewController *sp = [NSSplitViewController new];
	NSSplitViewItem *side = [NSSplitViewItem sidebarWithViewController: [PCSide new]]; side.minimumThickness = 200; side.maximumThickness = 300; side.canCollapse = YES;
	[sp addSplitViewItem: side]; [sp addSplitViewItem: [NSSplitViewItem contentListWithViewController: [PCMain new]]];
	_win = [NSWindow windowWithContentViewController: sp];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.title = @"No Printers"; _win.toolbarStyle = NSWindowToolbarStyleUnified;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"PrintCenterToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(900, 450)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(190, NSMaxY(sf) - 155)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Print Center", @{}, nil, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Print Center: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	return nil;	/* the standard items (NSToolbarToggleSidebarItemIdentifier, tracking separator, flexible space) come from AppKit; the delegate method itself has to exist, or no item is made (measured on the Mac VM: without it the toolbar was empty) */
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PCApp *d = [PCApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
