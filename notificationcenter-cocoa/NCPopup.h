/* A context menu drawn by this program.  On pearOS the pop-up window of an NSMenu of a process that is not the active application is not placed by WindowServer yet (level 0, centred, behind everything,
 * the tracking loop then eats the events), so the menu of a widget is a window of ours, put in place with its frame and level at creation like the widget windows.  A Mac build uses NSMenu. */
#import "NCPrefix.h"

@interface NCPopup : NSObject
/* items: { title, checked (BOOL), disabled (BOOL), separator (BOOL), action (void (^)(void)) }; p: the top left of the menu, in screen points (AppKit's coordinates, origin bottom left) */
+ (void)showItems:(NSArray<NSDictionary *> *)items atPoint:(NSPoint)p;
+ (void)dismiss;
@end
