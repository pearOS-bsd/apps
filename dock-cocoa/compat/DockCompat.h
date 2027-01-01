/* Declarations the open headers of the FreeBSD build (build-bsd.sh) lack and the Dock uses; values and prototypes are Apple's (the symbols bind at run time to the Mac's frameworks). */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ApplicationServices/ApplicationServices.h>
@interface NSCharacterSet (DockCompat)
+ (NSCharacterSet *)URLPathAllowedCharacterSet;
@end
@interface NSString (DockCompat)
- (NSString *)stringByAddingPercentEncodingWithAllowedCharacters:(NSCharacterSet *)allowedCharacters;
@end
#ifndef NSRegularExpressionSearch
#define NSRegularExpressionSearch ((NSStringCompareOptions)1024)
#endif
static inline NSRect NSRectFromCGRect(CGRect r) { return r; }
enum { kCTFontUIFontToolTip = 25 };
void CGPathAddRoundedRect(CGMutablePathRef path, const CGAffineTransform *m, CGRect rect, CGFloat cornerWidth, CGFloat cornerHeight);
/* LaunchServices / Apple Events (the Dock's Open and Quit) */
OSStatus LSOpenCFURLRef(CFURLRef inURL, CFURLRef *outLaunchedURL);
typedef uint32_t DescType; typedef uint32_t AEEventClass; typedef uint32_t AEEventID; typedef int16_t AEReturnID; typedef int32_t AETransactionID; typedef int32_t AESendMode;
typedef struct AEDesc { DescType descriptorType; void *dataHandle; } AEDesc;
typedef AEDesc AEAddressDesc; typedef AEDesc AppleEvent;
enum { typeApplicationBundleID = 'bund', kCoreEventClass = 'aevt', kAEQuitApplication = 'quit' };
enum { kAutoGenerateReturnID = -1, kAnyTransactionID = 0, kAENoReply = 1, kAEDefaultTimeout = -1 };
OSErr AECreateDesc(DescType typeCode, const void *dataPtr, long dataSize, AEDesc *result);
OSErr AECreateAppleEvent(AEEventClass theAEEventClass, AEEventID theAEEventID, const AEAddressDesc *target, AEReturnID returnID, AETransactionID transactionID, AppleEvent *result);
OSStatus AESendMessage(const AppleEvent *event, AppleEvent *reply, AESendMode sendMode, long timeOutInTicks);
OSErr AEDisposeDesc(AEDesc *theAEDesc);
typedef struct __CGEventSource *CGEventSourceRef;
CGEventRef CGEventCreate(CGEventSourceRef source);
/* CGWindow.h */
typedef uint32_t CGWindowListOption;
enum { kCGWindowListOptionAll = 0, kCGNullWindowID = 0 };
CFArrayRef CGWindowListCopyWindowInfo(CGWindowListOption option, CGWindowID relativeToWindow);
extern const CFStringRef kCGWindowOwnerPID, kCGWindowNumber, kCGWindowLayer, kCGWindowBounds;
#include <mach/mach.h>
char *mach_error_string(mach_error_t error_value);
/* <mach/mach_init.h>, not in the FreeBSD header tree */
#ifndef mach_task_self
extern mach_port_t mach_task_self_;
#define mach_task_self() mach_task_self_
#endif
@interface NSData (DockCompat)
- (NSRange)rangeOfData:(NSData *)dataToFind options:(NSUInteger)mask range:(NSRange)searchRange;
@end
