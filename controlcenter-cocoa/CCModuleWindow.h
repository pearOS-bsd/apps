/* The window of the panel as the real ControlCenter has it: an AppKit window (ControlCenterApp.ModuleWindow, level 22, 656 x 964,
 * read with Solarium/tools/layer-dump on macOS 26.7.2) whose glass comes from the system, not from this program: one NSGlassEffectView
 * per glass shape, so the material is the one AppKit / DesignLibrary / QuartzCore give every application (and pearOS' own frameworks
 * when they provide NSGlassEffectView).  AppKit is loaded at run time and used by name, so the program also builds without its headers. */
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>

@interface CCModuleWindow : NSObject
@property (readonly) uint32_t windowID;
+ (BOOL)available;                                              /* AppKit is there and has NSGlassEffectView (macOS 26) */
+ (void)startApplication;                                       /* NSApplication, accessory (the real one is an agent) */
+ (void)runApplication;                                         /* [NSApp run]: the main run loop, with AppKit's display cycle */
- (instancetype)initWithFrame:(CGRect)frame level:(int)level;   /* frame in screen points, origin top-left (like DockWindow) */
- (void)setRootLayer:(CALayer *)layer;                          /* the drawn content, above the glass */
- (id)addGlassWithFrame:(CGRect)frame cornerRadius:(CGFloat)radius;    /* an NSGlassEffectView under the content; frame in the root layer's coordinates */
- (void)orderIn;
- (void)close;
@end

CALayer *CCGlassViewLayer(id glass);                             /* the layer of a glass view (for the springs of the tiles) */
void CCGlassViewSetFrame(id glass, CGRect frame);
void CCGlassViewSetHidden(id glass, BOOL hidden);
void CCGlassViewRemove(id glass);
