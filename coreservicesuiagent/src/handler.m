/* The service com.apple.coreservices.quarantine-resolver: the opens made for other programs (cmd 3, see Open) and the confirmation window for a change of default handler.  Launch Services of a program without Apple's entitlement does not change a protected handler itself:
 * it sends this agent (Mach service com.apple.coreservices.quarantine-resolver, plain XPC dictionaries) first {cmd: 98}, then {cmd: 8, scheme | contenttype +
 * rolesmask, bundleidentifier, bundleversion, waitUntilDone} and takes "com.apple.coreservices.uiagent.status" of the reply as the result of the call
 * (_LSPresentDefaultHandlerChangeUI of LaunchServices 26.7.2, decompiled).  It asks for the http scheme and for every content type; the reply comes at once,
 * before the user answers, unless waitUntilDone is set.  The window and its texts are those of ChangeDefaultHandler.loctable of the Mac's agent; no window
 * when the application is the default already.  "Use" sends com.apple.lsd.modifydb the change (this program has Apple's entitlement for it, see iso
 * entitlements/CoreServicesUIAgent.plist); "Keep" changes nothing.
 * Written for pearOS, BSD-2-Clause. */
#import "handler.h"
#import <objc/message.h>
#import <dlfcn.h>
#import <xpc/xpc.h>

#define ALL_ROLES 0xffffffffu

@interface NSXPCConnection (PearOpenHeaders)		/* not in the open header tree */
- (id)synchronousRemoteObjectProxyWithErrorHandler: (void (^)(NSError *))handler;
- (void)invalidate;
@end

static BOOL gLog;
extern int proc_pidpath(int pid, void *buffer, uint32_t size);
extern void xpc_connection_cancel(xpc_connection_t connection);
extern pid_t xpc_connection_get_pid(xpc_connection_t connection);		/* the two are not in the compat xpc.h of the open tree */
extern bool xpc_dictionary_get_bool(xpc_object_t dictionary, const char *key);

static NSString *AppName(NSURL *u)
{
	NSString *n = [[NSFileManager defaultManager] displayNameAtPath: u.path];
	return [n hasSuffix: @".app"] ? [n stringByDeletingPathExtension] : n;
}

/* the Launch Services and UTType calls, bound at run time (the open header tree does not declare them) */
static void *Symbol(const char *name)
{
	static void *cs;
	if (!cs) cs = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_NOW);
	return dlsym(cs, name);
}

static NSURL *DefaultApplication(NSString *contentType, uint32_t roles)
{
	if (!contentType) return [[NSWorkspace sharedWorkspace] URLForApplicationToOpenURL: [NSURL URLWithString: @"http://"]];
	CFURLRef (*copy)(CFStringRef, uint32_t, CFErrorRef *) = Symbol("LSCopyDefaultApplicationURLForContentType");
	return copy ? CFBridgingRelease(copy((__bridge CFStringRef)contentType, roles, NULL)) : nil;
}

static NSArray<NSString *> *Extensions(NSString *contentType)
{
	CFArrayRef (*copy)(CFStringRef, CFStringRef) = Symbol("UTTypeCopyAllTagsWithClass");
	NSArray *a = copy ? CFBridgingRelease(copy((__bridge CFStringRef)contentType, CFSTR("public.filename-extension"))) : nil;
	return a ?: @[];
}

static NSString *Kind(NSString *contentType)
{
	CFStringRef (*copy)(CFStringRef) = Symbol("UTTypeCopyDescription");
	NSString *s = copy ? CFBridgingRelease(copy((__bridge CFStringRef)contentType)) : nil;
	return s ?: contentType;
}

