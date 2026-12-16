/* Screenshot.app (com.apple.screenshot.launcher): asks SystemUIServer, over its service com.apple.systemuiserver.screencapture, to run screencapture with the toolbar: the message {message: 1, nowait: true,
 * args: ["-uUpi"]} that macOS 26.7.2's program sends (read from its calls); then it ends. */
#import <Foundation/Foundation.h>
#include <xpc/xpc.h>
#ifdef OPEN_HEADERS
#import "../compat/LAppKit.h"
#endif
int main(void) {
	@autoreleasepool {
		xpc_rich_error_t err = NULL;
		dispatch_queue_t q = dispatch_queue_create("com.apple.screenshot", DISPATCH_QUEUE_SERIAL);
		xpc_session_t s = xpc_session_create_mach_service("com.apple.systemuiserver.screencapture", q, XPC_SESSION_CREATE_INACTIVE, &err);
		if (!s) return 1;
		xpc_session_activate(s, &err);
		xpc_object_t m = xpc_dictionary_create(NULL, NULL, 0);
		xpc_dictionary_set_uint64(m, "message", 1);
		xpc_dictionary_set_bool(m, "nowait", true);
		xpc_object_t args = xpc_array_create(NULL, 0);
		xpc_array_set_string(args, XPC_ARRAY_APPEND, "-uUpi");
		xpc_dictionary_set_value(m, "args", args);
		xpc_session_send_message_with_reply_async(s, m, ^(xpc_object_t reply, xpc_rich_error_t error) { exit(0); });
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ exit(0); });
		dispatch_main();
	}
}
