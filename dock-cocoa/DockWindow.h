/* The window of the Dock: created with SkyLight like the real one (no AppKit).  Skeleton: a window of the bar's size at the bottom of the display, level of the Dock, ordered in. */
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
@interface DockWindow : NSObject
@property (readonly) uint32_t windowID;
- (instancetype)initWithFrame:(CGRect)frame level:(int)level;
- (instancetype)initWithFrame:(CGRect)frame level:(int)level options:(int)options;    /* options 0: the Dock window, 1: the wallpaper window (what the real Dock passes, dtrace) */     /* frame in screen points, origin top-left (what SLSNewWindow... takes, checked with CGWindowListCopyWindowInfo) */
- (void)setTrustedForObscuring;	/* SLSWindowSetTrustedForObscuring */
- (void)orderIn;
- (void)close;                                            /* the window goes away (SLSReleaseWindow) and its layer context with it */
- (void)setEventRect:(CGRect)r;                         /* the part of the window that takes the pointer (window coordinates, top left); CGRectNull: all of it */
- (id)caContext;                                          /* the CAContext (private class) of the window */
- (void)setRootLayer:(CALayer *)layer;                  /* the content: bound to the window through its CAContext, then committed */
+ (CGRect)mainDisplayBounds;                                         /* SLSGetDisplayBounds of SLSMainDisplayID */
@end
