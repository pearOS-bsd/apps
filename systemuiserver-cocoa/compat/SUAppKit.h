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
