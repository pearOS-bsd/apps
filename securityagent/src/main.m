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
 * Served: builtin:authenticate, confirm-access-password, unlock-keychain.  Not served (the mechanism's creation is refused): change-passphrase,
 * new-passphrase, the generic-* ones, reset-password, plug-ins of others, the login window instance.  Written for pearOS, BSD-2-Clause. */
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

static NSTextField *Field(NSView *v, NSString *placeholder, NSString *value, CGFloat y, BOOL secure) {
	NSTextField *f = secure ? [[NSSecureTextField alloc] initWithFrame: NSMakeRect(0, y, 228, 24)] : [[NSTextField alloc] initWithFrame: NSMakeRect(0, y, 228, 24)];
	f.placeholderString = placeholder; f.stringValue = value ?: @""; f.accessibilityLabel = placeholder;
	[v addSubview: f];
	return f;
}

- (void)show: (Agent *)a {
	BOOL authenticate = [a.mechanism isEqualToString: @"authenticate"], confirm = [a.mechanism isEqualToString: @"confirm-access-password"];
	NSString *client = ClientName(Str(a, @"client-path")), *keychain = Str(a, @"keychain-path").lastPathComponent;
	if ([keychain hasSuffix: @".keychain-db"] || [keychain hasSuffix: @".keychain"]) keychain = keychain.stringByDeletingPathExtension;
	NSString *title, *message, *user = nil;
	if (authenticate) {
		title = [NSString stringWithFormat: @"%@ wants to make changes.", client];
		NSString *group = Str(a, @"require-user-in-group"), *custom = Str(a, @"prompt") ?: Str(a, @"descriptionen") ?: Str(a, @"description");
		user = Str(a, @"suggested-user");
		if (!user && [group isEqualToString: @"admin"]) message = @"Enter an administrator\u2019s name and password to allow this.";
		else if (!user && group) message = [NSString stringWithFormat: @"Enter the name and password of a user in the \u201c%@\u201d group to allow this.", group];
		else message = @"Enter your password to allow this.";
		if (custom) message = [NSString stringWithFormat: @"%@\n\n%@", custom, message];
	} else if (confirm) {
		NSString *item = Str(a, @"keychain-item-name") ?: @"";
		title = [NSString stringWithFormat: @"%@ wants to use your confidential information stored in \u201c%@\u201d in your keychain.", client, item];
		message = [NSString stringWithFormat: @"To allow this, enter the \u201c%@\u201d keychain password.", keychain ?: @"login"];
	} else {
		title = [NSString stringWithFormat: @"%@ wants to use the \u201c%@\u201d keychain.", client, keychain ?: @"login"];
		message = @"Please enter the keychain password.";
	}
	NSAlert *al = [NSAlert new];
	al.messageText = title; al.informativeText = message;
	NSImage *icon = [[NSImage alloc] initWithContentsOfFile: @"/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/LockedIcon.icns"] ?: [NSImage imageNamed: NSImageNameCaution];
	if (icon) al.icon = icon;
	NSView *acc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 228, authenticate ? 56 : 24)];
	NSTextField *name = authenticate ? Field(acc, @"Username", user, 32, NO) : nil, *pw = Field(acc, @"Password", nil, 0, YES);
	al.accessoryView = acc;
	if (confirm) {	/* Deny and Allow side by side, Always Allow above: the order of the Mac's window */
		[al addButtonWithTitle: @"Allow"]; [al addButtonWithTitle: @"Deny"]; [al addButtonWithTitle: @"Always Allow"];
		al.buttons[0].keyEquivalent = @"\r";
	} else {
		[al addButtonWithTitle: @"OK"]; [al addButtonWithTitle: @"Cancel"];
		al.buttons[1].keyEquivalent = @"\033";
	}
	al.window.level = NSModalPanelWindowLevel;
	al.window.accessibilitySubrole = NSAccessibilitySystemDialogSubrole;
	[al layout];
	al.window.initialFirstResponder = name && !user ? name : pw;
	[al.window makeFirstResponder: name && !user ? name : pw];
	[NSApp activateIgnoringOtherApps: YES];
	if (Int(a, @"reason")) {	/* the password was wrong: the window shakes */
		NSWindow *w = al.window;
		dispatch_async(dispatch_get_global_queue(0, 0), ^{
			for (int i = 0; i < 8; i++) {
				usleep(35000);
				dispatch_async(dispatch_get_main_queue(), ^{ NSRect f = w.frame; f.origin.x += (i & 1) ? 16 : -16; [w setFrame: f display: YES]; });
			}
		});
	}
	fprintf(stderr, "SecurityAgent: %s: window for %s\n", a.mechanism.UTF8String, client.UTF8String);
	NSModalResponse rc = a.gone ? NSModalResponseAbort : [al runModal];
	[al.window orderOut: nil];
	NSInteger b = rc - NSAlertFirstButtonReturn;
	NSMutableDictionary *ctx = [NSMutableDictionary dictionary];
	int result = CANCELED;
	if (b == 0 || (confirm && b == 2)) {
		result = ALLOW;
		ctx[@"password"] = pw.stringValue;
		if (name) ctx[@"username"] = name.stringValue;
		if (confirm) { ctx[@"allow"] = @"YES"; ctx[@"remember-action"] = b == 2 ? @"YES" : @"NO"; }
	}
	pw.stringValue = @"";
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
		BOOL ok = plugin && mech && !strcmp(plugin, "builtin") && (!strcmp(mech, "authenticate") || !strcmp(mech, "confirm-access-password") || !strcmp(mech, "unlock-keychain"));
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
