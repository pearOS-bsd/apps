/* Finder windows (FCBrowser.m) and the views inside them (FCBrowserViews.m). */
#import "FCCommon.h"
@class FCBrowser;

/* what a folder's view (icons, list, columns, gallery) offers the window */
@protocol FCFolderContent <NSObject>
@property (weak) FCBrowser *owner;
- (void)setFolder:(NSString *)path;
- (void)reload;
- (NSUInteger)itemCount;
- (NSArray<NSString *> *)selectedPaths;
- (void)selectPaths:(NSArray<NSString *> *)paths;
- (void)beginRename;
- (void)selectAll;
- (void)deselectAll;
@optional
- (void)setFilter:(NSString *)text;
- (void)setIconSize:(CGFloat)size;
- (void)setSortKey:(NSString *)key;       /* name, kind, modified, created, size, none */
- (NSRect)quickLookWindowRectForPath:(NSString *)path;      /* Quick Look (FCQuickLook.m): the item's icon in window coordinates, NSZeroRect when it is not visible */
- (NSImage *)quickLookImageForPath:(NSString *)path;
@end
@interface FCIconContent : NSView <FCFolderContent> @end
@interface FCListContent : NSView <FCFolderContent> @end
@interface FCColumnContent : NSView <FCFolderContent> @end
@interface FCGalleryContent : NSView <FCFolderContent> @end

@interface FCSidebar : NSVisualEffectView
@property (weak) FCBrowser *owner;
- (void)setCurrent:(NSString *)path;
@end

@interface FCBrowser : NSObject <NSWindowDelegate, NSToolbarDelegate, FCContext>
- (void)dumpLayers;
- (void)setViewMode:(NSInteger)m;
- (NSInteger)viewMode;
- (void)setIconSize:(CGFloat)s;
- (void)setSearch:(NSString *)t;
- (void)setSortKey:(NSString *)k;
- (void)focusSearch;                          /* File > Find: the toolbar's search field takes the key focus */
- (void)toggleStatusBar;
- (void)toggleSidebar;
- (void)togglePathBar;
- (BOOL)statusBarShown;
- (BOOL)pathBarShown;
- (BOOL)sidebarIsShown;
@property (readonly) NSWindow *window;
@property (readonly, copy) NSString *folder;
+ (FCBrowser *)browserForFolder:(NSString *)path;
+ (BOOL)hasBrowsers;
+ (FCBrowser *)frontBrowser;
- (void)navigateTo:(NSString *)path history:(BOOL)push;
- (void)restoreFolderBounds;
- (void)goBack;
- (void)goForward;
- (void)goEnclosing;
- (void)openItem:(NSString *)path;
- (void)selectionChanged;
@end

@interface FCPathBar : NSView
- (void)setFolder:(NSString *)path owner:(FCBrowser *)b;
@end
