/* The system banner of the volume and brightness keys: on macOS 26 ControlCenter draws it, not OSDUIHelper (docs/development/VOLUME-HUD.md).  ControlCenter is the NSXPC server of the Mach name com.apple.SystemBanner
 * with OSDUIHelperProtocol; the clients go through OSD.framework's OSDManager (BezelServices.loginPlugin in loginwindow for the keys). */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
@class CCStatusBar;

/* The protocol of OSD.framework, with its type encodings (read from the Mac's runtime, macOS 26.7.2: v36@0:8q16I24I28I32 and so on; NSXPC refuses a message whose encoding differs). */
@protocol OSDUIHelperProtocol
- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec;
- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec withText:(NSString *)text;
- (void)showImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec filledChiclets:(uint32_t)filled totalChiclets:(uint32_t)total locked:(BOOL)locked;
- (void)showImageAtPath:(NSString *)path onDisplayID:(uint32_t)display priority:(uint32_t)priority msecUntilFade:(uint32_t)msec withText:(NSString *)text;
- (void)fadeClassicImageOnDisplay:(uint32_t)display;
- (void)showFullScreenImage:(long long)image onDisplayID:(uint32_t)display priority:(uint32_t)priority msecToAnimate:(uint32_t)msec;
@end

void CCBannerStart(CCStatusBar *bar);	/* listens on com.apple.SystemBanner; the banner hangs under the Control Center item of the bar */
