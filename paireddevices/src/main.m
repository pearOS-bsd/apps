/* Paired Devices (com.apple.PairedDevices) as a program on the Mac's AppKit.  The original is the window of the pairing manager (Rapport:
 * RPPairingManagerUIController): a list of the devices paired with this computer and, while it searches, a spinner with "Looking for devices...".
 * Window 468 x 256 (read with CGWindowList on the Mac VM, macOS 26.7.2); list 428 x 150 at 20,24 below the title bar; spinner and label under it.
 * Ours has no pairing manager to ask (Rapport is Apple's private daemon protocol, not written), so it never finds a device: the empty state is
 * the real one of a Mac with nothing paired.  Menus: the template Xcode gives (the original's nib: Paired Devices, File, Edit, ..).
 * Written for pearOS (docs/development/apps/paireddevices.md). */
#import <Cocoa/Cocoa.h>

static NSMenu *Sub(NSMenu *bar, NSString *t) { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
static NSMenuItem *Item(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f; return i; }
#define CMD NSEventModifierFlagCommand

@interface PDApp : NSObject <NSApplicationDelegate, NSTableViewDataSource>
@property (strong) NSWindow *win;
@end
@implementation PDApp
- (NSInteger)numberOfRowsInTableView: (NSTableView *)t { return 0; }
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSString *n = @"Paired Devices";
	NSMenu *a = Sub(bar, n);
	Item(a, [@"About " stringByAppendingString: n], @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem];
	Item(a, @"Preferences", nil, @",", CMD); [a addItem: NSMenuItem.separatorItem];
	NSMenu *sv = Sub(a, @"Services"); NSApp.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
	Item(a, [@"Hide " stringByAppendingString: n], @selector(hide:), @"h", CMD); Item(a, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | NSEventModifierFlagOption); Item(a, @"Show All", @selector(unhideAllApplications:), @"", 0);
	[a addItem: NSMenuItem.separatorItem]; Item(a, [@"Quit " stringByAppendingString: n], @selector(terminate:), @"q", CMD);
	NSMenu *f = Sub(bar, @"File"); Item(f, @"Open", nil, @"o", CMD); NSMenu *r = Sub(f, @"Open Recent"); Item(r, @"Clear Menu", @selector(clearRecentDocuments:), @"", 0); [f addItem: NSMenuItem.separatorItem];
	Item(f, @"Close", @selector(performClose:), @"w", CMD); Item(f, @"Save", nil, @"s", CMD); Item(f, @"Save As", nil, @"S", CMD); Item(f, @"Revert to Saved", nil, @"", 0); [f addItem: NSMenuItem.separatorItem];
	Item(f, @"Page Setup", @selector(runPageLayout:), @"P", CMD); Item(f, @"Print", @selector(print:), @"p", CMD);
	NSMenu *e = Sub(bar, @"Edit"); Item(e, @"Undo", @selector(undo:), @"z", CMD); Item(e, @"Redo", @selector(redo:), @"Z", CMD); [e addItem: NSMenuItem.separatorItem];
	Item(e, @"Cut", @selector(cut:), @"x", CMD); Item(e, @"Copy", @selector(copy:), @"c", CMD); Item(e, @"Paste", @selector(paste:), @"v", CMD); Item(e, @"Paste and Match Style", @selector(pasteAsPlainText:), @"V", CMD | NSEventModifierFlagOption);
	Item(e, @"Delete", @selector(delete:), @"", 0); Item(e, @"Select All", @selector(selectAll:), @"a", CMD);
	NSMenu *w = Sub(bar, @"Window"); Item(w, @"Minimize", @selector(performMiniaturize:), @"m", CMD); Item(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Item(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); NSApp.windowsMenu = w;
	NSMenu *h = Sub(bar, @"Help"); Item(h, [n stringByAppendingString: @" Help"], @selector(showHelp:), @"?", CMD); NSApp.helpMenu = h;
	NSApp.mainMenu = bar;
}
- (void)applicationDidFinishLaunching: (NSNotification *)note {
	[self buildMenus];
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 468, 256) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	[self.win setFrame: NSMakeRect(0, 0, 468, 256) display: NO]; self.win.title = @"Paired Devices"; self.win.releasedWhenClosed = NO; NSView *cv = self.win.contentView; CGFloat H = cv.bounds.size.height;
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(20, H - 24 - 150, 428, 150)]; sc.hasVerticalScroller = NO; sc.borderType = NSBezelBorder; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTableView *tv = [[NSTableView alloc] initWithFrame: sc.bounds]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"device"]; col.width = 410; [tv addTableColumn: col]; tv.headerView = nil; tv.usesAlternatingRowBackgroundColors = YES; tv.dataSource = self; tv.focusRingType = NSFocusRingTypeNone; sc.documentView = tv; [cv addSubview: sc];
	NSProgressIndicator *sp = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(20, 20, 16, 16)]; sp.style = NSProgressIndicatorStyleSpinning; sp.controlSize = NSControlSizeSmall; sp.indeterminate = YES; [sp startAnimation: nil]; sp.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin; [cv addSubview: sp];
	NSTextField *l = [NSTextField labelWithString: @"Looking for devices…"]; l.frame = NSMakeRect(44, 19, 300, 18); l.autoresizingMask = NSViewMaxXMargin | NSViewMaxYMargin; [cv addSubview: l];
	[self.win center]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; PDApp *d = [PDApp new]; app.delegate = d;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { [d buildMenus]; printf("paireddevices selftest ok: %ld top menus\n", (long)NSApp.mainMenu.numberOfItems); return NSApp.mainMenu.numberOfItems == 5 ? 0 : 1; }
		[app run];
	}
	return 0;
}
