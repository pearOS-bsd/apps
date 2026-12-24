/* SecurityAgent (com.apple.SecurityAgent): the password windows of authd and securityd.
 *
 * On the Mac: /System/Library/Frameworks/Security.framework/Versions/A/MachServices/SecurityAgent.bundle, LaunchAgent com.apple.security.agent (closed source).
 * Its clients are open source and are the specification of the wire: authd (Security/upstream/apple-Security/OSX/authd/agent.c) and securityd
 * (securityd/src/agentquery.cpp).  One XPC connection is one mechanism: _agent_request_create (_agent_plugin, _agent_mechanism), _agent_request_invoke
 * (_agent_hints, _agent_context, _agent_immutable_hints: arrays of {_item_name, _item_value, _item_flags, _item_type}), _agent_request_deactivate,
 * _agent_request_interrupt, _agent_request_destroy.  The answer of invoke is _agent_reply_result with an AuthorizationResult and the context items:
 * username and password for builtin:authenticate (authd then has authorizationhost check them), password / allow / remember-action for securityd's
 * keychain questions.  Nothing is checked or granted here.  Texts and button titles: SecurityAgent's *.loctable of macOS 26.7.2.
 *
 * Served: builtin: authenticate, confirm-access-password, confirm-access-user-password, unlock-keychain, new-passphrase, change-passphrase,
 * generic-new-passphrase, generic-unlock, generic-unlock-kcblob (every one authd and securityd create).  Not served: plug-ins of others, the login
 * window instance.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

/* libxpc under names of our own (asm labels): the SDK of Xcode declares these with object types (Cocoa imports them), our SDK does not. */
typedef void *xpc_ref;
#define xpc_connection_create_mach_service ag_xpc_connection_create_mach_service
#define xpc_connection_set_event_handler ag_xpc_connection_set_event_handler
#define xpc_connection_resume ag_xpc_connection_resume
#define xpc_connection_send_message ag_xpc_connection_send_message
#define xpc_connection_get_euid ag_xpc_connection_get_euid
#define xpc_get_type ag_xpc_get_type
#define xpc_dictionary_create ag_xpc_dictionary_create
#define xpc_dictionary_create_reply ag_xpc_dictionary_create_reply
#define xpc_dictionary_get_string ag_xpc_dictionary_get_string
#define xpc_dictionary_get_value ag_xpc_dictionary_get_value
#define xpc_dictionary_get_data ag_xpc_dictionary_get_data
#define xpc_dictionary_set_string ag_xpc_dictionary_set_string
#define xpc_dictionary_set_uint64 ag_xpc_dictionary_set_uint64
#define xpc_dictionary_set_data ag_xpc_dictionary_set_data
#define xpc_dictionary_set_value ag_xpc_dictionary_set_value
#define xpc_array_create ag_xpc_array_create
#define xpc_array_get_count ag_xpc_array_get_count
#define xpc_array_get_value ag_xpc_array_get_value
#define xpc_array_append_value ag_xpc_array_append_value
#undef xpc_retain		/* a macro in the SDK of Xcode */
#define xpc_retain ag_xpc_retain
#undef xpc_release
#define xpc_release ag_xpc_release
#define _xpc_type_dictionary ag_xpc_type_dictionary
#define _xpc_type_array ag_xpc_type_array
extern xpc_ref xpc_connection_create_mach_service(const char *name, void *q, unsigned long long flags) __asm__("_xpc_connection_create_mach_service");
extern void xpc_connection_set_event_handler(xpc_ref c, void (^h)(xpc_ref)) __asm__("_xpc_connection_set_event_handler");
extern void xpc_connection_resume(xpc_ref c) __asm__("_xpc_connection_resume");
extern void xpc_connection_send_message(xpc_ref c, xpc_ref m) __asm__("_xpc_connection_send_message");
extern unsigned int xpc_connection_get_euid(xpc_ref c) __asm__("_xpc_connection_get_euid");
extern void *xpc_get_type(xpc_ref o) __asm__("_xpc_get_type");
extern xpc_ref xpc_dictionary_create(const char *const *k, const xpc_ref *v, size_t n) __asm__("_xpc_dictionary_create");
extern xpc_ref xpc_dictionary_create_reply(xpc_ref m) __asm__("_xpc_dictionary_create_reply");
extern const char *xpc_dictionary_get_string(xpc_ref d, const char *k) __asm__("_xpc_dictionary_get_string");
extern xpc_ref xpc_dictionary_get_value(xpc_ref d, const char *k) __asm__("_xpc_dictionary_get_value");
extern const void *xpc_dictionary_get_data(xpc_ref d, const char *k, size_t *len) __asm__("_xpc_dictionary_get_data");
extern void xpc_dictionary_set_string(xpc_ref d, const char *k, const char *v) __asm__("_xpc_dictionary_set_string");
extern void xpc_dictionary_set_uint64(xpc_ref d, const char *k, uint64_t v) __asm__("_xpc_dictionary_set_uint64");
extern void xpc_dictionary_set_data(xpc_ref d, const char *k, const void *p, size_t n) __asm__("_xpc_dictionary_set_data");
extern void xpc_dictionary_set_value(xpc_ref d, const char *k, xpc_ref v) __asm__("_xpc_dictionary_set_value");
extern xpc_ref xpc_array_create(const xpc_ref *o, size_t n) __asm__("_xpc_array_create");
extern size_t xpc_array_get_count(xpc_ref a) __asm__("_xpc_array_get_count");
extern xpc_ref xpc_array_get_value(xpc_ref a, size_t i) __asm__("_xpc_array_get_value");
extern void xpc_array_append_value(xpc_ref a, xpc_ref v) __asm__("_xpc_array_append_value");
extern xpc_ref xpc_retain(xpc_ref o) __asm__("_xpc_retain");
extern void xpc_release(xpc_ref o) __asm__("_xpc_release");
extern const char ag_xpc_type_dictionary __asm__("__xpc_type_dictionary"), ag_xpc_type_array __asm__("__xpc_type_array");

