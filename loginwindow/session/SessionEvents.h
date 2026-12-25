/* loginwindow's side of the Apple menu: the handlers of the ten events, the confirmation dialogs and the Force Quit panel. */
#import <AppKit/AppKit.h>
#ifndef NS_FORMAT_FUNCTION		/* not in the header tree of the FreeBSD build */
#define NS_FORMAT_FUNCTION(f, a) __attribute__((format(__NSString__, f, a)))
#endif
#ifdef PEAR_OPEN_HEADERS	/* the header tree of the FreeBSD build (bsd.manifest) lacks the Apple Event Manager: the types and calls used, with Apple's values */
typedef struct AEDesc AppleEvent;
typedef short OSErr;
typedef void *SRefCon;
typedef OSErr (*AEEventHandlerProcPtr)(const AppleEvent *event, AppleEvent *reply, SRefCon refcon);
extern OSErr AEInstallEventHandler(uint32_t eventClass, uint32_t eventID, AEEventHandlerProcPtr handler, SRefCon refcon, unsigned char isSysHandler);
#endif
void LWInstallSessionHandlers(void);	/* on the main thread of a process with an NSApplication */
void LWShowForceQuitPanel(void);
void LWLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
