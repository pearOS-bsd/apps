/* How the clock of the menu bar asks Notification Center to open on macOS 26: an NSXPC connection to com.apple.notificationcenterui.menu that carries the mouse of the click (ControlCenter's
 * ncMenuMouseDown / ncMenuMouseUp, protocol NCNotificationCenterMenu, read from the real binary: docs/development/APPLE-DECISIONS.md).  Used by ControlCenter and by notificationcenter-cocoa. */
#import <Foundation/Foundation.h>
#define CCNotificationMenuService @"com.apple.notificationcenterui.menu"
@protocol NCNotificationCenterMenu <NSObject>
- (void)ncMenuMouseDown;
- (void)ncMenuMouseUp;
@end