enum { ALLOW = 0, DENY = 1, UNDEFINED = 2, CANCELED = 3 };	/* AuthorizationResult */
enum { ITEM_STRING = 2 };					/* authd's authitems.h */

/* one connection of authd or securityd */
@interface Agent : NSObject
@property (nonatomic) xpc_ref peer, reply;			/* reply: the invoke that waits for the window */
@property (nonatomic, copy) NSString *mechanism;
@property (nonatomic, strong) NSDictionary<NSString *, NSData *> *hints;
@property (nonatomic) BOOL gone;
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *typed;	/* what the last window held, for a repeated question */
@end
@implementation Agent @end

static NSString *Str(Agent *a, NSString *key) {
	NSData *d = a.hints[key];
	if (!d) return nil;
	NSUInteger n = d.length; const char *p = d.bytes;
	while (n && !p[n - 1]) n--;
	NSString *s = [[NSString alloc] initWithBytes: p length: n encoding: NSUTF8StringEncoding];
	return s.length ? s : nil;
}
static int Int(Agent *a, NSString *key) { int v = 0; NSData *d = a.hints[key]; if (d.length >= 4) [d getBytes: &v length: 4]; return v; }

static NSDictionary *Items(xpc_ref array) {
	NSMutableDictionary *o = [NSMutableDictionary dictionary];
	if (!array || xpc_get_type(array) != (void *)&_xpc_type_array) return o;
	for (size_t i = 0; i < xpc_array_get_count(array); i++) {
		xpc_ref d = xpc_array_get_value(array, i);
		if (xpc_get_type(d) != (void *)&_xpc_type_dictionary) continue;
		const char *k = xpc_dictionary_get_string(d, "_item_name"); size_t n = 0; const void *p = xpc_dictionary_get_data(d, "_item_value", &n);
		NSString *key = k ? [NSString stringWithUTF8String: k] : nil;
		if (key && p) o[key] = [NSData dataWithBytes: p length: n];
	}
	return o;
}
static void Item(xpc_ref array, const char *name, NSString *value, uint64_t flags) {
	xpc_ref d = xpc_dictionary_create(0, 0, 0); const char *s = value.UTF8String;
	xpc_dictionary_set_string(d, "_item_name", name);
	xpc_dictionary_set_data(d, "_item_value", s, strlen(s));
	xpc_dictionary_set_uint64(d, "_item_flags", flags);
	xpc_dictionary_set_uint64(d, "_item_type", ITEM_STRING);
	xpc_array_append_value(array, d);
	xpc_release(d);
}
static void Send(xpc_ref peer, xpc_ref r, const char *kind, int result) {
	xpc_dictionary_set_string(r, "_agent_reply_key", kind);
	if (result >= 0) xpc_dictionary_set_uint64(r, "_agent_reply_result_value", (uint64_t)result);
	xpc_connection_send_message(peer, r);
	xpc_release(r);
}
/* the answer of the pending invoke */
static void Answer(Agent *a, int result, NSDictionary<NSString *, NSString *> *context) {
	xpc_ref r = a.reply; a.reply = NULL;
	if (!r) return;
	xpc_ref c = xpc_array_create(0, 0), h = xpc_array_create(0, 0);
	for (NSString *k in context) Item(c, k.UTF8String, context[k], [k isEqualToString: @"username"] ? 1 /* extractable */ : 0);
	xpc_dictionary_set_value(r, "_agent_context", c);
	xpc_dictionary_set_value(r, "_agent_hints", h);
	xpc_release(c); xpc_release(h);
	fprintf(stderr, "SecurityAgent: %s: result %d\n", a.mechanism.UTF8String, result);
	Send(a.peer, r, "_agent_reply_result", result);
}

