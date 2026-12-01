/* One import for every file: the Mac's <Cocoa/Cocoa.h> on a Mac, the declarations of compat/NCAppKit.h (over ../finder-cocoa/compat/FCAppKit.h) for the build on FreeBSD (-DFC_OPEN_HEADERS). */
#ifdef FC_OPEN_HEADERS
#import "compat/NCAppKit.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#import <objc/message.h>
#define NC_MSG(ret, ...) ((ret (*)(id, SEL, ##__VA_ARGS__))objc_msgSend)       /* a call by selector, for AppKit API that the open headers lack or that is private */
