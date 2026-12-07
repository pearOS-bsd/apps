/* The Finder window's sidebar: an outline view (source list) of the sections of the real Finder (measured on macOS 26.7.2: Recents and Shared on top, then Favorites, Locations, Tags),
 * hosted by the window's NSSplitViewController as its sidebar item (AppKit draws the full-height glass).  Finder Settings > Sidebar hides and shows items. */
#import "FCCommon.h"
@class FCBrowser;

@interface FCSidebarController : NSViewController
@property (weak) FCBrowser *owner;
- (void)setCurrent:(NSString *)path;
- (void)reloadItems;                 /* after the sidebar settings or the mounted volumes changed */
@end

/* the settings of the sidebar: (key, title, default) per section; the keys live in com.apple.finder */
NSArray<NSDictionary *> *FCSidebarSettingsSections(void);
BOOL FCSidebarShows(NSString *key);
BOOL FCSidebarShowsTag(NSString *name);          /* Finder Settings > Tags: "Show these tags in the sidebar" (SidebarTag<Name>) */
void FCSidebarSetShows(NSString *key, BOOL on);
extern NSString *const FCSidebarChanged;      /* posted (NSNotificationCenter) when a sidebar setting changes */
