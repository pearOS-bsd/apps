/* Screen Sharing (com.apple.ScreenSharing) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17, no connections): a 715 x 487 window at (282,83) titled "All Connections"; sidebar
 * (200 wide) with the rows "All Connections" (selected) and "Network" and "+" "-" at its foot; toolbar: sidebar toggle, Icon View / List View
 * segments, a "More" menu button, "New Connection" (+) and Search; the content shows grey placeholder bars.  Menus: Screen Sharing, Connection,
 * Edit, View, Window, Help (MenuSpecData.h, accessibility API).
 * Not written: connections themselves (VNC / Apple Remote Desktop protocol), saved connections and the Bonjour list of "Network": the items that
 * need them are disabled, "New Connection" says so.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface SSFlip : NSView @end
@implementation SSFlip - (BOOL)isFlipped { return YES; } @end

@interface SSSide : NSViewController @property (copy) void (^pick)(NSString *); @property (strong) NSMutableArray<NSView *> *rows; @end
@implementation SSSide
- (void)select: (NSButton *)b { for (NSView *r in _rows) r.layer.backgroundColor = (r == b.superview ? [NSColor colorWithWhite: 0.5 alpha: 0.25] : NSColor.clearColor).CGColor; if (_pick) _pick(b.title); }
- (void)loadView {
	NSView *v = [SSFlip new]; v.frame = NSMakeRect(0, 0, 200, 487); self.view = v; _rows = [NSMutableArray array];
	NSArray *items = @[@[@"All Connections", @"display.2"], @[@"Network", @"globe"]]; CGFloat y = 52;
	for (NSArray *it in items) {
		NSView *row = [SSFlip new]; row.wantsLayer = YES; row.layer.cornerRadius = 9; row.frame = NSMakeRect(10, y, 180, 32); row.autoresizingMask = NSViewWidthSizable; [v addSubview: row]; [_rows addObject: row];
		NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: it[1] accessibilityDescription: it[0]]]; iv.frame = NSMakeRect(8, 6, 20, 20); [row addSubview: iv];
		NSButton *b = [NSButton buttonWithTitle: it[0] target: self action: @selector(select:)]; b.bordered = NO; b.alignment = NSTextAlignmentLeft; b.font = [NSFont systemFontOfSize: 13]; b.frame = NSMakeRect(34, 5, 140, 22); [row addSubview: b]; y += 32;
	}
	_rows[0].layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.25].CGColor;
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, 450, 200, 1)]; sep.boxType = NSBoxSeparator; sep.autoresizingMask = NSViewMinYMargin | NSViewWidthSizable; [v addSubview: sep];
	for (int k = 0; k < 2; k++) { NSButton *pm = [NSButton buttonWithImage: [NSImage pearSymbol: k ? @"minus" : @"plus" accessibilityDescription: k ? @"Remove" : @"Add"] target: nil action: nil]; pm.bordered = NO; pm.enabled = NO; pm.frame = NSMakeRect(10 + 28 * k, 458, 22, 22); pm.autoresizingMask = NSViewMinYMargin; [v addSubview: pm]; }
}
@end

@interface SSMain : NSViewController @end
@implementation SSMain
- (void)loadView {
	NSView *v = [SSFlip new]; v.frame = NSMakeRect(0, 0, 515, 487); self.view = v;
	for (int i = 0; i < 4; i++) { NSView *b = [SSFlip new]; b.wantsLayer = YES; b.layer.cornerRadius = 8; b.layer.backgroundColor = [NSColor colorWithWhite: 0.5 alpha: 0.10].CGColor; b.frame = NSMakeRect(10, 112 + i * 100, 487, 50); b.autoresizingMask = NSViewWidthSizable; [v addSubview: b]; }
}
@end

@interface SSApp : NSObject <NSApplicationDelegate, NSToolbarDelegate> @end
@implementation SSApp { NSWindow *_win; }
- (void)newConn: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Screen Sharing is not available"; a.informativeText = @"Connecting to another computer needs the VNC and Remote Desktop client, which is not written yet."; [a runModal];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	SSSide *side = [SSSide new]; SSMain *main = [SSMain new];
	NSSplitViewController *sp = [NSSplitViewController new];
	NSSplitViewItem *si = [NSSplitViewItem sidebarWithViewController: side]; si.minimumThickness = 160; si.maximumThickness = 300; si.canCollapse = YES;
	[sp addSplitViewItem: si]; [sp addSplitViewItem: [NSSplitViewItem contentListWithViewController: main]];
	_win = [NSWindow windowWithContentViewController: sp];
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView;
	_win.title = @"All Connections"; side.pick = ^(NSString *t) { self->_win.title = t; };
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"ScreenSharingToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(715, 487)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(282, NSMaxY(sf) - 83)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Screen Sharing", @{@"New…": @"newConn:"}, self, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Screen Sharing: menu bar not built: %@", e); }
}
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[NSToolbarToggleSidebarItemIdentifier, NSToolbarSidebarTrackingSeparatorItemIdentifier, NSToolbarFlexibleSpaceItemIdentifier, @"SSView", @"SSMore", @"SSNew", @"SSSearch"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"SSView"]) { NSArray *lb = @[@"Icon View", @"List View"], *sy = @[@"square.grid.2x2", @"list.bullet"]; NSMutableArray *ims = [NSMutableArray array]; for (NSUInteger k = 0; k < 2; k++) [ims addObject: [NSImage pearSymbol: sy[k] accessibilityDescription: lb[k]]];
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: ims selectionMode: NSToolbarItemGroupSelectionModeSelectOne labels: lb target: nil action: NULL]; g.selectedIndex = 1; return g; }
	if ([i isEqual: @"SSMore"]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"ellipsis" accessibilityDescription: @"More"]; it.label = @"More"; it.menu = [NSMenu new]; it.showsIndicator = YES; return it; }
	if ([i isEqual: @"SSNew"]) { NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"plus" accessibilityDescription: @"New Connection"]; it.label = @"New Connection"; it.bordered = YES; it.target = self; it.action = @selector(newConn:); return it; }
	if ([i isEqual: @"SSSearch"]) { NSSearchToolbarItem *it = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; it.searchField.placeholderString = @"Search"; it.searchField.enabled = NO; return it; }
	return nil;
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; SSApp *d = [SSApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
