/* Phone Mirroring (our name for iPhone Mirroring, com.apple.ScreenContinuity) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17, no account, no phone): a 317 x 696 phone-shaped window at (481,35), light
 * gradient, a cloud glyph with a slash, "iCloud Signed Out", "Sign in to iCloud to continue.", and two buttons 228 x 36: Sign In
 * (grey) and Connect (blue).  Menus: iPhone Mirroring, Edit, View, Window, Help (MenuSpecData.h, accessibility API).
 * Wording: Pear Cloud instead of iCloud.  Not written: mirroring itself (needs the phone, the account and the continuity service):
 * both buttons say so.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface PMFlip : NSView @end
@implementation PMFlip - (BOOL)isFlipped { return YES; } @end
@interface PMBack : PMFlip @end
@implementation PMBack
- (void)drawRect: (NSRect)r {
	NSGradient *g = [[NSGradient alloc] initWithColorsAndLocations: [NSColor colorWithRed: 0.88 green: 0.95 blue: 0.92 alpha: 1], 0.0, [NSColor colorWithWhite: 0.96 alpha: 1], 0.4, [NSColor colorWithWhite: 0.97 alpha: 1], 0.8, [NSColor colorWithRed: 0.90 green: 0.96 blue: 0.94 alpha: 1], 1.0, nil];
	[g drawInRect: self.bounds angle: 90];
}
@end

@interface PMApp : NSObject <NSApplicationDelegate> @end
@implementation PMApp { NSWindow *_win; }
- (void)unavailable: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Phone Mirroring is not available";
	a.informativeText = @"There is no Pear Cloud account and no phone connection service on this computer."; [a runModal];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 317, 696) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	_win.opaque = NO; _win.backgroundColor = NSColor.clearColor; _win.hasShadow = YES; _win.movableByWindowBackground = YES; _win.releasedWhenClosed = NO;
	NSView *v = [PMBack new]; v.frame = NSMakeRect(0, 0, 317, 696); v.wantsLayer = YES; v.layer.cornerRadius = 58; v.layer.masksToBounds = YES; v.layer.borderWidth = 1.5; v.layer.borderColor = [NSColor colorWithWhite: 0.55 alpha: 0.6].CGColor; _win.contentView = v;
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"icloud.slash" accessibilityDescription: @"Pear Cloud Signed Out"]]; iv.contentTintColor = [NSColor colorWithWhite: 0.55 alpha: 1]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 64 weight: NSFontWeightLight]; iv.frame = NSMakeRect(106, 235, 104, 84); [v addSubview: iv];
	NSTextField *t = [NSTextField labelWithString: @"Pear Cloud Signed Out"]; t.font = [NSFont systemFontOfSize: 15 weight: NSFontWeightSemibold]; t.textColor = [NSColor colorWithWhite: 0.35 alpha: 1]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(0, 330, 317, 21); [v addSubview: t];
	NSTextField *s = [NSTextField labelWithString: @"Sign in to Pear Cloud to continue."]; s.font = [NSFont systemFontOfSize: 13]; s.textColor = [NSColor colorWithWhite: 0.4 alpha: 1]; s.alignment = NSTextAlignmentCenter; s.frame = NSMakeRect(0, 362, 317, 18); [v addSubview: s];
	NSButton *a = [NSButton buttonWithTitle: @"Sign In" target: self action: @selector(unavailable:)]; a.bezelStyle = NSBezelStyleRounded; a.controlSize = NSControlSizeLarge; a.frame = NSMakeRect(44, 406, 228, 36); [v addSubview: a];
	NSButton *b = [NSButton buttonWithTitle: @"Connect" target: self action: @selector(unavailable:)]; b.bordered = NO; b.wantsLayer = YES; b.layer.cornerRadius = 18; b.layer.backgroundColor = NSColor.systemBlueColor.CGColor; b.attributedTitle = [[NSAttributedString alloc] initWithString: @"Connect" attributes: @{NSForegroundColorAttributeName: NSColor.whiteColor, NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightMedium]}]; b.frame = NSMakeRect(44, 450, 228, 36); [v addSubview: b];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(481, NSMaxY(sf) - 35)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"Phone Mirroring", @{}, nil, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Phone Mirroring: menu bar not built: %@", e); }
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PMApp *d = [PMApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