/* the program that asks: the name of its application, else of its file */
static NSString *ClientName(NSString *path) {
	if (!path) return @"An application";
	if ([path hasPrefix: @"file:"]) path = [NSURL URLWithString: path].path ?: path;
	for (NSString *c in path.pathComponents.reverseObjectEnumerator) if ([c hasSuffix: @".app"]) return c.stringByDeletingPathExtension;
	return path.lastPathComponent;
}

/* SecurityAgent::Reason (securityd agentclient.h), the "reason" hint of a repeated question */
enum { R_INVALID = 21, R_NULL = 31, R_SIMPLE = 32, R_REPEATED = 33, R_UNACCEPTABLE = 34, R_OLD_WRONG = 35, R_TOO_MANY = 61 };

typedef NS_ENUM(NSInteger, Kind) { kAuthenticate, kConfirm, kConfirmUser, kUnlock, kNewPassword, kChangePassword, kGenericNew, kGenericGet };

static Kind KindOf(NSString *m) {
	if ([m isEqualToString: @"authenticate"]) return kAuthenticate;
	if ([m isEqualToString: @"confirm-access-password"]) return kConfirm;
	if ([m isEqualToString: @"confirm-access-user-password"]) return kConfirmUser;
	if ([m isEqualToString: @"new-passphrase"]) return kNewPassword;
	if ([m isEqualToString: @"change-passphrase"]) return kChangePassword;
	if ([m isEqualToString: @"generic-new-passphrase"]) return kGenericNew;
	if ([m hasPrefix: @"generic-unlock"]) return kGenericGet;
	return kUnlock;
}

/* The windows are those of SecurityAgent's nibs on macOS 26.7.2, measured on the screen (points, from the top left corner): the lock at the left, the text and the
 * form at its right, the help button at the bottom left, the other buttons at the bottom right. */
@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end

@interface Panel : NSPanel @end
@implementation Panel - (BOOL)canBecomeKeyWindow { return YES; } - (BOOL)canBecomeMainWindow { return YES; } @end

enum { B_CANCEL = 1, B_OK, B_ALWAYS, B_RESET };

@interface Dialog : NSObject <NSTextFieldDelegate>
@property (nonatomic, strong) Panel *window;
@property (nonatomic, strong) NSView *view;
@property (nonatomic, strong) NSTextField *user, *current, *password, *verify, *shown, *shownVerify;
@property (nonatomic, strong) NSButton *show;
@property (nonatomic, strong) id assistant;	/* SFPasswordAssistantInspectorController of SecurityInterface.framework */
@property (nonatomic) Kind kind;
@end

static NSTextField *Label(NSView *v, NSString *s, NSRect f, NSFont *font) {
	NSTextField *l = [NSTextField wrappingLabelWithString: s];
	l.font = font; l.selectable = NO; l.frame = f;
	CGFloat h = [l.cell cellSizeForBounds: NSMakeRect(0, 0, f.size.width, 1000)].height;
	l.frame = NSMakeRect(f.origin.x, f.origin.y, f.size.width, h);
	[v addSubview: l];
	return l;
}

