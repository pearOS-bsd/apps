/* loginwindow's side of the Apple menu: the handlers of the ten events, the confirmation dialogs and the Force Quit panel. */
#import <AppKit/AppKit.h>
void LWInstallSessionHandlers(void);	/* on the main thread of a process with an NSApplication */
void LWShowForceQuitPanel(void);
void LWLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
