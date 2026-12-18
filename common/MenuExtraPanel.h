/* MenuExtraPanel.h: the window a menu bar extra opens under its status item (the "window" style of SwiftUI's MenuBarExtra, which Apple's
 * WeatherMenu and PasswordsMenuBarExtra use): a borderless glass panel whose top edge is 1 point under the menu bar, its left edge at the
 * status item's left edge (or, when that would run off the screen, flush with the right edge), taking keys, closing when it loses the key
 * (a click anywhere else) or on Escape.  Measured on the Mac VM (macOS 26.7.2, 2026-12-18): Weather 300 x 107 at (889, 31), Passwords 320 x 380 at (930, 32).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface MEPanel : NSPanel
+ (instancetype)panelWithSize: (NSSize)size glass: (BOOL)glass;
- (void)showUnderStatusItem: (NSStatusItem *)item;
@end

@implementation MEPanel
+ (instancetype)panelWithSize: (NSSize)size glass: (BOOL)glass {
	MEPanel *p = [[MEPanel alloc] initWithContentRect: NSMakeRect(0, 0, size.width, size.height) styleMask: NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing: NSBackingStoreBuffered defer: NO];
	p.opaque = NO; p.backgroundColor = NSColor.clearColor; p.hasShadow = YES; p.level = NSPopUpMenuWindowLevel; p.releasedWhenClosed = NO; p.hidesOnDeactivate = NO;
	NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, size.width, size.height)];
	v.material = NSVisualEffectMaterialPopover; v.state = NSVisualEffectStateActive; v.blendingMode = NSVisualEffectBlendingModeBehindWindow; v.wantsLayer = YES; v.layer.cornerRadius = 22; v.layer.masksToBounds = YES;
	(void)glass; p.contentView = v; return p;
}
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)resignKeyWindow { [super resignKeyWindow]; [self orderOut: nil]; }
- (void)cancelOperation: (id)s { [self orderOut: nil]; }
- (void)showUnderStatusItem: (NSStatusItem *)item {
	NSRect b = [item.button.window convertRectToScreen: [item.button convertRect: item.button.bounds toView: nil]]; NSRect sf = NSScreen.mainScreen.frame; NSSize s = self.frame.size;
	CGFloat x = MIN(b.origin.x, NSMaxX(sf) - s.width - 8); CGFloat top = NSMaxY(sf) - 31;
	[self setFrameOrigin: NSMakePoint(x, top - s.height)]; [self makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
@end
