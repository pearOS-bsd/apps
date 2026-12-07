/* One file or folder shown by the Finder (on the desktop or in a window): name, path, attributes and the icon, which comes from IconServices (as the Dock's tiles do) or, for a picture, from ImageIO. */
#import "FCCommon.h"
@interface FCEntry : NSObject
{ @public NSString *name, *path, *kind; NSImage *icon; BOOL selected, asked, thumb, skipThumb, textPage; NSString *thumbText; NSInteger tries; NSDate *modified, *created, *opened, *added; unsigned long long size; NSMutableArray<FCEntry *> *children; }
+ (NSArray<FCEntry *> *)entriesOfFolder:(NSString *)dir showHidden:(BOOL)hidden;
- (void)refreshAttributes;
- (NSString *)kindString;
/* the Sort By keys (FCSortKeyName): name and kind ascending, dates newest first, size largest first, as the Finder does */
+ (void)sortEntries:(NSMutableArray<FCEntry *> *)a byKey:(NSString *)key;
/* asks for the icon (again when nothing comes); `changed` runs on the main queue when it arrives */
- (void)loadIconPixels:(CGFloat)points changed:(void (^)(void))changed;
@end

/* strings as the real Finder shows them (measured on macOS 26.7.2) */
NSString *FCListDateString(NSDate *d);                         /* list view, Date Modified: "Today at 04:03" */
NSString *FCRelativeDateString(NSDate *d);                     /* inspector and Get Info header: "Today, 04:03" */
NSString *FCLongDateString(NSDate *d);                         /* Get Info General: "2 December 2026 at 04:03" */
NSString *FCByteString(unsigned long long bytes);              /* "Zero bytes", "2 bytes", "4 KB", "1.2 MB" (NSByteCountFormatter, file style) */
NSString *FCListKindString(NSString *path);                    /* the Kind column: the kind, "Plain Text" for text files (Get Info says "Plain Text Document") */

NSString *FCSortKeyName(NSString *k);                          /* "modified" -> "dateModified" ... (Apple's names for arrangeBy / sortColumn) */
NSArray<NSDictionary *> *FCGroupEntries(NSArray<FCEntry *> *entries, NSString *key);     /* Group By: @[ @{ title, entries } ] in the Finder's order; nil for "none" */
NSString *FCListDateStringRelative(NSDate *d, BOOL relative);        /* the list's dates with "Use relative dates" on or off */
BOOL FCFoldersFirst(void);                                     /* Keep folders on top in windows when sorting by name */
NSString *FCKindGroupTitle(NSString *path, NSInteger *rank);          /* "Folders", "Documents", "Images" ...: the titles of Group By Kind and of the desktop's stacks */
void FCDrawTextPage(NSString *text, NSRect r, BOOL rounded);       /* the thumbnail page of a text file into a rectangle (a flipped context): the rounded 3:4 page of the icon views, or the square with a hairline of the gallery strip */
NSImage *FCTextPageImage(NSString *text, NSSize size, BOOL rounded);   /* the same as an image (drawn lazily, vector) */
