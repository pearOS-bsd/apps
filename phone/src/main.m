/* Phone (com.apple.mobilephone) as a program on the Mac's AppKit: the sign-in window the original shows until an account is
 * signed in (a window of 640 x 647 with the icon, a two-line heading, a line of text, the account field, the "forgot password"
 * link and the Cancel and Sign In buttons).  Frames are those the accessibility tree reports on the Mac VM (2026-12-17).
 * Menus: the original's titles and keys (MenuSpecData.h), most of them dimmed as in the original while no one is signed in.
 * Calls need Apple's account, the telephony relay and the phone service, which we do not have: Sign In shows a message that no
 * account service exists and nothing else is invented.  The wording is ours.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface PHFlip : NSView @end
@implementation PHFlip - (BOOL)isFlipped { return YES; } @end

@interface PHApp : NSObject <NSApplicationDelegate, NSTextFieldDelegate>
@end
@implementation PHApp { NSWindow *_win; NSTextField *_field; NSButton *_sign; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Phone", @{}, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(320, 800 - 63 - 647, 640, 647) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Phone"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO;
	PHFlip *v = [[PHFlip alloc] initWithFrame: NSMakeRect(0, 0, 640, 647)]; _win.contentView = v;
	NSBox *l1 = [[NSBox alloc] initWithFrame: NSMakeRect(0, 66, 640, 1)]; l1.boxType = NSBoxSeparator; [v addSubview: l1];
	NSBox *l2 = [[NSBox alloc] initWithFrame: NSMakeRect(0, 586, 640, 1)]; l2.boxType = NSBoxSeparator; [v addSubview: l2];
	NSImageView *ic = [NSImageView imageViewWithImage: NSApp.applicationIconImage]; ic.frame = NSMakeRect(279, 75, 82, 82); [v addSubview: ic];
	NSTextField *h = [NSTextField wrappingLabelWithString: @"Sign in to Phone with your Pear Account"]; h.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightBold]; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(87, 181, 466, 62); [v addSubview: h];
	NSTextField *t = [NSTextField labelWithString: @"Activate Phone to make or receive calls from this computer"]; t.font = [NSFont systemFontOfSize: 13]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(87, 257, 466, 18); [v addSubview: t];
	_field = [[NSTextField alloc] initWithFrame: NSMakeRect(213, 300, 214, 26)]; _field.placeholderString = @"Email or Phone Number"; _field.alignment = NSTextAlignmentCenter; _field.delegate = self; _field.bezeled = YES; _field.bezelStyle = NSTextFieldRoundedBezel; [v addSubview: _field];
	NSButton *fp = [NSButton buttonWithTitle: @"Forgot password?" target: self action: @selector(forgot:)]; fp.bordered = NO; fp.contentTintColor = NSColor.linkColor; fp.frame = NSMakeRect(263, 376, 114, 18);
	fp.attributedTitle = [[NSAttributedString alloc] initWithString: @"Forgot password?" attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 12], NSForegroundColorAttributeName: NSColor.linkColor}]; [v addSubview: fp];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: NSApp action: @selector(terminate:)]; c.frame = NSMakeRect(467, 602, 72, 30); [v addSubview: c];
	_sign = [NSButton buttonWithTitle: @"Sign In" target: self action: @selector(signIn:)]; _sign.frame = NSMakeRect(549, 602, 72, 30); _sign.enabled = NO; _sign.keyEquivalent = @"\r"; [v addSubview: _sign];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; [_win makeFirstResponder: _field];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL && ![i.title isEqual: @"Settings…"]; }
- (void)controlTextDidChange: (NSNotification *)n { _sign.enabled = _field.stringValue.length > 0; }
- (void)forgot: (id)s { [self signIn: s]; }
- (void)signIn: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Sign-in is not available."; a.informativeText = @"This system has no Pear Account service, so Phone cannot be activated."; [a beginSheetModalForWindow: _win completionHandler: nil];
}
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PHApp *d = [PHApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
