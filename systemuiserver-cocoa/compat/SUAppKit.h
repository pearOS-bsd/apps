/* The few AppKit and Foundation declarations the agent needs, for the build on pearOS (no open AppKit header tree). */
#import <Foundation/Foundation.h>
enum { NSEventTypeSystemDefined = 14, NSApplicationActivationPolicyProhibited = 2 };
@interface NSEvent : NSObject
@property (readonly) NSUInteger type;
@property (readonly) short subtype;
@property (readonly) NSInteger data1;
@end
@interface NSApplication : NSObject
+ (NSApplication *)sharedApplication;
- (void)run;
- (void)sendEvent:(NSEvent *)event;
- (BOOL)setActivationPolicy:(NSInteger)policy;
@end
extern NSApplication *NSApp;
/* the parts of the XPC connection API that the open header tree of pearOS lacks */
#include <xpc/xpc.h>
#define XPC_CONNECTION_MACH_SERVICE_LISTENER (1 << 0)
uint64_t xpc_dictionary_get_uint64(xpc_object_t xdict, const char *key);
xpc_object_t xpc_dictionary_get_value(xpc_object_t xdict, const char *key);
size_t xpc_array_get_count(xpc_object_t xarray);
const char *xpc_array_get_string(xpc_object_t xarray, size_t index);
xpc_object_t xpc_dictionary_create_reply(xpc_object_t original);
void xpc_dictionary_send_reply(xpc_object_t reply);
xpc_type_t xpc_get_type(xpc_object_t object);
xpc_connection_t xpc_connection_create_mach_service(const char *name, dispatch_queue_t targetq, uint64_t flags);
void xpc_connection_set_event_handler(xpc_connection_t connection, xpc_handler_t handler);
void xpc_connection_resume(xpc_connection_t connection);
extern const struct _xpc_type_s _xpc_type_dictionary, _xpc_type_array, _xpc_type_connection;
#define XPC_TYPE_DICTIONARY (&_xpc_type_dictionary)
#define XPC_TYPE_ARRAY (&_xpc_type_array)
#define XPC_TYPE_CONNECTION (&_xpc_type_connection)