@implementation Dialog
- (NSButton *)button: (NSString *)title frame: (NSRect)f tag: (NSInteger)tag {
	NSButton *b = [NSButton buttonWithTitle: title target: self action: @selector(press:)];
	b.frame = f; b.tag = tag;
	/* pearOS draws the button title "Deny" squeezed to half its width (AppKit on pearOS, cause not found; "Deny " draws right): a space is added, the name stays "Deny" */
	if ([title isEqualToString: @"Deny"]) { b.title = @"Deny "; b.accessibilityLabel = title; }
	[self.view addSubview: b];
	return b;
}
- (void)press: (NSButton *)b {
	if (b.tag == B_OK && self.verify && ![[self text: self.password] isEqualToString: [self text: self.verify]]) {
		[self alert: @"Your password is not the same as the verify password." detail: @"Try entering your information again."];
		return;
	}
	[NSApp stopModalWithCode: b.tag];
}
- (void)help: (id)sender {	/* the help pages of the Mac's buttons (opened by the system's help viewer); by name, the open headers do not declare NSHelpManager */
	id manager = [NSClassFromString(@"NSHelpManager") performSelector: NSSelectorFromString(@"sharedHelpManager")];
	[manager performSelector: NSSelectorFromString(@"openHelpAnchor:inBook:") withObject: self.kind == kNewPassword || self.kind == kChangePassword ? @"mchlp1086" : @"mchlp1088" withObject: nil];
}
- (void)alert: (NSString *)message detail: (NSString *)detail {
	NSAlert *al = [NSAlert new];
	al.messageText = message; al.informativeText = detail ?: @"";
	[al addButtonWithTitle: @"OK"];
	/* asked from inside the window's modal session: before it, runModalForWindow: would order the window over its own sheet */
	[self performSelector: @selector(present:) withObject: al afterDelay: 0.3 inModes: @[ NSRunLoopCommonModes ]];
}
- (void)present: (NSAlert *)al {
	[al beginSheetModalForWindow: self.window completionHandler: nil];
	/* pearOS's window server leaves a sheet of a modal panel behind the panel: it is put above it */
	al.window.level = self.window.level + 1;
	[al.window orderFrontRegardless];
}
/* the label at the left of a field, right aligned on the column of the Mac's */
- (NSTextField *)row: (NSString *)label y: (CGFloat)y edge: (CGFloat)edge right: (CGFloat)right secure: (BOOL)secure {
	NSTextField *l = [NSTextField labelWithString: label];
	l.alignment = NSTextAlignmentRight;
	l.frame = NSMakeRect(edge - 170, y - l.intrinsicContentSize.height / 2, 170, l.intrinsicContentSize.height);
	[self.view addSubview: l];
	NSRect f = NSMakeRect(edge + 9, y - 12, right - edge - 9, 24);
	NSTextField *t = secure ? [[NSSecureTextField alloc] initWithFrame: f] : [[NSTextField alloc] initWithFrame: f];
	t.accessibilityLabel = label;
	[self.view addSubview: t];
	return t;
}
/* the meter, the key button and the Password Assistant are Apple's own (SecurityInterface.framework), as in the Mac's SecurityAgent */
- (void)assistantFor: (NSTextField *)field keyAt: (NSPoint)key meterAt: (CGFloat)y left: (CGFloat)left width: (CGFloat)width {
	[[NSBundle bundleWithPath: @"/System/Library/Frameworks/SecurityInterface.framework"] load];
	Class controller = NSClassFromString(@"SFPasswordAssistantInspectorController"), meter = NSClassFromString(@"SFPasswordStrengthView"), button = NSClassFromString(@"SFPasswordAssistantButton");
	if (!controller || !meter || !button) { fprintf(stderr, "SecurityAgent: no SecurityInterface.framework: no password assistant\n"); return; }
	id c = [controller new];
	[c performSelector: @selector(setBaseWindow:) withObject: self.window];
	[c performSelector: @selector(setNewPasswordField:) withObject: field];
	if (self.current) [c performSelector: @selector(setOriginalPasswordField:) withObject: self.current];
	if (self.verify) [c performSelector: @selector(setVerifyPasswordField:) withObject: self.verify];
	NSButton *k = [[button alloc] initWithFrame: NSMakeRect(key.x - 10, key.y - 13, 20, 26)];
	k.target = self; k.action = @selector(showAssistant:);
	k.accessibilityLabel = @"Password Assistant";
	k.imageScaling = NSImageScaleProportionallyDown;
	if (!k.image) {	/* the button looks its picture up by name: on pearOS that finds nothing, so it comes from the framework's bundle */
		k.image = [[NSBundle bundleWithPath: @"/System/Library/Frameworks/SecurityInterface.framework"] imageForResource: @"key"];
		if (k.image) { k.imagePosition = NSImageOnly; k.title = @""; }
	}
	[self.view addSubview: k];
	/* the meter loads SFPasswordStrengthView.nib: without the framework's resources (macdeps) it raises, and the window must still open */
	@try {
		NSView *m = [[meter alloc] initWithFrame: NSMakeRect(left, y, width, 36)];
		[m performSelector: @selector(setNewPasswordField:) withObject: field];
		[m performSelector: @selector(setInspectorController:) withObject: c];
		[self.view addSubview: m];
	} @catch (NSException *e) { fprintf(stderr, "SecurityAgent: no password strength meter: %s\n", e.reason.UTF8String); }
	self.assistant = c;
}
/* the panel takes events in the modal loop and stays above the window that asks, as on the Mac */
- (void)showAssistant: (id)sender {
	[self.assistant performSelector: @selector(showPasswordAssistantPanel:) withObject: sender];
	NSPanel *p = [self.assistant performSelector: @selector(passwordAssistantPanel)];
	if ([p isKindOfClass: NSPanel.class]) p.worksWhenModal = YES;
	p.level = self.window.level + 1;
}
/* "Show password": a plain field takes the place of the secure one */
- (NSString *)text: (NSTextField *)f { return self.show.state == NSControlStateValueOn && f == self.password ? self.shown.stringValue : self.show.state == NSControlStateValueOn && f == self.verify && self.shownVerify ? self.shownVerify.stringValue : f.stringValue; }
- (NSTextField *)plain: (NSTextField *)secure {
	NSTextField *t = [[NSTextField alloc] initWithFrame: secure.frame];
	t.hidden = YES; t.accessibilityLabel = secure.accessibilityLabel;
	[self.view addSubview: t];
	return t;
}
- (void)toggle: (NSButton *)b {
	BOOL on = b.state == NSControlStateValueOn;
	NSArray *pairs = self.verify ? @[@[self.password, self.shown], @[self.verify, self.shownVerify]] : @[@[self.password, self.shown]];
	for (NSArray *p in pairs) {
		NSTextField *from = on ? p[0] : p[1], *to = on ? p[1] : p[0];
		to.stringValue = from.stringValue; from.stringValue = @"";
		to.hidden = NO; from.hidden = YES;
	}
	[self.window makeFirstResponder: on ? self.shown : self.password];
}

