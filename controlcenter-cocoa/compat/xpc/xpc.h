/* The few declarations of the XPC API that ControlCenter and the Dock use (xpc_connection_create_mach_service and friends), written for building on pearOS without the header of a Mac SDK.  The functions are provided at run time by libxpc. */
#ifndef CC_COMPAT_XPC_H
#define CC_COMPAT_XPC_H
#include <dispatch/dispatch.h>
#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#ifdef __OBJC__
typedef id xpc_object_t;
#else
typedef void *xpc_object_t;
#endif
typedef xpc_object_t xpc_connection_t;
typedef const struct _xpc_type_s *xpc_type_t;
typedef void (^xpc_handler_t)(xpc_object_t object);
#define XPC_CONNECTION_MACH_SERVICE_LISTENER (1 << 0)
extern const struct _xpc_type_s _xpc_type_connection;
#define XPC_TYPE_CONNECTION (&_xpc_type_connection)
xpc_connection_t xpc_connection_create_mach_service(const char *name, dispatch_queue_t targetq, uint64_t flags);
void xpc_connection_set_event_handler(xpc_connection_t connection, xpc_handler_t handler);
void xpc_connection_resume(xpc_connection_t connection);
xpc_type_t xpc_get_type(xpc_object_t object);
/* messages (the Dock's com.apple.dock.fullscreen service) */
extern const struct _xpc_type_s _xpc_type_dictionary, _xpc_type_array, _xpc_type_int64, _xpc_type_uint64;
#define XPC_TYPE_DICTIONARY (&_xpc_type_dictionary)
#define XPC_TYPE_ARRAY (&_xpc_type_array)
#define XPC_TYPE_INT64 (&_xpc_type_int64)
#define XPC_TYPE_UINT64 (&_xpc_type_uint64)
xpc_object_t xpc_dictionary_create_reply(xpc_object_t original);
xpc_connection_t xpc_dictionary_get_remote_connection(xpc_object_t xdict);
const char *xpc_dictionary_get_string(xpc_object_t xdict, const char *key);
int64_t xpc_dictionary_get_int64(xpc_object_t xdict, const char *key);
xpc_object_t xpc_dictionary_get_value(xpc_object_t xdict, const char *key);
void xpc_dictionary_set_bool(xpc_object_t xdict, const char *key, bool value);
void xpc_dictionary_set_int64(xpc_object_t xdict, const char *key, int64_t value);
void xpc_dictionary_set_uint64(xpc_object_t xdict, const char *key, uint64_t value);
uint64_t xpc_dictionary_get_uint64(xpc_object_t xdict, const char *key);
extern const struct _xpc_type_s _xpc_type_bool;
#define XPC_TYPE_BOOL (&_xpc_type_bool)
bool xpc_bool_get_value(xpc_object_t xbool);
void xpc_dictionary_set_double(xpc_object_t xdict, const char *key, double value);
void xpc_connection_send_message(xpc_connection_t connection, xpc_object_t message);
size_t xpc_array_get_count(xpc_object_t xarray);
xpc_object_t xpc_array_get_value(xpc_object_t xarray, size_t index);
int64_t xpc_int64_get_value(xpc_object_t xint);
uint64_t xpc_uint64_get_value(xpc_object_t xuint);
char *xpc_copy_description(xpc_object_t object);
#endif
