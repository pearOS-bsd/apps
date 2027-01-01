/* Declarations the open Foundation / CoreText headers of the build lack (the run time has them: they are the Mac's). */
#import <Foundation/Foundation.h>
@interface NSTimer (CCCompat)
+ (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)interval repeats:(BOOL)repeats block:(void (^)(NSTimer *timer))block;
@end
extern const CFStringRef kCTForegroundColorFromContextAttributeName;
#import <CoreText/CoreText.h>
CGRect CTLineGetBoundsWithOptions(CTLineRef line, uint64_t options);
@protocol NSXPCProxyCreating; 
@interface NSXPCInterface : NSObject
+ (NSXPCInterface *)interfaceWithProtocol:(Protocol *)protocol;
@end
@interface NSXPCConnection : NSObject
- (instancetype)initWithMachServiceName:(NSString *)name options:(NSUInteger)options;
@property (retain) NSXPCInterface *remoteObjectInterface;
@property (copy) void (^invalidationHandler)(void);
@property (copy) void (^interruptionHandler)(void);
@property (retain) NSXPCInterface *exportedInterface;
@property (retain) id exportedObject;
- (void)resume;
- (id)remoteObjectProxy;
- (id)remoteObjectProxyWithErrorHandler:(void (^)(NSError *error))handler;
@end
@class NSXPCListener;
@protocol NSXPCListenerDelegate <NSObject>
@optional
- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)newConnection;
@end
@interface NSXPCListener : NSObject
- (instancetype)initWithMachServiceName:(NSString *)name;
@property (assign) id<NSXPCListenerDelegate> delegate;
- (void)resume;
@end
/* declared by the Mac SDK's headers, not by the open ones of the build: a call to an undeclared function would be compiled with the wrong ABI (the build refuses implicit declarations) */
CGPathRef CGPathCreateWithRoundedRect(CGRect rect, CGFloat cornerWidth, CGFloat cornerHeight, const CGAffineTransform *transform);
CGColorSpaceRef CGColorSpaceCreateWithName(CFStringRef name);
#include <sys/types.h>
int posix_spawn(pid_t *pid, const char *path, const void *file_actions, const void *attrp, char *const argv[], char *const envp[]);

/* gradients (the open CoreGraphics headers lack them) */
typedef struct CGGradient *CGGradientRef;
CGGradientRef CGGradientCreateWithColorComponents(CGColorSpaceRef space, const CGFloat *components, const CGFloat *locations, size_t count);
void CGContextDrawLinearGradient(CGContextRef c, CGGradientRef gradient, CGPoint start, CGPoint end, uint32_t options);
void CGGradientRelease(CGGradientRef gradient);

/* keyed archiving (the open Foundation of the build lacks the class methods of the 10.13 API) */
@interface NSKeyedArchiver (CCCompat)
+ (NSData *)archivedDataWithRootObject:(id)object requiringSecureCoding:(BOOL)requiresSecureCoding error:(NSError **)error;
+ (void)setClassName:(NSString *)codedName forClass:(Class)cls;
@end

/* The clock (CCStatusBar.m): CoreText font features and NSDateFormatter / NSDistributedNotificationCenter methods that the open headers lack (Apple's API,
 * declared here; the symbols bind at run time to the real frameworks) */
#ifdef __OBJC__
#import <Foundation/Foundation.h>
@interface NSDateFormatter (CCCompatTemplate)
+ (NSString *)dateFormatFromTemplate:(NSString *)tmplate options:(NSUInteger)opts locale:(NSLocale *)locale;
@end
@interface NSNotificationCenter (CCCompatBlocks)
- (id)addObserverForName:(NSString *)name object:(id)obj queue:(NSOperationQueue *)queue usingBlock:(void (^)(NSNotification *note))block;
@end
#endif
#include <CoreFoundation/CoreFoundation.h>
typedef const struct __CTFontDescriptor *CTFontDescriptorRef_CC;
extern const CFStringRef kCTFontFeatureTypeIdentifierKey;
extern const CFStringRef kCTFontFeatureSelectorIdentifierKey;
extern const CFStringRef kCTFontFeatureSettingsAttribute;
/* the same types as CoreText.h (the SDK stubs of dyld declare this function too) */
typedef const struct __CTFontDescriptor *CTFontDescriptorRef;
extern CTFontDescriptorRef CTFontDescriptorCreateWithAttributes(CFDictionaryRef attributes);
extern const struct __CTFont *CTFontCreateCopyWithAttributes(const struct __CTFont *font, double size, const void *matrix, const void *attributes);
#ifndef kNumberSpacingType
enum { kNumberSpacingType = 6, kMonospacedNumbersSelector = 0 };		/* SFNTLayoutTypes.h */
#endif
