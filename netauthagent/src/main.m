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
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"
#import "SystemNib.h"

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
	NSWindow *w = PearNibWindow(PearSystemNib(kApp, nibName), 0);
	if (!w) {   /* our own window with the geometry of the Mac's nib (measured on the Mac VM; the texts are ours or the loctable's when present) */
		fprintf(stderr, "NetAuthAgent: layout=own\n");
		if ([nibName isEqual: @"AuthDialog"]) w = PearFallbackWindow(@"", NSMakeSize(430, 254), NSWindowStyleMaskTitled, @[
			@"db|331,15,86,32|Connect", @"b|247,15,86,32|Cancel", @"l|90,218,322,16|<<message>>", @"i|20,170,64,64|externaldrive.connected.to.line.below", @"s|174,88,236,21|", @"b|13,15,153,32|Change Password…",
			@"f|174,119,236,21|", @"l|90,192,78,16|Connect As:", @"l|90,122,78,16|Name:", @"l|102,91,66,16|Password:", @"c|102,61,272,18|Remember this password in my keychain",
			@"r|172,191,62,18|Guest", @"r|172,169,124,18|Registered User", @"p|167,24,16,16|hidden"]);
		else w = PearFallbackWindow(@"", NSMakeSize(420, 140), NSWindowStyleMaskMiniaturizable, @[   /* the nib's window style is 0x4 */
			@"s|163,61,237,22|", @"l|90,103,312,17|<<message>>", @"l|90,63,67,17|Password:", @"db|323,13,83,32|OK", @"b|240,13,83,32|Cancel", @"i|20,56,64,64|externaldrive.connected.to.line.below"]);
	}
	H *h = [H new]; NSView *root = w.contentView; __block NSTextField *name = nil, *msg = nil; NSSecureTextField *pw = PearFind(root, [NSSecureTextField class], nil);
	PearWalk(root, ^(NSView *v) {
		if ([v isKindOfClass: [NSButton class]]) { NSButton *b = (NSButton *)v; if ([@[@"Connect", @"Cancel", @"OK"] containsObject: b.title]) { b.target = h; b.action = @selector(pressed:); } }
		if ([v isKindOfClass: [NSTextField class]] && ![v isKindOfClass: [NSSecureTextField class]]) {
			NSTextField *f = (NSTextField *)v; if ([f.stringValue hasPrefix: @"<<"]) msg = f; else if (f.isEditable && f.stringValue.length == 0 && !name) name = f;
		}
	});
	msg.stringValue = F1(T(msgKey, msgFallback), arg);
	if (name && user) name.stringValue = user;
	for (NSView *v in root.subviews) if ([v isKindOfClass: [NSProgressIndicator class]]) v.hidden = YES;
	[w center]; [w makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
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
