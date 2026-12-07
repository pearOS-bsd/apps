/* One import for every file: the Mac's <Cocoa/Cocoa.h> on a Mac, the declarations of ../notificationcenter-cocoa/compat/NCAppKit.h (over ../finder-cocoa/compat/FCAppKit.h) for the build on FreeBSD (-DFC_OPEN_HEADERS). */
#ifdef FC_OPEN_HEADERS
#import "compat/WMAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#import <objc/message.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import "WMTiling.h"
#define WM_MSG(ret, ...) ((ret (*)(id, SEL, ##__VA_ARGS__))objc_msgSend)       /* a call by selector, for the private classes of WindowManagement.framework (no header) */
extern int WMLogging;
void WMLog(NSString *fmt, ...);
/* WMServer.m */
void WMServerStart(void);
/* WMDebug.m */
void WMDebugStart(void);
/* WMEdgeDrag.m */
void WMEdgeDragStart(void);
/* the window server (SkyLight, through dlsym: private API without a header) */
int WMSkyInit(void);
int WMSkyWindows(uint32_t *ids, int max);
int WMSkyBounds(uint32_t wid, WMRect *r);        /* top left origin */
int WMSkyLevel(uint32_t wid);
int WMSkyOwner(uint32_t wid);
void WMSkySetTilingTag(uint32_t wid);        /* tag bit 57: the window server says the window supports tiling */
