/* NetAuthAgent (com.apple.NetAuthAgent): the dialogs of a network volume connection (SMB, AFP, WebDAV, NFS ...).
 * MEASURED on the Mac VM (macOS 26.7.2, 2026-12-18) by `open smb://127.0.0.1/nothere`: the error alert of NetAuthAgent, AXDialog 260 x 282 at (510, 135):
 * icon 66 x 66 (a network volume), header "There was a problem connecting to the server “127.0.0.1”." (EMSG_CONNECTION_FAILED), text EINFO_NO_SERVER
 * ("The server may not exist or it is unavailable at this time. Check the server name or IP address, ..."), one OK button; `open afp://127.0.0.1` gave the same
 * header with EINFO_SAME_MACHINE ("This file server is available on your computer.").  Finder showed its own "Connecting to Server" window meanwhile.
 * LAYOUT FROM THE BUNDLE'S NIBS (loaded at run time, common/SystemNib.h): AuthDialog (window 430 x 286: Connect As: Guest / Registered User / Using an Apple Account,
 * Name, Password, "Remember this password in my keychain", Change Password..., Cancel, Connect) and VolumePassword (window 420 x 140: Password, Cancel, OK).
 * NOT measured: when each shows (the XPC requests com.apple.netauth.user.gui / .sys.gui and .user.auth / .sys.auth), the nib dialogs raised by a real server, the
 * progress panel (nib Progress, 428 x 136), the share picker.  The mount itself is not done here (our NetFS does not exist): this program only asks and prints
 * the answer as  authResponse=connect|cancel;user=..;password=..;remember=0|1 .
 * Modes:  NetAuthAgent --error KEY --server NAME   (KEY: CONNECTION_FAILED, NO_SERVER ... = EMSG_<KEY> with the first EINFO_ text given by --info KEY)
 *         NetAuthAgent --auth smb|afp|webdav|ftp --server NAME [--user NAME]      NetAuthAgent --volume NAME
 * UPDATE 2026-12-19: the credential windows are built from OUR layout/NetAuthAgent.json (common/PearLayout.h), the texts come from OUR Resources/en.lproj; the Mac's nibs and
 * loctable are read only with PEAR_APPLE_RESOURCES=1 (dev comparison).  See README.md.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"
#import "SystemNib.h"
#import "PearLayout.h"

static NSString *const kApp = @"/System/Library/CoreServices/NetAuthAgent.app";
static NSString *T(NSString *k, NSString *fb) { return PearBundleString(kApp, @"Localizable", k, fb); }
static NSString *F1(NSString *f, NSString *a) { return [f stringByReplacingOccurrencesOfString: @"%@" withString: a]; }

@interface H : NSObject @end
@implementation H
- (void)pressed: (NSButton *)b { [NSApp stopModalWithCode: [b.title isEqual: @"Cancel"] ? NSAlertSecondButtonReturn : NSAlertFirstButtonReturn]; }
@end

static int ShowError(NSString *key, NSString *info, NSString *server) {
	NSAlert *al = [NSAlert new];
	al.messageText = F1(T([@"EMSG_" stringByAppendingString: key], @"There was a problem connecting to the server “%@”."), server);
	al.informativeText = T([@"EINFO_" stringByAppendingString: info], @"The server may not exist or it is unavailable at this time. Check the server name or IP address, check your network connection, and then try again.");
	[al addButtonWithTitle: T(@"OK", @"OK")];
	NSImage *i = [[NSImage alloc] initWithContentsOfFile: [kApp stringByAppendingString: @"/Contents/Resources/AFPClient.icns"]]; if (i) al.icon = i;
	[NSApp activateIgnoringOtherApps: YES]; [al runModal]; return 0;
}

static int Ask(NSString *nibName, NSString *msgKey, NSString *msgFallback, NSString *arg, NSString *user) {
	NSWindow *w = PearAppleResources() ? PearNibWindow(PearSystemNib(kApp, nibName), 0) : nil;   /* Apple's nib only for the dev comparison */
	if (!w) {   /* OUR window from layout/NetAuthAgent.json (frames measured on the Mac VM; the texts as shown) */
		w = PearLayoutWindow(PearLayoutLoad(@"NetAuthAgent"), [nibName isEqual: @"AuthDialog"] ? @"auth" : @"volume", nil);
		if (!w) { fprintf(stderr, "NetAuthAgent: layout/NetAuthAgent.json not found\n"); return 3; }
		fprintf(stderr, "NetAuthAgent: layout=own\n");
	}
	H *h = [H new]; NSView *root = w.contentView; __block NSTextField *name = nil, *msg = nil; NSSecureTextField *pw = PearFind(root, [NSSecureTextField class], nil);
	PearWalk(root, ^(NSView *v) {
		if ([v isKindOfClass: [NSButton class]]) { NSButton *b = (NSButton *)v; if ([@[@"Connect", @"Cancel", @"OK"] containsObject: b.title]) { b.target = h; b.action = @selector(pressed:); } }
		if ([v isKindOfClass: [NSTextField class]] && ![v isKindOfClass: [NSSecureTextField class]]) {
			NSTextField *f = (NSTextField *)v; if ([f.stringValue hasPrefix: @"<<"]) msg = f; else if (f.isEditable && f.stringValue.length == 0 && !name) name = f;
		}
	});
	msg.stringValue = F1(T(msgKey, msgFallback), arg);
	if (msg) {   /* the message wraps: it grows downward from its top edge (Apple's auto layout does the same) */
		NSRect r = msg.frame; CGFloat h = ceil([msg.cell cellSizeForBounds: NSMakeRect(0, 0, r.size.width, 10000)].height);
		if (h > r.size.height) { r.origin.y -= h - r.size.height; r.size.height = h; msg.frame = r; }
	}
	if (name && user) name.stringValue = user;
	for (NSView *v in root.subviews) if ([v isKindOfClass: [NSProgressIndicator class]]) v.hidden = YES;
	[w center]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; PearDumpTree(w);
	NSModalResponse r = [NSApp runModalForWindow: w];
	NSButton *rem = PearFind(root, [NSButton class], @"Remember this password in my keychain");
	printf("authResponse=%s;user=%s;password=%s;remember=%d\n", r == NSAlertFirstButtonReturn ? "connect" : "cancel", name.stringValue.UTF8String ?: "", pw.stringValue.UTF8String ?: "", rem.state == NSControlStateValueOn);
	fflush(stdout); return r == NSAlertFirstButtonReturn ? 0 : 1;
}

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *err = nil, *info = @"NO_SERVER", *server = @"server", *auth = nil, *user = nil, *vol = nil;
		for (int i = 1; i + 1 < argc; i++) {
			if (!strcmp(argv[i], "--error")) err = @(argv[i + 1]); if (!strcmp(argv[i], "--info")) info = @(argv[i + 1]); if (!strcmp(argv[i], "--server")) server = @(argv[i + 1]);
			if (!strcmp(argv[i], "--auth")) auth = @(argv[i + 1]); if (!strcmp(argv[i], "--user")) user = @(argv[i + 1]); if (!strcmp(argv[i], "--volume")) vol = @(argv[i + 1]);
		}
		if (err) return ShowError(err, info, server);
		if (auth) return Ask(@"AuthDialog", [auth.uppercaseString stringByAppendingString: @"_MSG"], @"Enter your name and password for the server “%@”.", server, user);
		if (vol) return Ask(@"VolumePassword", @"ENTER_VOLUME_PASSWORD", @"Enter the password for “%@”.", vol, nil);
		fprintf(stderr, "usage: NetAuthAgent --error KEY [--info KEY] --server NAME | --auth smb|afp|webdav|ftp --server NAME [--user NAME] | --volume NAME\n");
		return 2;
	}
}