- (instancetype)initWithAgent: (Agent *)a {
	if (!(self = [super init])) return nil;
	self.kind = KindOf(a.mechanism);
	NSString *path = Str(a, @"client-path"), *client = ClientName(path), *keychain = Str(a, @"keychain-path").lastPathComponent;
	if ([keychain hasSuffix: @".keychain-db"] || [keychain hasSuffix: @".keychain"]) keychain = keychain.stringByDeletingPathExtension;
	if (!keychain) keychain = @"login";
	Kind kind = self.kind;
	CGFloat w = kind == kGenericNew || kind == kGenericGet ? 442 : 437, h = 153;
	switch (kind) {
		case kNewPassword: h = 239; break;
		case kChangePassword: h = 296; break;
		case kGenericNew: h = 261; break;
		case kGenericGet: h = 185; break;
		case kConfirm: h = 183; break;
		case kConfirmUser: h = 213; break;
		case kAuthenticate: h = 213; break;
		default: break;
	}
	self.window = [[Panel alloc] initWithContentRect: NSMakeRect(0, 0, w, h) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.window.titlebarAppearsTransparent = YES;
	self.window.titleVisibility = NSWindowTitleHidden;
	self.window.releasedWhenClosed = NO;
	self.window.hidesOnDeactivate = NO;
	self.view = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, w, h)];
	self.window.contentView = self.view;
	NSImageView *lock = [[NSImageView alloc] initWithFrame: NSMakeRect(20, 18, 64, 64)];
	lock.image = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/LockedIcon.icns"] ?: [NSImage imageNamed: NSImageNameCaution];
	lock.imageScaling = NSImageScaleProportionallyUpOrDown;
	[self.view addSubview: lock];
	if (path) {	/* the icon of the program that asks, on the lower right of the lock */
		NSString *file = [path hasPrefix: @"file:"] ? [NSURL URLWithString: path].path ?: path : path;
		NSRange app = [file rangeOfString: @".app/"];
		if (app.location != NSNotFound) file = [file substringToIndex: app.location + 4];
		NSImageView *badge = [[NSImageView alloc] initWithFrame: NSMakeRect(52, 50, 32, 32)];
		badge.image = [NSWorkspace.sharedWorkspace iconForFile: file];
		[self.view addSubview: badge];
	}

	/* the title and the text, at the right of the lock */
	NSString *title = nil, *message = nil;
	if (kind == kAuthenticate) {
		title = [NSString stringWithFormat: @"%@ wants to make changes.", client];
		NSString *group = Str(a, @"require-user-in-group"), *custom = Str(a, @"prompt") ?: Str(a, @"descriptionen") ?: Str(a, @"description");
		NSString *user = Str(a, @"suggested-user");
		if (!user && [group isEqualToString: @"admin"]) message = @"Enter an administrator\u2019s name and password to allow this.";
		else if (!user && group) message = [NSString stringWithFormat: @"Enter the name and password of a user in the \u201c%@\u201d group to allow this.", group];
		else message = @"Enter your password to allow this.";
		if (custom) message = [NSString stringWithFormat: @"%@\n\n%@", custom, message];
	} else if (kind == kConfirm) {
		title = [NSString stringWithFormat: @"%@ wants to use your confidential information stored in \u201c%@\u201d in your keychain.", client, Str(a, @"keychain-item-name") ?: @""];
		message = [NSString stringWithFormat: @"To allow this, enter the \u201c%@\u201d keychain password.", keychain];
		int validity = Int(a, @"client-signature-validity");	/* the OSStatus of securityd's code check of the client */
		if (validity == -67061) message = [NSString stringWithFormat: @"\u201c%@\u201d has been altered on disk. You might be running something that is pretending to be \u201c%@\u201d. %@", client, client, message];
		else if (validity == -67063) message = [NSString stringWithFormat: @"\u201c%@\u201d has been modified while running and no longer conforms to what was installed on disk. %@", client, message];
		else if (validity) message = [NSString stringWithFormat: @"The authenticity of \u201c%@\u201d cannot be verified. %@", client, message];
	} else if (kind == kConfirmUser) {
		title = [NSString stringWithFormat: @"%@ wants to make changes. Enter an administrator\u2019s name and password to allow this.", client];
		message = [NSString stringWithFormat: @"%@ wants to use the \u201c%@\u201d keychain.", client, keychain];
	} else if (kind == kUnlock) {
		title = [NSString stringWithFormat: @"%@ wants to use the \u201c%@\u201d keychain.", client, keychain];
		message = @"Please enter the keychain password.";
	} else if (kind == kNewPassword || kind == kChangePassword) {
		title = [NSString stringWithFormat: @"Enter a new password for the keychain \u201c%@\u201d.", keychain];
	} else title = Str(a, @"prompt");	/* the program's own prompt of SecItemExport / SecItemImport, often none */
	CGFloat y = 19;
	if (title) y += Label(self.view, title, NSMakeRect(93, y, w - 112, 17), [NSFont boldSystemFontOfSize: 13]).frame.size.height + 7;
	if (message) y += Label(self.view, message, NSMakeRect(93, y, w - 112, 14), [NSFont systemFontOfSize: 11]).frame.size.height;

	/* the form; a longer text pushes it down and makes the window taller */
	CGFloat extra = 0, rows;
	switch (kind) {
		case kNewPassword: rows = 78; break;
		case kChangePassword: rows = 104; break;
		case kGenericNew: case kGenericGet: rows = 77; break;
		case kConfirm: rows = 107; break;
		case kConfirmUser: rows = 110; break;
		case kAuthenticate: rows = 110; break;
		default: rows = 77; break;
	}
	if (y + 7 > rows - 12) extra = y + 7 - (rows - 12);
	rows += extra; h += extra;
	if (kind == kNewPassword) {
		self.password = [self row: @"New Password:" y: rows edge: 187 right: 387 secure: YES];
		self.verify = [self row: @"Verify:" y: rows + 33 edge: 187 right: 387 secure: YES];
		[self assistantFor: self.password keyAt: NSMakePoint(406, rows) meterAt: rows + 53 left: 196 width: 191];
	} else if (kind == kChangePassword) {
		self.current = [self row: @"Current Password:" y: rows edge: 130 + 0 right: 387 secure: YES];
		self.password = [self row: @"New Password:" y: rows + 32 edge: 130 right: 387 secure: YES];
		self.verify = [self row: @"Verify:" y: rows + 64 edge: 130 right: 387 secure: YES];
		[self assistantFor: self.password keyAt: NSMakePoint(406, rows + 32) meterAt: rows + 84 left: 139 width: 248];
	} else if (kind == kGenericNew || kind == kGenericGet) {
		self.password = [self row: @"Password:" y: rows edge: 154 right: 391 secure: YES];
		CGFloat check = rows + 32;
		if (kind == kGenericNew) {
			self.verify = [self row: @"Verify:" y: rows + 32 edge: 154 right: 391 secure: YES];
			[self assistantFor: self.password keyAt: NSMakePoint(410, rows) meterAt: rows + 52 left: 163 width: 228];
			check = rows + 113;
			self.shownVerify = [self plain: self.verify];
		}
		self.shown = [self plain: self.password];
		self.show = [NSButton checkboxWithTitle: @"Show password" target: self action: @selector(toggle:)];
		self.show.frame = NSMakeRect(163, check - 9, 200, 18);
		[self.view addSubview: self.show];
	} else if (kind == kAuthenticate || kind == kConfirmUser) {
		self.user = [self row: @"User Name:" y: rows edge: 170 right: 418 secure: NO];
		self.password = [self row: @"Password:" y: rows + 29 edge: 170 right: 418 secure: YES];
		self.user.stringValue = Str(a, @"suggested-user") ?: @"";
	} else self.password = [self row: @"Password:" y: rows edge: 155 right: 418 secure: YES];

	CGFloat bottom = h - 43;
	NSButton *help = [NSButton buttonWithTitle: @"" target: self action: @selector(help:)];
	help.bezelStyle = NSBezelStyleHelpButton; help.frame = NSMakeRect(19, bottom, 24, 24);
	[self.view addSubview: help];
	if (kind == kConfirm) {	/* no default button: Return does not allow, Escape denies */
		[self button: @"Always Allow" frame: NSMakeRect(95, bottom, 104, 24) tag: B_ALWAYS];
		[self button: @"Deny" frame: NSMakeRect(243, bottom, 80, 24) tag: B_CANCEL].keyEquivalent = @"\033";
		[self button: @"Allow" frame: NSMakeRect(333, bottom, 80, 24) tag: B_OK];
	} else {
		BOOL confirm = kind == kConfirmUser;
		NSButton *cancel = [self button: confirm ? @"Deny" : @"Cancel" frame: NSMakeRect(w - 167, bottom, 68, 24) tag: B_CANCEL];
		NSButton *ok = [self button: confirm ? @"Allow" : @"OK" frame: NSMakeRect(w - 87, bottom, 68, 24) tag: B_OK];
		cancel.keyEquivalent = @"\033";
		if (!confirm) ok.keyEquivalent = @"\r";
		if (kind == kChangePassword && [Str(a, @"show-reset") isEqualToString: @"YES"]) [self button: @"Reset Password" frame: NSMakeRect(52, bottom, 120, 24) tag: B_RESET];
	}
	[self.window setContentSize: NSMakeSize(w, h)];
	self.view.frame = NSMakeRect(0, 0, w, h);
	return self;
}
@end

