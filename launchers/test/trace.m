/* An interposing library: prints what a launcher asks of the system and does NOT do it (no window moves, nothing opens).  Both our program and a re-signed copy of Apple's run under it; the lines must be equal. */
#import <Cocoa/Cocoa.h>
#include <objc/runtime.h>
#include <xpc/xpc.h>
#include <stdlib.h>
extern int CoreDockSendNotification(CFStringRef name, int flags);
extern OSStatus LSOpenCFURLRef(CFURLRef url, CFURLRef *launched);
extern Boolean _CSBackupServerIsActive(void);
extern CFTypeRef _CSBackupGetSharedServerProxy(void);
extern void _CSBackupServerProxyCancelBackup(CFTypeRef proxy);
static void say(NSString *s) { fprintf(stdout, "%s\n", s.UTF8String); fflush(stdout); }
static int my_dock(CFStringRef n, int f) { say([NSString stringWithFormat: @"CoreDockSendNotification %@ %d", (id)n, f]); return 0; }
static OSStatus my_open(CFURLRef u, CFURLRef *l) { say([NSString stringWithFormat: @"LSOpenCFURLRef %@", ((NSURL *)u).absoluteString]); return 0; }
static void my_post(CFNotificationCenterRef c, CFNotificationName n, const void *o, CFDictionaryRef i, Boolean now) {
	if (c != CFNotificationCenterGetDistributedCenter()) { CFNotificationCenterPostNotification(c, n, o, i, now); return; }
	say([NSString stringWithFormat: @"distributed %@ object %p info %@ now %d", (id)n, o, (id)i, now]);
}
static Boolean my_active(void) { say(@"CSBackupServerIsActive -> yes"); return true; }
static CFTypeRef my_proxy(void) { say(@"CSBackupGetSharedServerProxy"); return CFSTR("proxy"); }
static void my_cancel(CFTypeRef p) { say(@"CSBackupServerProxyCancelBackup"); }
static xpc_connection_t profiler;       /* only the launcher's own service is replaced: cfprefsd and the others keep working */
static NSString *show(xpc_object_t v) {       /* an XPC value without pointers, keys sorted */
	xpc_type_t t = xpc_get_type(v);
	if (t == XPC_TYPE_STRING) return [NSString stringWithFormat: @"\"%s\"", xpc_string_get_string_ptr(v)];
	if (t == XPC_TYPE_UINT64) return [NSString stringWithFormat: @"%llu", xpc_uint64_get_value(v)];
	if (t == XPC_TYPE_INT64) return [NSString stringWithFormat: @"%lld", xpc_int64_get_value(v)];
	if (t == XPC_TYPE_BOOL) return xpc_bool_get_value(v) ? @"true" : @"false";
	if (t == XPC_TYPE_ARRAY) { NSMutableArray *a = [NSMutableArray array]; for (size_t i = 0; i < xpc_array_get_count(v); i++) [a addObject: show(xpc_array_get_value(v, i))]; return [NSString stringWithFormat: @"[%@]", [a componentsJoinedByString: @", "]]; }
	if (t == XPC_TYPE_DICTIONARY) { NSMutableArray *kv = [NSMutableArray array]; xpc_dictionary_apply(v, ^bool(const char *k, xpc_object_t x) { [kv addObject: [NSString stringWithFormat: @"%s=%@", k, show(x)]]; return true; }); return [NSString stringWithFormat: @"{%@}", [[kv sortedArrayUsingSelector: @selector(compare:)] componentsJoinedByString: @" "]]; }
	return @"?";
}
static const char *screen_service = "com.apple.systemuiserver.screencapture";
static xpc_connection_t my_connect(const char *name, dispatch_queue_t q, uint64_t flags) {
	if (strcmp(name, "com.apple.systemprofiler")) return xpc_connection_create_mach_service(name, q, flags);
	say([NSString stringWithFormat: @"xpc connect %s flags %llu", name, flags]); return profiler = xpc_connection_create(NULL, q);       /* an anonymous listener: nobody receives */
}
static void my_send(xpc_connection_t c, xpc_object_t m) {
	if (c != profiler) { xpc_connection_send_message(c, m); return; }
	say([NSString stringWithFormat: @"xpc send %@", show(m)]);
}
/* the sessions of the new XPC API (the Swift overlay of Screenshot.app): the service is named and the program ends at the first message, before it reaches the service */
static xpc_session_t my_session(const char *name, dispatch_queue_t q, xpc_session_create_flags_t flags, xpc_rich_error_t *err) {
	if (strcmp(name, screen_service)) return xpc_session_create_mach_service(name, q, flags, err);
	say([NSString stringWithFormat: @"xpc connect %s flags %llu", name, (unsigned long long)flags]);
	return xpc_session_create_mach_service(name, q, flags, err);       /* made for real, nothing is sent to it */
}
static void my_session_send(xpc_session_t s, xpc_object_t m, xpc_session_reply_handler_t h) { say([NSString stringWithFormat: @"xpc send %@", show(m)]); exit(0); }
#define I(a, b) __attribute__((used)) static const void *ip_##b[2] __attribute__((section("__DATA,__interpose"))) = { (const void *)a, (const void *)b };
I(my_dock, CoreDockSendNotification) I(my_open, LSOpenCFURLRef) I(my_post, CFNotificationCenterPostNotification) I(my_active, _CSBackupServerIsActive)
I(my_session, xpc_session_create_mach_service) I(my_session_send, xpc_session_send_message_with_reply_async) I(my_proxy, _CSBackupGetSharedServerProxy) I(my_cancel, _CSBackupServerProxyCancelBackup) I(my_connect, xpc_connection_create_mach_service) I(my_send, xpc_connection_send_message)
static id my_execute(id self, SEL _cmd, NSDictionary **err) { say([@"AppleScript " stringByAppendingString: [self valueForKey: @"source"]]); return nil; }
__attribute__((constructor)) static void start(void) { method_setImplementation(class_getInstanceMethod([NSAppleScript class], @selector(executeAndReturnError:)), (IMP)my_execute); }
