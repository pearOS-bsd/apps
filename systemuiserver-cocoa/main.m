/* SystemUIServer (com.apple.systemuiserver), the part that takes the screenshot hot keys, as the Mac's does: it registers the window server's symbolic hot keys 28-31 and 184 for its connection
 * (CGSSetSymbolicHotKeyWithExclusion) and starts /usr/sbin/screencapture when one comes back as a system-defined event of subtype 6.  The arguments are the ones seen on macOS 26.7.2 with synthetic
 * key presses (docs/development/DEFAULT-APPS.md).  Nothing else of the Mac's SystemUIServer is here: the menu extras are ControlCenter's. */
#include <CoreFoundation/CoreFoundation.h>
#ifdef OPEN_HEADERS
#import "compat/SUAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#include <xpc/xpc.h>
#endif

typedef int CGSConnectionID;
extern CGSConnectionID CGSMainConnectionID(void);
extern Boolean CGSIsSymbolicHotKeyEnabled(int symbolicHotKey);
extern int CGSSetSymbolicHotKeyWithExclusion(CGSConnectionID cid, void *uid, int symbolicHotKey, int options);

static const struct { int key; const char *args[4]; } keys[] = {
	{ 28, { "-pd" } },                                             /* Command-Shift-3 */
	{ 29, { "-pcd" } },                                            /* with Control: to the clipboard */
	{ 30, { "-pdin", "-z", "keyboard.selection" } },               /* Command-Shift-4 */
	{ 31, { "-pdinc" } },
	{ 184, { "-pdiU", "-z", "keyboard.interactive" } },            /* Command-Shift-5 */
};
#define NKEYS (sizeof keys / sizeof keys[0])
#define UID 0x5351u       /* our ids: UID + index ("SQ") */

static void capture(unsigned i) {
	NSMutableArray *a = [NSMutableArray array];
	for (int k = 0; k < 4 && keys[i].args[k]; k++) [a addObject: [NSString stringWithUTF8String: keys[i].args[k]]];
	NSTask *t = [[NSTask alloc] init];
	t.launchPath = @"/usr/sbin/screencapture";
	t.arguments = a;
	@try { [t launch]; } @catch (id e) { NSLog(@"SystemUIServer: screencapture did not start: %@", e); }
}

/* The service of Screenshot.app and of the other programs that ask for a capture: com.apple.systemuiserver.screencapture, a message {message: 1, nowait: true, args: [...]} runs screencapture with the arguments
 * (what macOS 26.7.2's Screenshot.app sends: "-uUpi").  Other message numbers (recording) are not written. */
static void handle(xpc_object_t m) {
	if (xpc_get_type(m) != XPC_TYPE_DICTIONARY) return;
	xpc_object_t args = xpc_dictionary_get_value(m, "args");
	if (xpc_dictionary_get_uint64(m, "message") == 1 && args && xpc_get_type(args) == XPC_TYPE_ARRAY) {
		NSMutableArray *a = [NSMutableArray array];
		for (size_t i = 0; i < xpc_array_get_count(args); i++) { const char *c = xpc_array_get_string(args, i); if (c) [a addObject: @(c)]; }
		NSTask *t = [[NSTask alloc] init];
		t.launchPath = @"/usr/sbin/screencapture";
		t.arguments = a;
		@try { [t launch]; } @catch (id e) { NSLog(@"SystemUIServer: screencapture did not start: %@", e); }
	}
	xpc_object_t reply = xpc_dictionary_create_reply(m);
	if (reply) xpc_dictionary_send_reply(reply);
}
static xpc_connection_t listener;
static void serve(void) {
	listener = xpc_connection_create_mach_service("com.apple.systemuiserver.screencapture", dispatch_get_main_queue(), XPC_CONNECTION_MACH_SERVICE_LISTENER);
	xpc_connection_set_event_handler(listener, ^(xpc_object_t peer) {
		if (xpc_get_type(peer) != XPC_TYPE_CONNECTION) return;
		xpc_connection_set_event_handler(peer, ^(xpc_object_t m) { handle(m); });
		xpc_connection_resume(peer);
	});
	xpc_connection_resume(listener);
}

@interface SUApplication : NSApplication
@end
@implementation SUApplication
- (void)sendEvent:(NSEvent *)e {
	/* data1 of the event is the id the hot key was registered with (SkyLight turns the server's handle back into it) */
	if (e.type == NSEventTypeSystemDefined && e.subtype == 6 && (NSUInteger)e.data1 - UID < NKEYS) { capture((unsigned)(e.data1 - UID)); return; }
	[super sendEvent: e];
}
@end

int main(void) {
	@autoreleasepool {
		[SUApplication sharedApplication];
		[NSApp setActivationPolicy: NSApplicationActivationPolicyProhibited];
		CGSConnectionID cid = CGSMainConnectionID();
		for (unsigned i = 0; i < NKEYS; i++) {
			if (!CGSIsSymbolicHotKeyEnabled(keys[i].key)) continue;
			int err = CGSSetSymbolicHotKeyWithExclusion(cid, (void *)(uintptr_t)(UID + i), keys[i].key, 0);
			if (err) { NSLog(@"SystemUIServer: hot key %d: error %d", keys[i].key, err); continue; }
			NSLog(@"SystemUIServer: hot key %d registered", keys[i].key);
		}
		serve();
		[NSApp run];
	}
	return 0;
}