@interface Server : NSObject
@property (nonatomic, strong) NSMutableArray<Agent *> *queue;
@property (nonatomic, strong) Agent *current;
@end

@implementation Server
- (instancetype)init { if ((self = [super init])) _queue = [NSMutableArray array]; return self; }

- (void)invoke: (Agent *)a {
	[self.queue addObject: a];
	[self pump];
}
- (void)cancel: (Agent *)a {
	if (a == self.current) { a.gone = YES; [NSApp abortModal]; }
	else if ([self.queue containsObject: a]) { [self.queue removeObject: a]; Answer(a, CANCELED, @{}); }
}
- (void)pump {
	if (self.current) return;
	while (self.queue.count) {
		Agent *a = self.queue.firstObject; [self.queue removeObjectAtIndex: 0];
		self.current = a;
		[self show: a];
		self.current = nil;
	}
}

- (void)show: (Agent *)a {
	Dialog *d = [[Dialog alloc] initWithAgent: a];
	Kind kind = d.kind;
	NSWindow *w = d.window;
	int reason = Int(a, @"reason");
	if (reason < R_INVALID) reason = 0;	/* the first question of a new or changed password says why it asks (newDatabase 11, changePassphrase 12) */
	if (reason) {	/* asked again: what was typed stays in the fields, as on the Mac */
		d.current.stringValue = a.typed[@"current"] ?: @"";
		d.password.stringValue = a.typed[@"password"] ?: @"";
		d.verify.stringValue = a.typed[@"verify"] ?: @"";
		if (a.typed[@"username"]) d.user.stringValue = a.typed[@"username"];
	}
	w.level = NSModalPanelWindowLevel;
	w.accessibilitySubrole = NSAccessibilitySystemDialogSubrole;
	NSRect s = NSScreen.mainScreen.frame;
	[w setFrameOrigin: NSMakePoint(NSMidX(s) - w.frame.size.width / 2, NSMaxY(s) - 30 - (s.size.height - 30 - w.frame.size.height) * 0.22 - w.frame.size.height)];	/* as far below the menu bar as the Mac's */
	NSTextField *first = d.current ?: (d.user && !d.user.stringValue.length ? d.user : d.password);
	w.initialFirstResponder = first;
	/* Tab goes from field to field (a window made in code has no key view loop by itself) */
	NSMutableArray<NSTextField *> *loop = [NSMutableArray array];
	for (NSTextField *f in @[ d.current ?: (id)NSNull.null, d.user ?: (id)NSNull.null, d.password ?: (id)NSNull.null, d.verify ?: (id)NSNull.null ]) if ([f isKindOfClass: NSTextField.class]) [loop addObject: f];
	for (NSUInteger i = 0; i < loop.count; i++) [loop[i] performSelector: @selector(setNextKeyView:) withObject: loop[(i + 1) % loop.count]];
	[w makeKeyAndOrderFront: nil];
	[w makeFirstResponder: first];
	[NSApp activateIgnoringOtherApps: YES];
	if (reason && (kind == kNewPassword || kind == kChangePassword)) {
		NSString *keychain = Str(a, @"keychain-path").lastPathComponent.stringByDeletingPathExtension, *again = @"Try entering your information again.";
		if (reason == R_INVALID || reason == R_OLD_WRONG) [d alert: @"Sorry, you entered an invalid password." detail: again];
		else if (reason == R_NULL) [d alert: @"You have not provided a password. Please specify one." detail: again];
		else if (reason == R_SIMPLE) [d alert: @"You have specified a non-secure password. Please use a longer one." detail: @"Secure passwords typically are longer than 6 characters and should not contain obvious words like dog, cat, and so on."];
		else if (reason == R_REPEATED) [d alert: @"You have used that password before. Please use a different one." detail: again];
		else if (reason == R_TOO_MANY) [d alert: [NSString stringWithFormat: @"Sorry, you attempted to set your password for the \u201c%@\u201d keychain too many times.", keychain] detail: nil];
		else [d alert: @"Your password is unacceptable." detail: again];
	} else if (reason) {	/* a wrong password elsewhere: the window shakes */
		[d.password selectText: nil];
		dispatch_async(dispatch_get_global_queue(0, 0), ^{
			for (int i = 0; i < 8; i++) {
				usleep(35000);
				dispatch_async(dispatch_get_main_queue(), ^{ NSRect f = w.frame; f.origin.x += (i & 1) ? 16 : -16; [w setFrame: f display: YES]; });
			}
		});
	}
	fprintf(stderr, "SecurityAgent: %s: window for %s\n", a.mechanism.UTF8String, ClientName(Str(a, @"client-path")).UTF8String);
	NSModalResponse b = a.gone ? NSModalResponseAbort : [NSApp runModalForWindow: w];
	NSMutableDictionary *ctx = [NSMutableDictionary dictionary], *typed = [NSMutableDictionary dictionary];
	NSString *password = d.password ? [d text: d.password] : @"";
	int result = kind == kConfirm || kind == kConfirmUser ? DENY : CANCELED;
	typed[@"password"] = password;
	if (d.current) typed[@"current"] = d.current.stringValue;
	if (d.verify) typed[@"verify"] = [d text: d.verify];
	if (d.user) typed[@"username"] = d.user.stringValue;
	a.typed = typed;
	[w orderOut: nil];
	if (b == B_RESET) { result = ALLOW; ctx[@"reset-password"] = @"YES"; }
	else if (b == B_OK || b == B_ALWAYS) {
		result = ALLOW;
		if (kind == kChangePassword) { ctx[@"password"] = d.current.stringValue; ctx[@"new-password"] = password; }
		else if (kind == kNewPassword) ctx[@"new-password"] = password;
		else ctx[@"password"] = password;
		if (d.user) ctx[@"username"] = d.user.stringValue;
		if (kind == kConfirm) { ctx[@"allow"] = @"YES"; ctx[@"remember-action"] = b == B_ALWAYS ? @"YES" : @"NO"; }
	}
	for (NSTextField *f in @[d.password ?: (id)NSNull.null, d.verify ?: (id)NSNull.null, d.current ?: (id)NSNull.null]) if ([f isKindOfClass: NSTextField.class]) f.stringValue = @"";
	Answer(a, result, ctx);
}
@end

