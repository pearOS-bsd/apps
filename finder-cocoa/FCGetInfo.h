/* Get Info: the real Finder's inspector window (macOS 26.7.2): icon, name and size in a header, a tags field, then disclosure sections General, More Info, Name & Extension, Comments, Open with, Preview, Sharing & Permissions.
 * Which sections are open is kept in com.apple.finder, FXInfoPanesExpanded (General, MetaData, Name, Comments, OpenWith, Preview, Privileges), as the real Finder keeps it. */
#import "FCCommon.h"
void FCShowGetInfo(NSString *path);
