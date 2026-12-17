/* Passwords (com.apple.Passwords) as a program on the Mac's AppKit: the window of 900 x 530 with the lock page the original shows
 * until the user proves who they are ("Passwords Is Locked", the user's full name, a password field).  Positions are those the
 * original's accessibility tree reports on the Mac VM (2026-12-17).  Menus: the original's titles and keys (MenuSpecData.h).
 * The stored passwords, passkeys, codes, Wi-Fi and security lists live behind that lock in the original's store (iCloud Keychain
 * and the Passwords daemons); we have no decoded store, so the lock never opens and the items that need it stay disabled, as
 * they are in the original while it is locked.  Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface PWLock : NSView @end
@implementation PWLock
- (BOOL)isFlipped { return YES; }
@end

@interface PWApp : NSObject <NSApplicationDelegate, NSTextFieldDelegate>
@property (strong) NSWindow *win; @property (strong) NSSecureTextField *field;
@end
@implementation PWApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Passwords", @{ @"New Window": @"newWindow:", @"Settings…": @"showSettings:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if ([mi.title isEqual: @"Passwords"]) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu;
		if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	[self newWindow: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)showSettings: (id)s { /* Settings of the original is a window of its own; not measured */ NSBeep(); }
- (void)newWindow: (id)s {
	if (_win) { [_win makeKeyAndOrderFront: nil]; return; }
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(190, 800 - 115 - 530, 900, 530) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Passwords"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(900, 530);
	NSView *bg = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 900, 530)]; bg.wantsLayer = YES; bg.layer.backgroundColor = [NSColor colorWithWhite: 0.89 alpha: 1].CGColor; _win.contentView = bg; /* the original's page is light grey (screenshot, Mac VM) */
	PWLock *v = [[PWLock alloc] initWithFrame: bg.bounds]; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [bg addSubview: v];
	CGFloat cx = 450;
	NSImageView *ic = [NSImageView imageViewWithImage: NSApp.applicationIconImage]; ic.frame = NSMakeRect(cx - 40, 163, 80, 80); [v addSubview: ic];
	NSTextField *h = [NSTextField labelWithString: @"Passwords Is Locked"]; h.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(cx - 120, 272, 240, 23); [v addSubview: h];
	NSString *name = NSFullUserName(); NSTextField *t = [NSTextField wrappingLabelWithString: [NSString stringWithFormat: @"Enter the password for the user “%@” to unlock.", name]]; t.font = [NSFont systemFontOfSize: 13]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(cx - 141, 303, 282, 34); [v addSubview: t];
	_field = [[NSSecureTextField alloc] initWithFrame: NSMakeRect(358, 357, 184, 26)]; _field.placeholderString = @"Enter password"; _field.alignment = NSTextAlignmentCenter; _field.delegate = self; _field.target = self; _field.action = @selector(tryUnlock:); [v addSubview: _field];
	[_win makeKeyAndOrderFront: nil]; [_win makeFirstResponder: _field];
}
/* The check of the password would be the user's login password (the original asks the same); the store behind it is not decoded, so nothing opens. */
- (void)tryUnlock: (id)s { NSBeep(); _field.stringValue = @""; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PWApp *d = [PWApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
