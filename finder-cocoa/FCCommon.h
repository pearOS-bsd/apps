/* Shared declarations of the Cocoa Finder.  On a Mac the real AppKit headers; on FreeBSD (pearOS build) compat/FCAppKit.h, the declarations of the API this program uses. */
#ifdef FC_OPEN_HEADERS
#import "compat/FCAppKit.h"
#import "compat/FCChrome.h"
#import "compat/FCParity.h"
#else
#import <Cocoa/Cocoa.h>
#endif
#import "FCDSStore.h"
/* the text field delegate calls that the panels use (the compat headers of the FreeBSD build declare no such protocol) */
@protocol FCParityTextDelegate <NSObject> @optional - (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel; - (void)controlTextDidChange:(NSNotification *)n; @end
#import <objc/runtime.h>
#include <unistd.h>
/* a log line only while /tmp/finder-debug exists (a test aid, see the README) */
#define FCDebug(...) do { if (access("/tmp/finder-debug", F_OK) == 0) NSLog(__VA_ARGS__); } while (0)

/* FCHeapWatch.m: a debugging aid (FC_HEAPWATCH in the environment): the malloc heap is checked in a thread during a drag session */
void FCHeapPhase(const char *phase);
void FCHeapWatchStart(void);
void FCHeapWatchStopSoon(int seconds);

/* what the menu commands act on: the desktop, or the browser window that is key */
@protocol FCContext <NSObject>
- (NSArray<NSString *> *)selectedPaths;
- (NSString *)targetFolder;                              /* where a new folder or a paste goes */
- (void)selectPaths:(NSArray<NSString *> *)paths;
- (void)reloadContents;
- (void)beginRename;
- (void)selectAllItems;
- (void)deselectAllItems;
@optional
/* Quick Look (FCQuickLook.m): where the item's icon is on the screen (the zoom starts and ends there; NSZeroRect when it is not visible), its image, and the window that takes the keys the panel does not use */
- (NSRect)quickLookScreenFrameForPath:(NSString *)path;
- (NSImage *)quickLookImageForPath:(NSString *)path;
- (NSWindow *)quickLookWindow;
@end

@interface FCController : NSObject <NSApplicationDelegate, NSMenuDelegate>
+ (FCController *)shared;
@property (readonly) id<FCContext> activeContext;
- (void)openFolder:(NSString *)path;                      /* a Finder window on a folder (browser windows) */
- (void)openPath:(NSString *)path;                        /* a file: its application; a folder: a window; an application: launched */
- (void)contextChanged;
- (void)fillOpenWith:(NSMenuItem *)ow sel:(NSArray *)sel;   /* the applications of the Open With submenu */
- (void)goToPath:(NSString *)path selecting:(NSString *)item;      /* Go to Folder, Recent Folders: the front window (or a new one) shows the folder */
- (void)openFolderInNewTab:(NSString *)path;
- (void)openFolderCommandDouble:(NSString *)path;
@end

/* FCWatch.m: an FSEvents stream on one folder, as the real Finder is told about changes; the block runs on the main queue when the folder's contents changed */
@interface FCWatch : NSObject
- (instancetype)initWithFolder:(NSString *)folder changed:(dispatch_block_t)changed;
- (void)stop;
@end

/* file operations */
NSString *FCUniqueName(NSString *dir, NSString *name, NSString *suffix);
NSString *FCNewFolderIn(NSString *dir);
NSArray<NSString *> *FCDuplicatePaths(NSArray<NSString *> *paths);
NSString *FCMakeAliasOf(NSString *path);
BOOL FCTrashPaths(NSArray<NSString *> *paths);
BOOL FCEmptyTrash(void);
NSArray<NSString *> *FCPutBackPaths(NSArray<NSString *> *paths);      /* Put Back: the items of the Trash go to where they came from (ptbL / ptbN in the Trash's .DS_Store) */
BOOL FCPathInTrash(NSString *path);
void FCConfirmPanel(NSString *message, NSString *info, NSString *okTitle, void (^action)(void));       /* a confirmation in a window of its own, for where NSAlert's runModal gives no answer */
NSString *FCRenamePath(NSString *path, NSString *newName);
NSArray<NSString *> *FCCopyPaths(NSArray<NSString *> *paths, NSString *dest, BOOL move);
NSString *FCKindOfPath(NSString *path);
NSString *FCSizeString(unsigned long long bytes);
BOOL FCPathIsFolderLike(NSString *path);                  /* a folder that is not an application or another package */

/* Quick Look (FCQuickLook.m): the real QLPreviewPanel with the Finder as its data source and delegate */
BOOL FCQuickLookShowing(void);
void FCQuickLookToggle(BOOL fullScreen);                  /* Space, Cmd-Y (NO), Opt-Cmd-Y / Slideshow (YES) */
void FCQuickLookUpdate(void);                             /* the selection or the key window changed */
void FCQuickLookBegin(id panel);                          /* the responder chain's begin/endPreviewPanelControl: */
void FCQuickLookEnd(id panel);
void FCQuickLookInstallSpaceKey(void);
id<FCContext> FCQuickLookContext(void);                   /* the context the panel belongs to while it shows (the panel itself is the key window then) */

/* the menus */
NSMenu *FCBuildMainMenu(id target);
NSMenu *FCBuildContextMenu(int kind, NSArray *selection, id target);      /* 0 desktop, 1 icons, 2 window background */
void FCFillContextMenu(NSMenu *menu, NSString *clickedPath);      /* a view's context menu, called from its delegate's menuNeedsUpdate: (list, column, gallery view): the clicked item is selected, none = window background */

/* the desktop */
@interface FCDesktopView : NSView <FCContext>
- (NSRect)iconRect:(id)item;
- (void)sortBy:(NSString *)key;
- (void)setSnapToGrid:(BOOL)on;
- (void)cleanUp;
- (void)forgetPlaces;                                    /* test aid "deskreset": drop every remembered place and stack and read the Desktop again (the places of ~/Desktop/.DS_Store, which the harness deletes, are not kept in memory) */
- (BOOL)useStacks;
- (NSString *)stackBy;                                    /* nil = no stacks, else kind, dateLastOpened, dateAdded, dateModified, dateCreated, label */
- (void)setStackBy:(NSString *)key;
- (NSMutableDictionary *)viewSettings;                    /* View Options of the desktop (the panel's keys) */
- (void)setViewSetting:(id)v forKey:(NSString *)k;
@property (readonly) BOOL snapToGrid;
@property (readonly, copy) NSString *arrangeBy;
@end
FCDesktopView *FCTheDesktopView(void);
void FCCreateDesktopWindows(void);

/* drag and drop of files: the paths on the dragging pasteboard, and what a drop does (a move on the same volume, else a copy; Option copies) */
NSArray<NSString *> *FCPathsOfDrag(id<NSDraggingInfo> info);
NSDragOperation FCDropOperation(id<NSDraggingInfo> info, NSString *destFolder);
BOOL FCPerformDrop(id<NSDraggingInfo> info, NSString *destFolder);
void FCStartDrag(NSView *view, NSArray<NSString *> *paths, NSArray<NSImage *> *images, NSArray *frames, NSEvent *event, id<NSDraggingSource> source);

/* Go to Folder, Connect to Server, Recent Folders (FCGoTo.m) */
void FCShowGoToFolder(void);
void FCShowConnectToServer(void);
NSArray<NSString *> *FCFavoriteServers(void);                 /* Connect to Server: ~/Library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.FavoriteServers.sfl4 */
NSArray<NSString *> *FCRecentServers(void);
void FCAddFavoriteServer(NSString *url);
void FCRemoveFavoriteServer(NSString *url);
void FCRememberRecentFolder(NSString *path);
void FCFillRecentFoldersMenu(NSMenu *m, id target, SEL action);
void FCShowTags(NSArray<NSString *> *paths);                  /* Tags… panel (FCTags.m) */
void FCShowRenamePanel(NSString *path, void (^done)(NSString *newPath));      /* FCRename.m: the column and gallery views rename through a small panel */
