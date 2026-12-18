/* Pames (the Games app, bundle id com.apple.games) as a program on the Mac's AppKit: the dark window of 1200 x 699 with the
 * welcome sheet of a first run (icon, three feature rows, the privacy note, Continue) and then the sign-in sheet the original shows
 * while no account is signed in.  Frames are those the accessibility tree and screenshots report on the Mac VM (2026-12-17).
 * Sign-in needs Apple's account and Game Center services, which we do not have: the button is shown disabled and nothing else is
 * invented (no games, friends or scores).  The wording of the sheets is ours; the layout is the original's.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#import "../../common/MenuSpec.h"
#import "MenuSpecData.h"

@interface GMFlip : NSView @end
@implementation GMFlip - (BOOL)isFlipped { return YES; } @end

@interface GMSheet : GMFlip @end
@implementation GMSheet
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 0.5, 0.5) xRadius: 26 yRadius: 26];
	[[NSColor colorWithWhite: 0.16 alpha: 1] setFill]; [p fill]; [[NSColor colorWithWhite: 1 alpha: 0.14] setStroke]; p.lineWidth = 1; [p stroke];
}
@end

@interface GMApp : NSObject <NSApplicationDelegate>
@end
@implementation GMApp { NSWindow *_win; GMSheet *_sheet; }
- (NSColor *)red { return [NSColor colorWithRed: 1 green: 0.27 blue: 0.23 alpha: 1]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenuSpec, @"Games", @{ @"Settings…": @"settings:" }, self, @{});
	NSApp.mainMenu = bar;
	for (NSMenuItem *mi in bar.itemArray) {
		if ([mi.title isEqual: @"Games"]) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
		if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
	}
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(40, 800 - 30 - 699, 1200, 699) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Games"; _win.titleVisibility = NSWindowTitleHidden; _win.titlebarAppearsTransparent = YES; _win.releasedWhenClosed = NO; _win.restorable = NO; _win.minSize = NSMakeSize(900, 500);
	_win.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua];
	NSView *bg = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 1200, 699)]; bg.wantsLayer = YES; bg.layer.backgroundColor = [NSColor colorWithWhite: 0.11 alpha: 1].CGColor; _win.contentView = bg;
	[self showSheet: ![NSUserDefaults.standardUserDefaults boolForKey: @"WelcomeShown"]];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
- (void)settings: (id)s { NSBeep(); }
- (NSTextField *)label: (NSString *)t font: (NSFont *)f color: (NSColor *)c frame: (NSRect)r { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; return x; }
- (NSImageView *)badge: (NSString *)sym frame: (NSRect)r size: (CGFloat)pt {
	NSImageView *iv = [NSImageView imageViewWithImage: [NSImage pearSymbol: sym accessibilityDescription: nil]]; iv.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: pt weight: NSFontWeightRegular]; iv.contentTintColor = [self red]; iv.frame = r; return iv;
}
- (void)showSheet: (BOOL)welcome {
	[_sheet removeFromSuperview];
	/* the sheet is 800 x 600 at 200, 52 in the window (screen 240, 82); the window's content has its own coordinates from the bottom */
	_sheet = [[GMSheet alloc] initWithFrame: NSMakeRect(200, 699 - 52 - 600, 800, 600)]; _sheet.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin | NSViewMinYMargin | NSViewMaxYMargin; [_win.contentView addSubview: _sheet];
	NSImageView *ic = [NSImageView imageViewWithImage: NSApp.applicationIconImage]; ic.frame = NSMakeRect(167, 81, 58, 58); [_sheet addSubview: ic];
	NSColor *w = NSColor.whiteColor, *g = [NSColor colorWithWhite: 0.62 alpha: 1];
	if (welcome) {
		[_sheet addSubview: [self label: @"Welcome to Pames" font: [NSFont systemFontOfSize: 17 weight: NSFontWeightBold] color: [NSColor colorWithWhite: 0.9 alpha: 1] frame: NSMakeRect(167, 163, 400, 24)]];
		NSArray *rows = @[@[@"star.square.on.square", @"See What’s New, Just for You", @"Explore what is happening in your games and what to play next."], @[@"person.2.fill", @"Play and Compete With Friends", @"Challenge friends, see what they are playing and play together."], @[@"gamecontroller.fill", @"All Your Games in One Place", @"Open your full game library from one window."]];
		for (NSInteger i = 0; i < 3; i++) {
			CGFloat y = 199 + i * 48; [_sheet addSubview: [self badge: rows[i][0] frame: NSMakeRect(176, y + 2, 28, 28) size: 20]];
			[_sheet addSubview: [self label: rows[i][1] font: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold] color: w frame: NSMakeRect(222, y, 480, 16)]];
			[_sheet addSubview: [self label: rows[i][2] font: [NSFont systemFontOfSize: 13] color: g frame: NSMakeRect(222, y + 16, 480, 16)]];
		}
		[_sheet addSubview: [self badge: @"person.2.circle" frame: NSMakeRect(188, 428, 28, 24) size: 18]];
		[_sheet addSubview: [self label: @"Pames keeps the list of your games on this computer. Signing in to a Pear Account is optional and not available here: this system has no game service, so nothing is sent anywhere." font: [NSFont systemFontOfSize: 10] color: g frame: NSMakeRect(188, 454, 442, 52)]];
		NSButton *b = [self pill: @"Continue" action: @selector(next:) frame: NSMakeRect(626, 540, 154, 40)]; [_sheet addSubview: b];
	} else {
		[_sheet addSubview: [self label: @"Sign In to Pames" font: [NSFont systemFontOfSize: 17 weight: NSFontWeightBold] color: [NSColor colorWithWhite: 0.9 alpha: 1] frame: NSMakeRect(168, 163, 400, 24)]];
		[_sheet addSubview: [self label: @"To use this app, sign in with your Pear Account." font: [NSFont systemFontOfSize: 17] color: g frame: NSMakeRect(168, 184, 377, 43)]];
		NSButton *b = [self pill: @"Continue with Pear Account" action: NULL frame: NSMakeRect(572, 540, 208, 40)]; b.enabled = NO; [_sheet addSubview: b];
		[_sheet addSubview: [self label: @"No Pear Account service is available on this system." font: [NSFont systemFontOfSize: 11] color: g frame: NSMakeRect(168, 556, 380, 16)]];
	}
}
- (NSButton *)pill: (NSString *)t action: (SEL)a frame: (NSRect)f {
	NSButton *b = [NSButton buttonWithTitle: t target: self action: a]; b.bordered = NO; b.wantsLayer = YES; b.frame = f; b.layer.cornerRadius = f.size.height / 2; b.layer.backgroundColor = [self red].CGColor;
	b.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.whiteColor}]; return b;
}
- (void)next: (id)s { [NSUserDefaults.standardUserDefaults setBool: YES forKey: @"WelcomeShown"]; [self showSheet: NO]; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; GMApp *d = [GMApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
