/* What the selection overlay uses beyond finder-cocoa/compat/FCAppKit.h. */
enum { NSApplicationActivationPolicyAccessory = 1, NSEventTypeApplicationDefined = 15, NSScreenSaverWindowLevel = 1000 };
#define NSCompositingOperationCopy 1
@interface NSBezierPath (SCSelect)
+ (NSBezierPath *)bezierPathWithRect:(NSRect)rect;
- (void)stroke;
@end
@interface NSApplication (SCSelect)
- (void)stop:(id)sender;
- (void)postEvent:(NSEvent *)event atStart:(BOOL)flag;
- (BOOL)setActivationPolicy:(NSInteger)policy;
@end
@interface NSCursor : NSObject
+ (NSCursor *)crosshairCursor;
@end
@interface NSTimer (SCSelect)
+ (NSTimer *)scheduledTimerWithTimeInterval:(double)i repeats:(BOOL)r block:(void (^)(NSTimer *))b;
@end
@interface NSView (SCSelect)
- (void)addCursorRect:(NSRect)rect cursor:(NSCursor *)cursor;
@end
@interface NSEvent (SCSelect)
+ (NSEvent *)otherEventWithType:(NSUInteger)type location:(NSPoint)location modifierFlags:(NSUInteger)flags timestamp:(double)time windowNumber:(NSInteger)wnum context:(id)context subtype:(short)subtype data1:(NSInteger)d1 data2:(NSInteger)d2;
@end
