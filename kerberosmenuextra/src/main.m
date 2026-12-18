/* KerberosMenuExtra (com.apple.KerberosMenuExtra, AppSSOKerberos.framework/Support): the key in the menu bar for Kerberos single sign-on.  Measured
 * on the Mac VM (macOS 26.7.2, 2026-12-18, no Kerberos realm set up): LSUIElement, one status item 38 x 30 with a grey key
 * (greyKeyTemplate.tiff of the original's bundle; blackKeyTemplate.tiff is the signed-in one), whose menu is: "Not signed in" and
 * "Network not available" (both greyed), a separator, "Sign In".  Sign In showed nothing within four seconds on that Mac.
 * Texts (NOT_SIGNED_IN, NETWORK_NOT_AVAILABLE, SIGNED_IN_AS_FORMAT) and the two key pictures are read from the original's bundle at run time
 * (common/SystemBundle.h); nothing is copied into the repository.  Signed in is read with klist -s (a ticket in the credential cache); the
 * state with a ticket was NOT measured: it shows "Signed in as <principal>" and the black key, and not the lines the original adds then.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/SystemBundle.h"

static NSString *kBundle = @"/System/Library/PrivateFrameworks/AppSSOKerberos.framework/Support/KerberosMenuExtra.app";
static NSString *S(NSString *key, NSString *fallback) { return PearBundleString(kBundle, @"Localizable", key, fallback); }

static NSString *Principal(void) {       /* the principal of the credential cache, nil when there is no ticket */
	NSTask *t = [NSTask new]; t.executableURL = [NSURL fileURLWithPath: @"/usr/bin/klist"]; NSPipe *p = [NSPipe pipe]; t.standardOutput = p; t.standardError = NSFileHandle.fileHandleWithNullDevice;
	if (![t launchAndReturnError: NULL]) return nil; NSData *d = [p.fileHandleForReading readDataToEndOfFile]; [t waitUntilExit]; if (t.terminationStatus) return nil;
	for (NSString *l in [[[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] componentsSeparatedByString: @"\n"]) if ([l hasPrefix: @"Principal:"] || [l hasPrefix: @"Default principal:"]) return [[l substringFromIndex: [l rangeOfString: @":"].location + 1] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet];
	return nil;
}

@interface KMApp : NSObject <NSApplicationDelegate, NSMenuDelegate> @property (strong) NSStatusItem *item; @end
@implementation KMApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	_item = [NSStatusBar.systemStatusBar statusItemWithLength: 38]; NSMenu *m = [NSMenu new]; m.delegate = self; m.autoenablesItems = NO; _item.menu = m; [self menuNeedsUpdate: m];
}
- (void)menuNeedsUpdate: (NSMenu *)m {
	[m removeAllItems]; NSString *who = Principal(); BOOL in = who != nil;
	NSString *r = [kBundle stringByAppendingPathComponent: in ? @"Contents/Resources/blackKeyTemplate.tiff" : @"Contents/Resources/greyKeyTemplate.tiff"]; NSImage *img = [[NSImage alloc] initWithContentsOfFile: r];
	if (img) { img.template = YES; _item.button.image = img; } else _item.button.title = @"⚿";       /* no bundle (pearOS without Apple files): a plain glyph, not Apple's picture */
	NSMenuItem *a = [m addItemWithTitle: in ? [NSString stringWithFormat: S(@"SIGNED_IN_AS_FORMAT", @"Signed in as %@"), who] : S(@"NOT_SIGNED_IN", @"Not signed in") action: NULL keyEquivalent: @""]; a.enabled = NO;
	if (!in) { NSMenuItem *b = [m addItemWithTitle: S(@"NETWORK_NOT_AVAILABLE", @"Network not available") action: NULL keyEquivalent: @""]; b.enabled = NO; }
	[m addItem: NSMenuItem.separatorItem];
	NSMenuItem *s = [m addItemWithTitle: PearBundleString(kBundle, @"MainMenu", @"Sign In", @"Sign In") action: @selector(signIn:) keyEquivalent: @""]; s.target = self;
}
- (void)signIn: (id)s { /* the original's action showed nothing on a Mac without a realm; with a realm it starts the Kerberos sign-in, which needs AppSSOKerberos (not available here) */ }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("%s / %s / %s\n", S(@"NOT_SIGNED_IN", @"Not signed in").UTF8String, S(@"NETWORK_NOT_AVAILABLE", @"Network not available").UTF8String, Principal() ? Principal().UTF8String : "(no ticket)"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyAccessory; KMApp *d = [KMApp new]; a.delegate = d; [a run];
	}
	return 0;
}