static Server *gServer;
static void OnMain(SEL sel, Agent *a) { [gServer performSelectorOnMainThread: sel withObject: a waitUntilDone: NO modes: @[NSRunLoopCommonModes]]; }

static void AgentMessage(Agent *a, xpc_ref m) {
	if (xpc_get_type(m) != (void *)&_xpc_type_dictionary) { OnMain(@selector(cancel:), a); return; }	/* the client is gone */
	const char *what = xpc_dictionary_get_string(m, "_agent_request_key");
	if (!what) return;
	if (!strcmp(what, "_agent_request_create")) {
		const char *plugin = xpc_dictionary_get_string(m, "_agent_plugin"), *mech = xpc_dictionary_get_string(m, "_agent_mechanism");
		static const char *const served[] = { "authenticate", "confirm-access-password", "confirm-access-user-password", "unlock-keychain", "new-passphrase", "change-passphrase",
			"generic-new-passphrase", "generic-unlock", "generic-unlock-kcblob" };	/* every mechanism that securityd and authd create */
		BOOL ok = NO;
		for (size_t i = 0; plugin && mech && !strcmp(plugin, "builtin") && i < sizeof(served) / sizeof(*served); i++) ok |= !strcmp(mech, served[i]);
		a.mechanism = mech ? [NSString stringWithUTF8String: mech] : @"";
		if (!ok) fprintf(stderr, "SecurityAgent: mechanism %s:%s is not served\n", plugin ?: "?", mech ?: "?");
		xpc_ref r = xpc_dictionary_create_reply(m);
		if (r) Send(a.peer, r, "_agent_reply_create", ok ? ALLOW : DENY);
	} else if (!strcmp(what, "_agent_request_invoke")) {
		NSMutableDictionary *h = [Items(xpc_dictionary_get_value(m, "_agent_hints")) mutableCopy];
		[h addEntriesFromDictionary: Items(xpc_dictionary_get_value(m, "_agent_immutable_hints"))];
		a.hints = h; a.gone = NO;
		a.reply = xpc_dictionary_create_reply(m);
		OnMain(@selector(invoke:), a);
	} else if (!strcmp(what, "_agent_request_deactivate")) {
		xpc_ref r = xpc_dictionary_create_reply(m);
		if (r) Send(a.peer, r, "_agent_reply_deactivate", -1);
	} else if (!strcmp(what, "_agent_request_interrupt") || !strcmp(what, "_agent_request_destroy")) OnMain(@selector(cancel:), a);
}

int main(void) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication;
		app.activationPolicy = NSApplicationActivationPolicyAccessory;
		gServer = [Server new];
		xpc_ref svc = xpc_connection_create_mach_service("com.apple.security.agent", NULL, 1 /* XPC_CONNECTION_MACH_SERVICE_LISTENER */);
		xpc_connection_set_event_handler(svc, ^(xpc_ref peer) {
			if (xpc_get_type(peer) == (void *)&_xpc_type_dictionary) return;
			if (xpc_connection_get_euid(peer) != 0) return;		/* authd and securityd run as root: no other program may ask for a password */
			Agent *a = [Agent new];
			a.peer = xpc_retain(peer);
			xpc_connection_set_event_handler(peer, ^(xpc_ref m) { @autoreleasepool { AgentMessage(a, m); } });
			xpc_connection_resume(peer);
		});
		xpc_connection_resume(svc);
		[app run];
	}
	return 0;
}
