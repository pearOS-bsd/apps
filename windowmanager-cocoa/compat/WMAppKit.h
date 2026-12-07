/* AppKit declarations that the tiling agent uses and ../../notificationcenter-cocoa/compat/NCAppKit.h does not have, for the build on FreeBSD (no AppKit header tree is open there; the run time has the Mac's AppKit).
 * Only Apple's documented API names and values.  A build on a Mac imports <Cocoa/Cocoa.h> and does not see this file. */
#import "../../notificationcenter-cocoa/compat/NCAppKit.h"
#import <QuartzCore/QuartzCore.h>
enum { NSNormalWindowLevel = 0, NSFloatingWindowLevel = 3 };
typedef NS_ENUM(NSInteger, NSWindowOrderingMode) { NSWindowAbove = 1, NSWindowBelow = -1, NSWindowOut = 0 };
@interface NSAnimationContext : NSObject @property NSTimeInterval duration; + (void)runAnimationGroup:(void (^)(NSAnimationContext *context))changes completionHandler:(void (^)(void))completionHandler; @end
@interface NSView (WMAnimator) @property CGFloat alphaValue; - (id)animator; @end
@interface NSWindow (WMAnimator) @property CGFloat alphaValue; - (id)animator; - (void)orderWindow:(NSWindowOrderingMode)place relativeTo:(NSInteger)otherWin; @property NSInteger level; @property (readonly, getter=isVisible) BOOL visible; @end
@interface NSView (WMLayer) @property BOOL wantsLayer; @property (strong) CALayer *layer; @end
@interface NSUUID : NSObject + (instancetype)UUID; - (NSString *)UUIDString; @end
typedef uint32_t WMCGEventSourceStateID; enum { kCGEventSourceStateCombinedSessionState = 0 }; enum { kCGMouseButtonLeft = 0 };
bool CGEventSourceButtonState(int stateID, int button);
extern NSString *const NSEventTrackingRunLoopMode, *const NSModalPanelRunLoopMode;
