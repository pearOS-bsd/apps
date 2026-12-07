/* View > Show View Options (Cmd-J): the per-view settings of a Finder window and the panel that edits them.  Same keys and places as the real Finder
 * (docs/development/FINDER-PARITY.md): the folder's own settings are the .DS_Store records icvp / lsvp (+ lsvP) / clvp / glvp, the defaults ("Use as Defaults") are
 * com.apple.finder StandardViewSettings (IconViewSettings, ListViewSettings, ExtendedListViewSettingsV2, ColumnViewSettings, GalleryViewSettings, as read on macOS 26.7.2). */
#import "FCCommon.h"
@class FCBrowser;

enum { FCModeIcon = 0, FCModeList = 1, FCModeColumn = 2, FCModeGallery = 3 };

NSMutableDictionary *FCDefaultViewSettings(NSInteger mode);                              /* built-in values, overlaid by StandardViewSettings of com.apple.finder */
NSMutableDictionary *FCFolderViewSettings(NSString *folder, NSInteger mode);             /* the defaults overlaid by the folder's own .DS_Store record */
void FCSaveFolderViewSettings(NSString *folder, NSInteger mode, NSDictionary *settings);
void FCSaveDefaultViewSettings(NSInteger mode, NSDictionary *settings);
NSArray<NSDictionary *> *FCListColumnDefaults(void);                                     /* the list view's columns in Apple's order: identifier, title, width, ascending, visible */

void FCToggleViewOptions(void);                                                          /* View > Show / Hide View Options for the front window */
BOOL FCViewOptionsShowing(void);
void FCViewOptionsRefresh(void);                                                         /* the front window, its folder or its view changed: the panel follows */
void FCViewOptionsFollowDesktop(void);                                                /* a click on the desktop: the panel shows the desktop's options */
