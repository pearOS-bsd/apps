/* The few AppKit declarations About This Mac needs, for the build on pearOS (no open AppKit header tree). */
#import <Foundation/Foundation.h>
@protocol NSApplicationDelegate <NSObject>
@optional
- (void)applicationDidFinishLaunching:(NSNotification *)notification;
@end
@interface NSApplication : NSObject
+ (NSApplication *)sharedApplication;
@property (assign) id delegate;
- (void)run;
- (void)terminate:(id)sender;
@end
extern NSApplication *NSApp;
#include <xpc/xpc.h>
/* two calls missing from controlcenter-cocoa/compat/xpc/xpc.h */
xpc_object_t xpc_dictionary_create(const char *const *keys, const xpc_object_t *values, size_t count);
void xpc_dictionary_set_string(xpc_object_t xdict, const char *key, const char *value);
@interface NSAppleScript : NSObject
- (instancetype)initWithSource:(NSString *)source;
- (id)executeAndReturnError:(NSDictionary **)errorInfo;
@end
/* the XPC sessions API of macOS 14 and later (not in the open header tree) */
typedef struct _xpc_session_s *xpc_session_t;
typedef xpc_object_t xpc_rich_error_t;
typedef void (^xpc_session_reply_handler_t)(xpc_object_t reply, xpc_rich_error_t error);
#define XPC_SESSION_CREATE_INACTIVE 1
xpc_session_t xpc_session_create_mach_service(const char *name, dispatch_queue_t q, uint64_t flags, xpc_rich_error_t *error_out);
bool xpc_session_activate(xpc_session_t session, xpc_rich_error_t *error_out);
void xpc_session_send_message_with_reply_async(xpc_session_t session, xpc_object_t message, xpc_session_reply_handler_t handler);
void xpc_dictionary_set_uint64(xpc_object_t xdict, const char *key, uint64_t value);
void xpc_dictionary_set_bool(xpc_object_t xdict, const char *key, bool value);
void xpc_dictionary_set_value(xpc_object_t xdict, const char *key, xpc_object_t value);
xpc_object_t xpc_array_create(const xpc_object_t *objects, size_t count);
void xpc_array_set_string(xpc_object_t xarray, size_t index, const char *string);
#define XPC_ARRAY_APPEND ((size_t)(-1))
