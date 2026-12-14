/* The panel of the menu bar's clock: "Edit Widgets". */
#import "NCHost.h"

@interface NCPanel : NSObject
/* serves com.apple.notificationcenterui.menu, what ControlCenter's clock connects to */
+ (void)startWithHost:(NCHost *)h;
@end
