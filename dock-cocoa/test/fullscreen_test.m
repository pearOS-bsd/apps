/* The Dock's full-screen service reads and writes the numbers the way AppKit does (AppKit 26 _NSFullScreenDockConnection*: "message", "wid", "spid", "subspid" and the window numbers are XPC uint64; the
 * replies are read with xpc_dictionary_get_uint64, which answers 0 for an int64).  Mac runner: the real libxpc. */
#import <Foundation/Foundation.h>
#import <xpc/xpc.h>
#import "../DockFullScreen.h"
void DockDebugLog(NSString *line) { (void)line; }
static int bad;
#define CHECK(c, ...) do { if (!(c)) { bad++; printf("FAIL: " __VA_ARGS__); printf("\n"); } } while (0)
int main(void)
{
	@autoreleasepool {
		xpc_object_t m = xpc_dictionary_create(NULL, NULL, 0), r = xpc_dictionary_create(NULL, NULL, 0);
		xpc_dictionary_set_uint64(m, "message", 0x10); xpc_dictionary_set_uint64(m, "wid", 77); xpc_dictionary_set_uint64(m, "spid", 5);
		DockFullScreenAnswer((__bridge void *)m, (__bridge void *)r);
		CHECK(xpc_dictionary_get_value(r, "add") != NULL, "opcode 0x10 (can add tile) is read from a uint64: the reply has \"add\"");
		m = xpc_dictionary_create(NULL, NULL, 0); r = xpc_dictionary_create(NULL, NULL, 0);
		xpc_dictionary_set_uint64(m, "message", 4); xpc_dictionary_set_uint64(m, "spid", 9);
		DockFullScreenAnswer((__bridge void *)m, (__bridge void *)r);
		xpc_object_t sp = xpc_dictionary_get_value(r, "spid");
		CHECK(sp && xpc_get_type(sp) == XPC_TYPE_UINT64 && xpc_dictionary_get_uint64(r, "spid") == 9, "the \"spid\" of a reply is a uint64 (AppKit reads it with xpc_dictionary_get_uint64): %s", sp ? xpc_copy_description(sp) : "missing");
		CHECK(xpc_dictionary_get_bool(r, "success"), "an unknown request answers success");
		printf(bad ? "fullscreen_test: %d FAILED\n" : "fullscreen_test: ok\n", bad);
		return bad != 0;
	}
}