/* what Launch Services sends lsd for an entitled program (calling the public function here would ask this agent again) */
static void SetHandler(NSString *bundle, NSString *contentType, uint32_t roles, NSString *scheme)
{
	NSXPCConnection *c = [[NSXPCConnection alloc] initWithMachServiceName: @"com.apple.lsd.modifydb" options: 0];
	c.remoteObjectInterface = ((id (*)(id, SEL))objc_msgSend)(NSClassFromString(@"_LSDModifyService"), sel_registerName("XPCInterface"));
	[c resume];
	id proxy = [c synchronousRemoteObjectProxyWithErrorHandler: ^(NSError *e) { fprintf(stderr, "CoreServicesUIAgent: %s\n", e.description.UTF8String); }];
	struct version { unsigned char b[32]; } v = { { 0 } };
	NSString *what = contentType ?: scheme;
	void (^done)(BOOL, NSError *) = ^(BOOL ok, NSError *e) { if (!ok || gLog) fprintf(stderr, "uiagent: handler of %s %s %s\n", what.UTF8String, ok ? "set to" : "NOT set to", ok ? bundle.UTF8String : e.description.UTF8String); };
	if (contentType)
		((void (*)(id, SEL, id, struct version, uint32_t, id, id))objc_msgSend)(proxy, sel_registerName("setHandler:version:roles:forContentType:completionHandler:"), bundle, v, roles, contentType, done);
	else
		((void (*)(id, SEL, id, struct version, id, id))objc_msgSend)(proxy, sel_registerName("setHandler:version:forURLScheme:completionHandler:"), bundle, v, scheme, done);
	[c invalidate];
}

/* one request: contentType nil for the web browser (the http scheme) */
static void Ask(NSString *bundle, NSString *contentType, uint32_t roles, NSString *requester)
{
	NSURL *app = [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier: bundle];
	NSURL *old = DefaultApplication(contentType, roles);
	if (app && old && [app.path.stringByStandardizingPath isEqualToString: old.path.stringByStandardizingPath]) return;
	NSString *newName = app ? AppName(app) : bundle, *oldName = old ? AppName(old) : nil;

	NSString *title, *message = @"";
	if (!contentType) {
		title = [NSString stringWithFormat: @"Do you want to change your default web browser to “%@” or keep using “%@”?", newName, oldName ?: @"Safari"];
		message = @"Your default web browser opens when you click links in places like email messages, documents, and other apps.";
		oldName = oldName ?: @"Safari";
	} else {
		NSArray<NSString *> *x = Extensions(contentType);
		if (x.count == 1) title = oldName ? [NSString stringWithFormat: @"Do you want all documents with the extension “.%@” to open with “%@”, or to keep using “%@”?", x[0], newName, oldName]
			: [NSString stringWithFormat: @"Do you want all documents with the extension “.%@” to open with “%@”?", x[0], newName];
		else if (x.count == 2) title = oldName ? [NSString stringWithFormat: @"Do you want all documents with the extensions “.%@” and “.%@” to open with “%@”, or to keep using “%@”?", x[0], x[1], newName, oldName]
			: [NSString stringWithFormat: @"Do you want all documents with the extensions “.%@” and “.%@” to open with “%@”?", x[0], x[1], newName];
		else title = oldName ? [NSString stringWithFormat: @"Do you want all “%@” documents to open with “%@” or to keep using “%@”?", Kind(contentType), newName, oldName]
			: [NSString stringWithFormat: @"Do you want all “.%@” documents to open with “%@”?", x.firstObject ?: Kind(contentType), newName];
		if (requester) message = [NSString stringWithFormat: @"The application “%@” requested this change.", requester];
	}

	NSAlert *al = [NSAlert new];
	al.messageText = title;
	al.informativeText = message;
	NSButton *use = [al addButtonWithTitle: [NSString stringWithFormat: @"Use “%@”", newName]];		/* the first button is the right one */
	NSButton *keep = [al addButtonWithTitle: oldName ? [NSString stringWithFormat: @"Keep “%@”", oldName] : @"Don’t Change"];
	use.keyEquivalent = @""; keep.keyEquivalent = @"";						/* neither is the default button */
	al.icon = [[NSWorkspace sharedWorkspace] iconForFile: contentType && app ? app.path : @"/System/Applications/System Settings.app"];
	[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole];
	[NSApp activateIgnoringOtherApps: YES];
	if (gLog) fprintf(stderr, "uiagent: asking: %s\n", title.UTF8String);
	if ([al runModal] != NSAlertFirstButtonReturn) { if (gLog) fprintf(stderr, "uiagent: kept\n"); return; }
	if (contentType) {
		SetHandler(bundle, contentType, roles, nil);
		return;
	}
	SetHandler(bundle, @"com.apple.default-app.web-browser", ALL_ROLES, nil);
	SetHandler(bundle, nil, 0, @"https");
	SetHandler(bundle, nil, 0, @"http");
	SetHandler(bundle, @"public.html", ALL_ROLES, nil);
}

