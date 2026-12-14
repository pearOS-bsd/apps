/* The menu-bar items of ControlCenter, as the real one has them: WiFi, BentoBox-0 (the Control Center icon), Clock.  Windows at level 25 made with SkyLight and registered as status-bar items (CCStatusBar.m has the measurements). */
#import <Foundation/Foundation.h>
@class CCExtras;
@interface CCStatusBar : NSObject
- (void)start;
- (CCExtras *)extras;
- (CGRect)wifiItemFrame;                          /* empty when this process does not draw the item (then SystemUIServer has its clicks) */
- (CGRect)clockItemFrame;
- (CGRect)controlItemFrame;     /* the Control Center icon (BentoBox-0): clicks on it open the panel */
@end
