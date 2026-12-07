/* .DS_Store, the file the Finder keeps its folder settings in: icon places (Iloc), icon view (icvp), list view (lsvp), window (bwsp) ...  Moved here from the GNUstep Finder (apps/finder), whose
 * reader and writer a real Finder opened and honoured.  Every record is kept as read, so settings of programs we know nothing about survive a rewrite. */
#import <Foundation/Foundation.h>
@interface FCDSStore : NSObject { @public NSString *_path; NSMutableArray *_records; }
+ (instancetype)storeForFolder:(NSString *)folder;
- (instancetype)initWithPath:(NSString *)path;
- (id)valueForName:(NSString *)name sid:(NSString *)sid;
- (void)setValue:(id)v type:(NSString *)t forName:(NSString *)name sid:(NSString *)sid;
- (void)removeName:(NSString *)name sid:(NSString *)sid;
- (BOOL)iconLocationOfName:(NSString *)name x:(int *)x y:(int *)y;
- (void)setIconLocation:(NSPoint)center ofName:(NSString *)name;
- (NSMutableDictionary *)plistForName:(NSString *)name sid:(NSString *)sid;
- (void)setPlist:(NSDictionary *)pl forName:(NSString *)name sid:(NSString *)sid;
- (BOOL)write;
@end
NSData *FCPlistData(id plist);           /* binary property list (CoreFoundation; the XML form when that fails) */
id FCPlistFromData(NSData *data);        /* mutable containers */
