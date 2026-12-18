/* StageManagerOnboarding (com.apple.windowmanager.StageManagerOnboarding 1.0, LSUIElement): one untitled rounded window 640 x 600 at (320,100), window
 * level 3 (floating), no title bar buttons: the bold heading "Stage Manager", the body text, the picture (a Core Animation package, StageManager_LT.ca /
 * _DK.ca for the light and dark appearance), and two large buttons at the bottom right, "Not Now" and "Turn On Stage Manager".  Measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18).  Menus: app, File, Edit, Format, View, Window, Help (the nib's stock menus).
 * Ours: the same window.  The three texts come from the system app's Localizable.loctable (STAGE_MANAGER_ONBOARDING_*) at run time, the picture is
 * the system app's .ca package loaded through CAPackage when both exist (nothing is drawn without them).  Turn On Stage Manager sets
 * com.apple.WindowManager GloballyEnabled (the preference the Control Center switch writes, see apps/controlcenter-cocoa) and quits; Not Now quits.
 * Not verified: what the original writes on Turn On (not clicked on the Mac VM), the .ca picture on pearOS (QuartzCore may lack CAPackage).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>
#import "MenuSpec.h"
#import "SystemBundle.h"

static const char *kMenu =
"MENU \"StageManagerOnboarding\"\n"
"  \"About StageManagerOnboarding\"\n"
"  null\n"
"  \"Settings…\" key=\",\" mods=0\n"
"  null\n"
"  \"Hide StageManagerOnboarding\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\"\n"
"  null\n"
"  \"Quit StageManagerOnboarding\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"New\" key=\"N\" mods=0\n"
"  \"Open…\" key=\"O\" mods=0\n"
"  null\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  \"Save…\" key=\"S\" mods=0\n"
"  \"Save As…\" key=\"S\" mods=1\n"
"  null\n"
"  \"Page Setup…\" key=\"P\" mods=1\n"
"  \"Print…\" key=\"P\" mods=0\n"
"MENU \"Edit\"\n"
"  \"Undo\" key=\"Z\" mods=0\n"
"  \"Redo\" key=\"Z\" mods=1\n"
"  null\n"
"  \"Cut\" key=\"X\" mods=0\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Paste\" key=\"V\" mods=0\n"
"  \"Paste and Match Style\" key=\"V\" mods=3\n"
"  \"Delete\"\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Format\"\n"
"MENU \"View\"\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\"\n"
"  null\n"
"  \"Bring All to Front\"\n"
"MENU \"Help\"\n"
"  \"StageManagerOnboarding Help\" key=\"?\" mods=0\n";

static NSString *T(NSString *k, NSString *fb) { return PearSystemString(@"StageManagerOnboarding", @"Localizable", k, fb); }

@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end
@interface KeyWindow : NSWindow @end
@implementation KeyWindow - (BOOL)canBecomeKeyWindow { return YES; } @end

/* the picture: the system app's StageManager_LT.ca / StageManager_DK.ca package, or nil */
static CALayer *PictureLayer(BOOL dark) {
	NSString *p = [NSString stringWithFormat: @"/System/Library/CoreServices/StageManagerOnboarding.app/Contents/Resources/StageManager_%@.ca", dark ? @"DK" : @"LT"];
	Class cls = NSClassFromString(@"CAPackage"); if (!cls || ![NSFileManager.defaultManager fileExistsAtPath: p]) return nil;
	NSError *err = nil; id pkg = ((id (*)(id, SEL, NSURL *, NSString *, NSDictionary *, NSError **))objc_msgSend)(cls, NSSelectorFromString(@"packageWithContentsOfURL:type:options:error:"), [NSURL fileURLWithPath: p], @"com.apple.coreanimation-bundle", nil, &err);
	if (!pkg) NSLog(@"CAPackage: %@", err);
	return pkg ? ((CALayer *(*)(id, SEL))objc_msgSend)(pkg, NSSelectorFromString(@"rootLayer")) : nil;
}

@interface AppDelegate : NSObject <NSApplicationDelegate> @property NSWindow *win; @end
@implementation AppDelegate
- (void)notNow: (id)s { [NSApp terminate: nil]; }
- (void)turnOn: (id)s {
	CFPreferencesSetValue(CFSTR("GloballyEnabled"), kCFBooleanTrue, CFSTR("com.apple.WindowManager"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	CFPreferencesSynchronize(CFSTR("com.apple.WindowManager"), kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
	[NSApp terminate: nil];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[KeyWindow alloc] initWithContentRect: NSMakeRect(320, 100, 640, 600) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES; w.level = NSFloatingWindowLevel; self.win = w;
	NSView *c = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 640, 600)]; c.wantsLayer = YES; c.layer.cornerRadius = 26; c.layer.masksToBounds = YES; c.layer.backgroundColor = NSColor.windowBackgroundColor.CGColor; w.contentView = c;
	NSTextField *t = [NSTextField labelWithString: T(@"STAGE_MANAGER_ONBOARDING_TITLE", @"Stage Manager")]; t.font = [NSFont systemFontOfSize: 26 weight: NSFontWeightBold]; t.alignment = NSTextAlignmentCenter; t.frame = NSMakeRect(94, 47, 452, 32); [c addSubview: t];
	NSTextField *b = [NSTextField wrappingLabelWithString: T(@"STAGE_MANAGER_ONBOARDING_BODY_TEXT", @"")]; b.font = [NSFont systemFontOfSize: 13]; b.alignment = NSTextAlignmentCenter; b.frame = NSMakeRect(94, 93, 452, 66); [c addSubview: b];
	BOOL dark = [NSApp.effectiveAppearance bestMatchFromAppearancesWithNames: @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] == NSAppearanceNameDarkAqua;
	CALayer *pic = PictureLayer(dark);
	if (pic) { NSView *pv = [[NSView alloc] initWithFrame: NSMakeRect(107, 174, 426, 320)]; pv.wantsLayer = YES; pv.layer.masksToBounds = YES; CGRect pb = pic.bounds; CGFloat sc = (pb.size.width > 0 && pb.size.height > 0) ? MIN(426 / pb.size.width, 320 / pb.size.height) : 1; pic.anchorPoint = CGPointZero; pic.position = CGPointZero; pic.affineTransform = CGAffineTransformMakeScale(sc, sc); [pv.layer addSublayer: pic]; [c addSubview: pv]; }
	NSButton *no = [NSButton buttonWithTitle: T(@"STAGE_MANAGER_ONBOARDING_SECOND_BUTTON_TITLE", @"Not Now") target: self action: @selector(notNow:)]; no.controlSize = NSControlSizeLarge; no.frame = NSMakeRect(303, 543, 130, 38);
	NSButton *on = [NSButton buttonWithTitle: T(@"STAGE_MANAGER_ONBOARDING_FIRST_BUTTON_TITLE", @"Turn On Stage Manager") target: self action: @selector(turnOn:)]; on.controlSize = NSControlSizeLarge; on.keyEquivalent = @"\r"; on.frame = NSMakeRect(447, 543, 174, 38);
	[c addSubview: no]; [c addSubview: on];
	[w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		app.mainMenu = MSBuild(kMenu, @"StageManagerOnboarding", @{}, nil, nil);
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
