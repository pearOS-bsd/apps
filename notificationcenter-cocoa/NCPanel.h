/* The panel of the menu bar's clock: the delivered notifications and "Edit Widgets". */
#import "NCHost.h"

@interface NCPanel : NSObject
/* serves com.apple.notificationcenterui.menu, what ControlCenter's clock connects to */
+ (void)startWithHost:(NCHost *)h;
@end
