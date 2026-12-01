/* One file or folder shown by the Finder (on the desktop or in a window): name, path, attributes and the icon, which comes from IconServices (as the Dock's tiles do) or, for a picture, from ImageIO. */
#import "FCCommon.h"
@interface FCEntry : NSObject
{ @public NSString *name, *path, *kind; NSImage *icon; BOOL selected, asked, thumb; NSInteger tries; NSDate *modified, *created; unsigned long long size; }
+ (NSArray<FCEntry *> *)entriesOfFolder:(NSString *)dir showHidden:(BOOL)hidden;
- (void)refreshAttributes;
- (NSString *)kindString;
/* asks for the icon (again when nothing comes); `changed` runs on the main queue when it arrives */
- (void)loadIconPixels:(CGFloat)points changed:(void (^)(void))changed;
@end
