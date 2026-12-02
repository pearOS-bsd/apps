/* The preview pane of the column view (the last column) and of the gallery view (the inspector at the right): the item's preview, name, "Kind - size", an "Information" list with its dates, "More...".
 * Layout measured on the real Finder (macOS 26.7.2, test/ref pictures). */
#import "FCCommon.h"
void FCShowGetInfo(NSString *path);

@interface FCPreviewPane : NSView
- (instancetype)initWithFrame:(NSRect)f gallery:(BOOL)gallery;      /* gallery: the inspector (small icon beside the title, Tags); else the column preview (large preview box) */
- (void)setPaths:(NSArray<NSString *> *)paths;                       /* the selection: none, one item, or several */
@end
