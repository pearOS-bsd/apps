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
