/* About This Mac.app (com.apple.AboutThisMacLauncher): asks the service com.apple.systemprofiler to show the window, then quits. */
#include <xpc/xpc.h>
#ifdef OPEN_HEADERS
#import "../compat/LAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
@interface AppDelegate : NSObject <NSApplicationDelegate>
@end
@implementation AppDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)n {
	xpc_connection_t c = xpc_connection_create_mach_service("com.apple.systemprofiler", dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), 0);
	if (c) {
		xpc_connection_set_event_handler(c, ^(xpc_object_t event) {});
		xpc_connection_resume(c);
		xpc_object_t m = xpc_dictionary_create(NULL, NULL, 0);
		xpc_dictionary_set_string(m, "messagestring", "showAboutThisMac");
		xpc_dictionary_set_string(m, "origin", "spotlight-launcher");
		xpc_connection_send_message(c, m);
	}
	dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate: self]; });
}
@end
int main(int argc, const char **argv) {
	@autoreleasepool { static AppDelegate *d; d = [AppDelegate new]; [NSApplication sharedApplication].delegate = d; [NSApp run]; }
	return 0;
}
