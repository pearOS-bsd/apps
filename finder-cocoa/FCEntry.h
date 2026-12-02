/* One file or folder shown by the Finder (on the desktop or in a window): name, path, attributes and the icon, which comes from IconServices (as the Dock's tiles do) or, for a picture, from ImageIO. */
#import "FCCommon.h"
@interface FCEntry : NSObject
{ @public NSString *name, *path, *kind; NSImage *icon; BOOL selected, asked, thumb; NSInteger tries; NSDate *modified, *created; unsigned long long size; NSMutableArray<FCEntry *> *children; }
+ (NSArray<FCEntry *> *)entriesOfFolder:(NSString *)dir showHidden:(BOOL)hidden;
- (void)refreshAttributes;
- (NSString *)kindString;
/* asks for the icon (again when nothing comes); `changed` runs on the main queue when it arrives */
- (void)loadIconPixels:(CGFloat)points changed:(void (^)(void))changed;
@end

/* strings as the real Finder shows them (measured on macOS 26.7.2) */
NSString *FCListDateString(NSDate *d);                         /* list view, Date Modified: "Today at 04:03" */
NSString *FCRelativeDateString(NSDate *d);                     /* inspector and Get Info header: "Today, 04:03" */
NSString *FCLongDateString(NSDate *d);                         /* Get Info General: "2 December 2026 at 04:03" */
NSString *FCByteString(unsigned long long bytes);              /* "Zero bytes", "2 bytes", "4 KB", "1.2 MB" (NSByteCountFormatter, file style) */
NSString *FCListKindString(NSString *path);                    /* the Kind column: the kind, "Plain Text" for text files (Get Info says "Plain Text Document") */
