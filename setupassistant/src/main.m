/* Setup Assistant (com.apple.SetupAssistant) as a program on the Mac's AppKit: the page "Update Mac Automatically" that the original shows first on a configured Mac (macOS 26.7.2, Mac VM, 2026-12-18): a blurred full-screen backdrop and an 800x600 rounded white panel at (240,100) with the update icon, a bold title, the explanation, "Only Download Automatically" bottom left and "Continue" bottom right.
 * Behaviour: Continue stores AutomaticallyInstallMacOSUpdates = YES and AutomaticDownload = YES, "Only Download Automatically" stores AutomaticallyInstallMacOSUpdates = NO and AutomaticDownload = YES, in the com.apple.SoftwareUpdate domain (current user; the system domain needs root); then the assistant quits, as it has no further page here.  The later pages (language, network, account) are not written.
 * Written for pearOS (docs/development/DEFAULT-APPS.md), BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

@interface Panel : NSView @end
@implementation Panel
- (BOOL)isFlipped { return YES; }
@end

@interface AppDel : NSObject <NSApplicationDelegate> @property (strong) NSWindow *backdrop, *window; @end
@implementation AppDel
static NSTextField *L(NSString *t, NSFont *f, NSColor *c, NSRect r) { NSTextField *x = [NSTextField wrappingLabelWithString: t]; x.font = f; x.textColor = c; x.frame = r; return x; }
static void Store(BOOL install) {
	CFStringRef d = CFSTR("com.apple.SoftwareUpdate");
	CFPreferencesSetAppValue(CFSTR("AutomaticDownload"), kCFBooleanTrue, d);
	CFPreferencesSetAppValue(CFSTR("AutomaticallyInstallMacOSUpdates"), install ? kCFBooleanTrue : kCFBooleanFalse, d);
	CFPreferencesAppSynchronize(d);
}
- (void)onlyDownload: (id)s { Store(NO); [NSApp terminate: nil]; }
- (void)cont: (id)s { Store(YES); [NSApp terminate: nil]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSScreen *sc = NSScreen.screens.firstObject; NSRect sf = sc.frame;
	NSWindow *b = [[NSWindow alloc] initWithContentRect: sf styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; b.releasedWhenClosed = NO; b.level = NSNormalWindowLevel - 1; b.opaque = NO; b.backgroundColor = NSColor.clearColor;
	NSVisualEffectView *ve = [[NSVisualEffectView alloc] initWithFrame: sf]; ve.blendingMode = NSVisualEffectBlendingModeBehindWindow; ve.material = NSVisualEffectMaterialUnderWindowBackground; ve.state = NSVisualEffectStateActive; b.contentView = ve; self.backdrop = b; [b orderFront: nil];
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 800, 600) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO]; w.releasedWhenClosed = NO; w.restorable = NO; w.opaque = NO; w.backgroundColor = NSColor.clearColor; w.hasShadow = YES;
	[w setFrame: NSMakeRect(240, sf.size.height - 100 - 600, 800, 600) display: NO]; self.window = w;
	Panel *v = [[Panel alloc] initWithFrame: NSMakeRect(0, 0, 800, 600)]; v.wantsLayer = YES; v.layer.backgroundColor = NSColor.whiteColor.CGColor; v.layer.cornerRadius = 26; v.layer.masksToBounds = YES; w.contentView = v;
	NSImageView *im = [NSImageView imageViewWithImage: [NSImage imageWithSystemSymbolName: @"gearshape" accessibilityDescription: nil]]; im.contentTintColor = NSColor.systemBlueColor; im.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 74 weight: NSFontWeightRegular]; im.frame = NSMakeRect(172, 68, 90, 90); [v addSubview: im];
	[v addSubview: L(@"Update Mac Automatically", [NSFont boldSystemFontOfSize: 15], [NSColor colorWithWhite: 0.1 alpha: 1], NSMakeRect(175, 185, 460, 20))];
	[v addSubview: L(@"Future software updates will be automatically downloaded and installed for you as they’re released. You can manage this in Software Update settings.", [NSFont systemFontOfSize: 15], [NSColor colorWithWhite: 0.45 alpha: 1], NSMakeRect(175, 205, 450, 70))];
	NSButton *o = [NSButton buttonWithTitle: @"Only Download Automatically" target: self action: @selector(onlyDownload:)]; o.bezelStyle = NSBezelStyleRounded; o.frame = NSMakeRect(20, 544, 205, 36); o.keyEquivalent = @""; [v addSubview: o];
	NSButton *c = [NSButton buttonWithTitle: @"Continue" target: self action: @selector(cont:)]; c.bezelStyle = NSBezelStyleRounded; c.frame = NSMakeRect(652, 544, 128, 36); c.keyEquivalent = @"\r"; [v addSubview: c];
	[w makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; AppDel *d = [AppDel new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = [[NSMenu alloc] initWithTitle: @"Setup Assistant"]; [bar addItemWithTitle: @"Setup Assistant" action: nil keyEquivalent: @""].submenu = a;
		[a addItemWithTitle: @"Quit Setup Assistant" action: @selector(terminate:) keyEquivalent: @"q"];
		[app run];
	}
	return 0;
}
