/* PasswordsMenuBarExtra (com.apple.Passwords.MenuBarExtra): the Passwords login item that puts the keys in the menu bar.  Measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18): LSUIElement, one status item 38 x 30; its window (320 x 380 at x = the item's left edge, y = 32) is, while
 * the Passwords store is locked, the same page as the app's window: the app icon (80 x 80), "Passwords Is Locked", "Enter the password
 * for the user "<full name>" to unlock." and a password field ("Enter password", 184 x 28) with the focus.
 * Ours is that locked page.  The store behind it (iCloud Keychain and the Passwords daemons) is not decoded, so the field never unlocks, exactly as in
 * apps/passwords; the unlocked window (search field, list of passwords) was not measured and is not written.  The item's picture is the
 * original's, read from its bundle at run time (common/SystemBundle.h); the app icon is the Passwords application's.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/SystemBundle.h"
#import "../../common/MenuExtraPanel.h"

static NSString *kBundle = @"/System/Applications/Passwords.app/Contents/Library/LoginItems/PasswordsMenuBarExtra.app";

@interface PMApp : NSObject <NSApplicationDelegate, NSTextFieldDelegate>
@property (strong) NSStatusItem *item; @property (strong) MEPanel *panel; @property (strong) NSSecureTextField *field;
@end
@implementation PMApp
/* The original's picture (three keys side by side) is not in its asset catalog (that holds only the app icon): ours is drawn, a template of 18 x 15 points. */
- (NSImage *)statusImage {
	NSImage *i = [NSImage imageWithSize: NSMakeSize(18, 15) flipped: NO drawingHandler: ^BOOL(NSRect r) {
		[NSColor.blackColor setFill];
		for (int k = 0; k < 3; k++) {
			CGFloat x = 1.5 + k * 5.5;
			[[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(x, 9, 5, 5.5)] fill];                  /* the bow */
			[[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(x + 1.5, 0.5, 2, 9.5) xRadius: 0.5 yRadius: 0.5] fill];   /* the blade */
			NSRect tooth = NSMakeRect(x + 3.5, 1.5 + (k % 2) * 2.5, 1.5, 1.5); NSRectFill(tooth);
		}
		return YES; }];
	i.template = YES; return i;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_item = [NSStatusBar.systemStatusBar statusItemWithLength: 38]; NSImage *i = [self statusImage];
	if (i) _item.button.image = i; else _item.button.title = @"⚿";       /* no bundle: a plain glyph, not Apple's picture */
	_item.button.target = self; _item.button.action = @selector(toggle:);
	_panel = [MEPanel panelWithSize: NSMakeSize(320, 380) glass: YES]; NSView *c = _panel.contentView;
	NSImage *icon = PearSystemIcon(@"../../Applications/Passwords"); if (!icon) icon = [[NSWorkspace sharedWorkspace] iconForFile: @"/System/Applications/Passwords.app"];
	NSImageView *iv = [NSImageView imageViewWithImage: icon]; iv.frame = NSMakeRect(120, 380 - 81 - 80, 80, 80); [c addSubview: iv];
	NSTextField *h = [NSTextField labelWithString: @"Passwords Is Locked"]; h.font = [NSFont systemFontOfSize: 17 weight: NSFontWeightBold]; h.alignment = NSTextAlignmentCenter; h.frame = NSMakeRect(40, 380 - 190 - 23, 240, 23); [c addSubview: h];
	NSTextField *t = [NSTextField wrappingLabelWithString: [NSString stringWithFormat: @"Enter the password for the user “%@” to unlock.", NSFullUserName()]]; t.font = [NSFont systemFontOfSize: 13]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(30, 380 - 220 - 36, 260, 36); [c addSubview: t];
	_field = [[NSSecureTextField alloc] initWithFrame: NSMakeRect(68, 380 - 274 - 28, 184, 28)]; _field.placeholderString = @"Enter password"; _field.alignment = NSTextAlignmentCenter; _field.target = self; _field.action = @selector(tryUnlock:); [c addSubview: _field];
}
- (void)toggle: (id)s { if (_panel.visible) [_panel orderOut: nil]; else { [_panel showUnderStatusItem: _item]; [_panel makeFirstResponder: _field]; } }
/* the check would be the user's login password; the store behind it is not decoded, so nothing opens (as in apps/passwords) */
- (void)tryUnlock: (id)s { NSBeep(); _field.stringValue = @""; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyAccessory; PMApp *d = [PMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
