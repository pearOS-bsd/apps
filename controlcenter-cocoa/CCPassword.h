/* The password sheet of the Wi-Fi page.  Not NSAlert (runModal gives no answer on pearOS): a panel of our own, answered through a block on the main thread. */
#import <Foundation/Foundation.h>
void CCAskWiFiPassword(NSString *ssid, NSString *problem, void (^done)(NSString *password));   /* password nil: Cancel; problem (may be nil) is shown in red under the field; main thread */
