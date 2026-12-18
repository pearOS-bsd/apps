/* Pafari: shared declarations.  Our own browser with the window, menus, settings and file formats of Safari 26 (bundle id com.apple.Safari);
 * the page view is WKWebView (WebKit.framework).  Written for pearOS, BSD-2-Clause.  Facts measured on the Mac VM: apps/pafari/README.md. */
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

/* main.m: a system symbol or, when the glyph catalog lacks the name, a blank picture (apps/common/SafeSymbol.h) */
NSImage *PSym(NSString *name, NSString *desc);

#pragma mark Preferences (domain com.apple.Safari, as Apple's)
NSUserDefaults *PPrefs(void);
#define PKeyAlwaysRestoreSession      @"AlwaysRestoreSessionAtLaunch"
#define PKeyOpenPrivateWhenNotRestoring @"OpenPrivateWindowWhenNotRestoringSessionAtLaunch"
#define PKeyExcludePrivateWhenRestoring @"ExcludePrivateWindowWhenRestoringSessionAtLaunch"
#define PKeyNewWindowBehavior         @"NewWindowBehavior"
#define PKeyNewTabBehavior            @"NewTabBehavior"
#define PKeyHomePage                  @"HomePage"
#define PKeyHistoryAgeInDaysLimit     @"HistoryAgeInDaysLimit"
#define PKeyDownloadsPath             @"DownloadsPath"
#define PKeyDownloadsClearingPolicy   @"DownloadsClearingPolicy"
#define PKeyAutoOpenSafeDownloads     @"AutoOpenSafeDownloads"
#define PKeyShowFullURL               @"ShowFullURLInSmartSearchField"
#define PKeySidebarViewMode           @"SidebarViewModeIdentifierV2"
#define PKeyShowSidebarInNewWindows   @"ShowSidebarInNewWindows"

#pragma mark Files (Safari's names and formats; folder: ~/Library/Safari, or PAFARI_LIBRARY for tests)
NSString *PLibraryDir(void);

/* Bookmarks.plist: root WebBookmarkTypeList; children BookmarksBar (the Favorites), BookmarksMenu, com.apple.ReadingList */
@interface PBookmarks : NSObject
+ (instancetype)shared;
@property (readonly) NSMutableDictionary *root;
- (NSMutableDictionary *)folderTitled: (NSString *)title;
- (NSArray<NSDictionary *> *)favorites;
- (NSArray<NSDictionary *> *)readingList;
- (void)addBookmark: (NSString *)title url: (NSString *)url toFolder: (NSString *)folder;
- (void)addToReadingList: (NSString *)title url: (NSString *)url;
- (void)removeItem: (NSDictionary *)item;
- (void)save;
+ (NSString *)titleOf: (NSDictionary *)item;
@end

/* History.db (SQLite, the schema Safari 26 makes) */
@interface PHistory : NSObject
+ (instancetype)shared;
- (void)recordVisit: (NSURL *)url title: (NSString *)title;
- (void)updateTitle: (NSString *)title forURL: (NSURL *)url;
- (NSArray<NSDictionary *> *)recent: (int)limit;     /* newest first: url, title, time (NSDate) */
- (void)clearAll;
- (void)expire;
@end

#pragma mark Browser
@class PTab, PBrowser;

@interface PTab : NSObject
@property (strong) WKWebView *webView;       /* nil while the tab shows the Start Page */
@property (copy) NSString *title;
@property (copy) NSURL *URL;
@property (readonly) BOOL isStart;
@property BOOL loading;
@property (weak) PBrowser *browser;
@end

/* Start Page (the page of a new tab) */
@interface PStartPage : NSView
@property (copy) void (^openURL)(NSURL *url, BOOL newTab);
@property BOOL priv;
- (instancetype)initWithFrame: (NSRect)f priv: (BOOL)priv;
- (void)reload;
- (void)showCustomize: (id)sender;
@end

/* History > Show All History */
@interface PHistoryWindow : NSObject
+ (void)show;
@end

/* Settings window (File > Settings…, Command-,) */
@interface PSettings : NSObject
+ (void)show;
@end

@interface PBrowser : NSObject <NSWindowDelegate, NSToolbarDelegate, WKNavigationDelegate, WKUIDelegate, NSSplitViewDelegate>
@property (readonly) NSWindow *window;
@property (readonly) BOOL priv;
@property (readonly) NSMutableArray<PTab *> *tabs;
@property (weak) PTab *current;
+ (NSMutableArray<PBrowser *> *)all;
+ (PBrowser *)active;
- (instancetype)initPrivate: (BOOL)priv;
- (PTab *)newTab: (NSURL *)url select: (BOOL)select;
- (void)loadInCurrent: (NSURL *)url;
- (void)selectTab: (PTab *)tab;
- (void)closeTab: (PTab *)tab;
- (void)goStartPage;
- (void)toggleOverview: (id)s;
- (void)focusAddress;
- (void)showSidebarMode: (NSInteger)m;      /* 0 tabs, 1 bookmarks, 2 reading list */
- (void)relayout;
@end
