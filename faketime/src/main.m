/* FakeTime (our name for FaceTime, com.apple.FaceTime) as a program on the Mac's AppKit.
 * Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17, no account): the original opens a 640 x 647 dialog window at (320,65):
 * the app icon, "Sign in to FaceTime with your Apple Account", "Activate FaceTime to make or receive calls from this Mac", a field
 * "Email or Phone Number", the link "Forgot password?" and the buttons Cancel and Sign In (dimmed until the field has text).
 * Menus: FaceTime, Edit, Video, Window, Help (MenuSpecData.h, accessibility API).  Wording: Pear Account instead of Apple Account.
 * Not written: signing in, calls (they need the account service and its servers, which we do not have): Sign In and the link say so.
 * The icon is our own drawing.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface FTFlip : NSView @end
@implementation FTFlip - (BOOL)isFlipped { return YES; } @end

@interface FTIcon : NSView @end
@implementation FTIcon
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 2, 2) xRadius: 18 yRadius: 18];
	[[[NSGradient alloc] initWithStartingColor: [NSColor colorWithRed: 0.36 green: 0.85 blue: 0.42 alpha: 1] endingColor: [NSColor colorWithRed: 0.12 green: 0.72 blue: 0.30 alpha: 1]] drawInBezierPath: p angle: 90];
	CGFloat W = NSWidth(self.bounds), H = NSHeight(self.bounds); [NSColor.whiteColor setFill];
	[[NSBezierPath bezierPathWithRoundedRect: NSMakeRect(W * 0.2, H * 0.34, W * 0.40, H * 0.32) xRadius: 6 yRadius: 6] fill];
	NSBezierPath *l = [NSBezierPath bezierPath]; [l moveToPoint: NSMakePoint(W * 0.64, H * 0.5)]; [l lineToPoint: NSMakePoint(W * 0.8, H * 0.38)]; [l lineToPoint: NSMakePoint(W * 0.8, H * 0.62)]; [l closePath]; [l fill];
}
@end

@interface FTApp : NSObject <NSApplicationDelegate, NSTextFieldDelegate> @end
@implementation FTApp { NSWindow *_win; NSTextField *_field; NSButton *_signIn; }
- (void)unavailable: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"Could not sign in to FakeTime";
	a.informativeText = @"There is no Pear Account service to sign in to: the account servers are not available."; [a runModal];
}
- (void)cancel: (id)s { [_win close]; }
- (void)controlTextDidChange: (NSNotification *)n { _signIn.enabled = [_field.stringValue stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet].length > 0; }
static NSTextField *Lbl(NSString *s, CGFloat size, NSFontWeight w, NSRect f) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; t.alignment = NSTextAlignmentCenter; t.frame = f; return t;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 640, 647) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden; _win.releasedWhenClosed = NO;
	NSView *v = [FTFlip new]; v.frame = NSMakeRect(0, 0, 640, 647); _win.contentView = v;
	NSBox *top = [[NSBox alloc] initWithFrame: NSMakeRect(0, 65, 640, 1)]; top.boxType = NSBoxSeparator; [v addSubview: top];
	FTIcon *ic = [[FTIcon alloc] initWithFrame: NSMakeRect(279, 75, 82, 82)]; [v addSubview: ic];
	[v addSubview: Lbl(@"Sign in to FakeTime with your Pear Account", 26, NSFontWeightBold, NSMakeRect(87, 181, 466, 70))];
	[v addSubview: Lbl(@"Activate FakeTime to make or receive calls from this Mac", 13, NSFontWeightRegular, NSMakeRect(87, 257, 466, 18))];
	_field = [NSTextField textFieldWithString: @""]; _field.placeholderString = @"Email or Phone Number"; _field.frame = NSMakeRect(213, 299, 214, 28); _field.delegate = self; [v addSubview: _field];
	NSButton *fg = [NSButton buttonWithTitle: @"Forgot password?" target: self action: @selector(unavailable:)]; fg.bordered = NO; fg.contentTintColor = NSColor.linkColor; fg.frame = NSMakeRect(263, 373, 114, 20); [v addSubview: fg];
	NSBox *bot = [[NSBox alloc] initWithFrame: NSMakeRect(0, 586, 640, 1)]; bot.boxType = NSBoxSeparator; [v addSubview: bot];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(cancel:)]; c.frame = NSMakeRect(467, 602, 72, 30); c.bezelStyle = NSBezelStyleRounded; c.keyEquivalent = @"\033"; [v addSubview: c];
	_signIn = [NSButton buttonWithTitle: @"Sign In" target: self action: @selector(unavailable:)]; _signIn.frame = NSMakeRect(549, 602, 72, 30); _signIn.bezelStyle = NSBezelStyleRounded; _signIn.enabled = NO; _signIn.keyEquivalent = @"\r"; [v addSubview: _signIn];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(320, NSMaxY(sf) - 65)];
	[_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	@try {
		NSMenu *bar = MSBuild(kMenuSpec, @"FakeTime", @{}, nil, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"FakeTime: menu bar not built: %@", e); }
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return i.action != NULL; }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; FTApp *d = [FTApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