/* the name of the application that asks, nil for a program outside an application bundle */
static NSString *Requester(xpc_connection_t peer)
{
	char path[4096];
	if (proc_pidpath(xpc_connection_get_pid(peer), path, sizeof path) <= 0) return nil;
	for (NSString *p = @(path); p.length > 1; p = p.stringByDeletingLastPathComponent)
		if ([p.pathExtension isEqualToString: @"app"]) return AppName([NSURL fileURLWithPath: p]);
	return nil;
}

/* cmd 3: the open of a program that does not launch itself (`open`, a Dock click) is made here, as by the Mac's agent.  Launch Services has the server side:
 * +[_LSRemoteOpenCall invokeWithXPCConnection:object:] (LaunchServices 26.7.2, LSOpenCall.mm) checks the caller's sandbox right "lsopen", decodes the
 * archive "call", opens and sends the reply {success, outputs}.  It does nothing unless this program has the entitlement com.apple.private.iscsuia. */
static void Open(xpc_connection_t peer, xpc_object_t m)
{
	Symbol("LSOpenCFURLRef");						/* loads CoreServices */
	Class call = NSClassFromString(@"_LSRemoteOpenCall");
	SEL invoke = sel_registerName("invokeWithXPCConnection:object:");
	if (![call respondsToSelector: invoke]) {				/* another Launch Services: close, so the caller gets an error and does not wait */
		fprintf(stderr, "CoreServicesUIAgent: Launch Services has no _LSRemoteOpenCall\n");
		xpc_connection_cancel(peer);
		return;
	}
	((void (*)(id, SEL, id, id))objc_msgSend)(call, invoke, (id)peer, (id)m);
}

static void Answer(xpc_connection_t to, xpc_object_t reply, int status)
{
	xpc_dictionary_set_int64(reply, "com.apple.coreservices.uiagent.status", status);
	xpc_connection_send_message(to, reply);
}

void HandlerListen(void)
{
	static xpc_connection_t listener;
	listener = xpc_connection_create_mach_service("com.apple.coreservices.quarantine-resolver", dispatch_get_main_queue(), XPC_CONNECTION_MACH_SERVICE_LISTENER);
	gLog = getenv("CSUI_LOG") != NULL;
	xpc_connection_set_event_handler(listener, ^(xpc_object_t peer) {
		if (xpc_get_type(peer) != XPC_TYPE_CONNECTION) return;
		xpc_connection_set_event_handler((xpc_connection_t)peer, ^(xpc_object_t m) {
			if (gLog) fprintf(stderr, "uiagent: message %s\n", [[(id)m description] UTF8String]);
			if (xpc_get_type(m) != XPC_TYPE_DICTIONARY) return;
			int64_t cmd = xpc_dictionary_get_int64(m, "cmd");
			if (cmd == 3) { dispatch_async(dispatch_get_global_queue(0, 0), ^{ Open((xpc_connection_t)peer, m); }); return; }	/* not on the main queue: a launch takes time */
			if (cmd != 8 && cmd != 98) return;
			xpc_object_t reply = xpc_dictionary_create_reply(m);
			if (!reply) return;
			xpc_connection_t from = xpc_dictionary_get_remote_connection(m);
			if (cmd == 98) { Answer(from, reply, 0); return; }	/* the first message of a connection: Launch Services goes on only with status 0 */
			const char *b = xpc_dictionary_get_string(m, "bundleidentifier"), *s = xpc_dictionary_get_string(m, "scheme"), *t = xpc_dictionary_get_string(m, "contenttype");
			NSString *bundle = b ? @(b) : nil, *type = t ? @(t) : nil;
			uint32_t roles = (uint32_t)xpc_dictionary_get_uint64(m, "rolesmask");
			if (!roles) roles = (uint32_t)xpc_dictionary_get_int64(m, "rolesmask");
			if (!bundle || (!type && !(s && !strcasecmp(s, "http")))) { Answer(from, reply, -50); return; }
			BOOL wait = xpc_dictionary_get_bool(m, "waitUntilDone");
			NSString *requester = Requester((xpc_connection_t)peer);
			if (!wait) Answer(from, reply, 0);
			/* a run loop block, not the main queue: the alert's modal loop must leave the main queue free */
			CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{ Ask(bundle, type, roles ?: ALL_ROLES, requester); if (wait) Answer(from, reply, 0); });
			CFRunLoopWakeUp(CFRunLoopGetMain());
		});
		xpc_connection_resume((xpc_connection_t)peer);
	});
	xpc_connection_resume(listener);
}
