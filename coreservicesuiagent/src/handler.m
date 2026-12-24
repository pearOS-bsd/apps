/* The confirmation window for a change of default handler.  Launch Services of a program without Apple's entitlement does not change a protected handler itself:
 * it sends this agent (Mach service com.apple.coreservices.quarantine-resolver, plain XPC dictionaries) first {cmd: 98}, then {cmd: 8, scheme | contenttype + rolesmask,
 * bundleidentifier, bundleversion, waitUntilDone} and takes "com.apple.coreservices.uiagent.status" of the reply as the result of the call
 * (_LSPresentDefaultHandlerChangeUI of LaunchServices 26.7.2, decompiled).  The reply comes at once, before the user answers, and the call returns 0.
 * The window and its texts (ChangeDefaultHandler.loctable) and what "Use" writes to com.apple.launchservices.secure.plist were observed on a Mac running
 * the agent of macOS 15.8.3 (GitHub runner, LaunchServices workflow "reference").  "Keep" writes nothing.
 * Written for pearOS, BSD-2-Clause. */
#import "handler.h"
#import <objc/message.h>
#import <xpc/xpc.h>

@interface NSXPCConnection (PearOpenHeaders)		/* not in the open header tree */
- (id)synchronousRemoteObjectProxyWithErrorHandler: (void (^)(NSError *))handler;
- (void)invalidate;
@end

static NSString *Name(NSString *bundle)
{
	NSURL *u = [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier: bundle];
	NSString *n = u ? [[NSFileManager defaultManager] displayNameAtPath: u.path] : bundle;
	return [n hasSuffix: @".app"] ? [n stringByDeletingPathExtension] : n;
}

/* what Launch Services sends lsd for an entitled program (the agent has the entitlement; calling the public function here would ask this agent again) */
static void SetHandler(NSString *bundle, NSString *contentType, uint32_t roles, NSString *scheme)
{
	NSXPCConnection *c = [[NSXPCConnection alloc] initWithMachServiceName: @"com.apple.lsd.modifydb" options: 0];
	c.remoteObjectInterface = ((id (*)(id, SEL))objc_msgSend)(NSClassFromString(@"_LSDModifyService"), sel_registerName("XPCInterface"));
	[c resume];
	id proxy = [c synchronousRemoteObjectProxyWithErrorHandler: ^(NSError *e) { fprintf(stderr, "CoreServicesUIAgent: %s\n", e.description.UTF8String); }];
	struct version { unsigned char b[32]; } v = { { 0 } };
	void (^done)(BOOL, NSError *) = ^(BOOL ok, NSError *e) { if (!ok) fprintf(stderr, "CoreServicesUIAgent: the handler was not changed\n"); };
	if (contentType)
		((void (*)(id, SEL, id, struct version, uint32_t, id, id))objc_msgSend)(proxy, sel_registerName("setHandler:version:roles:forContentType:completionHandler:"), bundle, v, roles, contentType, done);
	else
		((void (*)(id, SEL, id, struct version, id, id))objc_msgSend)(proxy, sel_registerName("setHandler:version:forURLScheme:completionHandler:"), bundle, v, scheme, done);
	[c invalidate];
}

static void Ask(NSString *bundle)
{
	NSURL *old = [[NSWorkspace sharedWorkspace] URLForApplicationToOpenURL: [NSURL URLWithString: @"http://"]];
	NSString *oldName = old ? [[NSFileManager defaultManager] displayNameAtPath: old.path] : @"Safari";
	if ([oldName hasSuffix: @".app"]) oldName = [oldName stringByDeletingPathExtension];
	NSString *newName = Name(bundle);
	NSAlert *al = [NSAlert new];
	al.messageText = [NSString stringWithFormat: @"Do you want to change your default web browser to “%@” or keep using “%@”?", newName, oldName];
	al.informativeText = @"Your default web browser opens when you click links in places like email messages, documents, and other apps.";
	NSButton *use = [al addButtonWithTitle: [NSString stringWithFormat: @"Use “%@”", newName]];		/* the first button is the right one */
	NSButton *keep = [al addButtonWithTitle: [NSString stringWithFormat: @"Keep “%@”", oldName]];
	use.keyEquivalent = @""; keep.keyEquivalent = @"";						/* neither is the default button */
	al.icon = [[NSWorkspace sharedWorkspace] iconForFile: @"/System/Applications/System Settings.app"];
	[al.window setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole];
	[NSApp activateIgnoringOtherApps: YES];
	if ([al runModal] != NSAlertFirstButtonReturn) return;
	SetHandler(bundle, @"com.apple.default-app.web-browser", 0xffffffffu, nil);
	SetHandler(bundle, nil, 0, @"https");
	SetHandler(bundle, nil, 0, @"http");
	SetHandler(bundle, @"public.html", 0xffffffffu, nil);
}

void HandlerListen(void)
{
	static xpc_connection_t listener;
	listener = xpc_connection_create_mach_service("com.apple.coreservices.quarantine-resolver", dispatch_get_main_queue(), XPC_CONNECTION_MACH_SERVICE_LISTENER);
	BOOL log = getenv("CSUI_LOG") != NULL;
	xpc_connection_set_event_handler(listener, ^(xpc_object_t peer) {
		if (log) fprintf(stderr, "uiagent: peer %s\n", [[(id)peer description] UTF8String]);
		if (xpc_get_type(peer) != XPC_TYPE_CONNECTION) return;
		xpc_connection_set_event_handler((xpc_connection_t)peer, ^(xpc_object_t m) {
			if (log) fprintf(stderr, "uiagent: message %s\n", [[(id)m description] UTF8String]);
			if (xpc_get_type(m) != XPC_TYPE_DICTIONARY) return;
			int64_t cmd = xpc_dictionary_get_int64(m, "cmd");
			if (cmd == 98) {		/* the first message of a connection: Launch Services goes on only with status 0 */
				xpc_object_t hello = xpc_dictionary_create_reply(m);
				if (!hello) return;
				xpc_dictionary_set_int64(hello, "com.apple.coreservices.uiagent.status", 0);
				xpc_connection_send_message(xpc_dictionary_get_remote_connection(m), hello);
				return;
			}
			if (cmd != 8) return;
			const char *b = xpc_dictionary_get_string(m, "bundleidentifier"), *scheme = xpc_dictionary_get_string(m, "scheme");
			NSString *bundle = b ? @(b) : nil;
			xpc_object_t reply = xpc_dictionary_create_reply(m);
			if (!reply) return;
			BOOL ask = bundle && scheme && !strcasecmp(scheme, "http");
			xpc_dictionary_set_int64(reply, "com.apple.coreservices.uiagent.status", ask ? 0 : -50);
			xpc_connection_send_message(xpc_dictionary_get_remote_connection(m), reply);
			if (!ask) return;
			/* a run loop block, not the main queue: the alert's modal loop must leave the main queue free */
			CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{ Ask(bundle); });
			CFRunLoopWakeUp(CFRunLoopGetMain());
		});
		xpc_connection_resume((xpc_connection_t)peer);
	});
	xpc_connection_resume(listener);
}
