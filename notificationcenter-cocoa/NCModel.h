/* The widgets of Notification Center and the Mac's preference format they live in (domain com.apple.notificationcenterui, key "widgets"):
 *   widgets.instances                       array of binary plists { uuid, widget = NSKeyedArchiver archive of a CHSWidget { family, kind, extensionIdentity { extensionBundleIdentifier, containerBundleIdentifier }, intent2 ... } }
 *   widgets.DesktopWidgetPlacementStorage   binary plist { CompatibilityVersion, NumberedDisplays > { Number, Resolutions > { Size [w, h], Groups > { Origin [x, y], Items > { Identifier, Column, Row, Size { Small | Medium | Large | ExtraLarge: {} }, ZOrder } } } } }
 * docs/development/WIDGETS.md has the decoded structure and the measurements. */
#import "NCPrefix.h"

typedef NS_ENUM(NSInteger, NCSize) { NCSizeSmall = 0, NCSizeMedium = 1, NCSizeLarge = 2, NCSizeExtraLarge = 3 };
extern const CGFloat NCCell, NCOrigin, NCMenuBar, NCCardInset, NCCardRadius;
extern NSString *NCDomain(void);
NSString *NCSizeKey(NCSize s);             /* "Small" ... "ExtraLarge", the key of the placement's Size dictionary */
NCSize NCSizeFromKey(NSString *k);
NSString *NCSizeTitle(NCSize s);
NSInteger NCSizeCols(NCSize s), NCSizeRows(NCSize s);
NSInteger NCFamilyOfSize(NCSize s);        /* CHSWidgetFamily: 1 small, 2 medium, 3 large, 4 extra large (1 and 2 read from the Mac's own file, 3 and 4 follow the sequence) */
NCSize NCSizeOfFamily(NSInteger family);

/* what a widget of ours can draw: the identity as the Mac names it, the sizes our drawing supports */
@interface NCKind : NSObject
@property (copy) NSString *drawer, *kind, *extension, *container, *name, *app;
@property NSUInteger sizeMask;             /* bit (1 << NCSize) per size that can be drawn */
@property BOOL inGallery;                  /* offered by Edit Widgets (placeholders of extensions we cannot run are not) */
+ (NSArray<NCKind *> *)all;
+ (NCKind *)kindForKind:(NSString *)kind extension:(NSString *)ext;
- (BOOL)supports:(NCSize)s;
@end

@interface NCWidget : NSObject
@property (copy) NSString *uuid, *kind, *extension, *container;
@property NSInteger family, column, row, zorder;
@property NCSize size;
@property (strong) NCKind *info;           /* nil: a widget of an extension we know nothing about */
@property (copy) NSData *archive;          /* the widget's archive as read; kept for widgets we did not make (their intent stays as it was) */
@property (strong) NSMutableDictionary *item;       /* its entry in the placement, kept to write it back in place */
@property NSPoint origin;                  /* the group's Origin */
- (NSRect)frame;                           /* top left origin, in points from the top left of the screen below the menu bar */
- (NSData *)instanceData;                  /* { uuid, widget } as widgets.instances keeps it */
@end

@interface NCStore : NSObject
@property (readonly) NSMutableArray<NCWidget *> *widgets;
@property (readonly) NSSize visibleSize;   /* the screen below the menu bar */
- (instancetype)initWithVisibleSize:(NSSize)s;
- (void)load;                              /* the preferences, else the first layout of a fresh Mac */
- (void)save;                              /* both keys, in the Mac's format, other keys of the domain kept */
- (NSInteger)columns; - (NSInteger)rows;
- (NCWidget *)addKind:(NCKind *)k size:(NCSize)s;       /* at the first free cell; nil when there is no room */
- (void)remove:(NCWidget *)w;
- (BOOL)resize:(NCWidget *)w to:(NCSize)s;               /* keeps the top left cell when it fits, else the nearest free one; NO when nothing fits */
- (BOOL)move:(NCWidget *)w toPoint:(NSPoint)p;           /* p = wanted top left (points): the nearest free cell */
- (BOOL)isFreeAtColumn:(NSInteger)c row:(NSInteger)r size:(NCSize)s excluding:(NCWidget *)w;
@end

/* built here, read back by the reader: the archive of a CHSWidget exactly as the sample from the Mac has it */
NSData *NCArchiveForWidget(NSString *kind, NSString *extension, NSString *container, NSInteger family);
NSDictionary *NCDescribeArchive(NSData *archive);        /* { family, kind, extension, container } or nil */
NSData *NCArchiveWithFamily(NSData *archive, NSInteger family);   /* the same archive with another family, everything else untouched */
