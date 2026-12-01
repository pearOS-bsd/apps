/* Finder windows (FCBrowser.m) and the views inside them (FCBrowserViews.m). */
#import "FCCommon.h"
@class FCBrowser;

@interface FCIconContent : NSView
@property (weak) FCBrowser *owner;
- (void)setFolder:(NSString *)path;
- (void)reload;
- (NSUInteger)itemCount;
- (NSArray<NSString *> *)selectedPaths;
- (void)selectPaths:(NSArray<NSString *> *)paths;
- (void)beginRename;
- (void)selectAll;
- (void)deselectAll;
@end

@interface FCSidebar : NSVisualEffectView
@property (weak) FCBrowser *owner;
- (void)setCurrent:(NSString *)path;
@end

@interface FCBrowser : NSObject <NSWindowDelegate, NSToolbarDelegate, FCContext>
- (void)dumpLayers;
@property (readonly) NSWindow *window;
@property (readonly, copy) NSString *folder;
+ (FCBrowser *)browserForFolder:(NSString *)path;
+ (BOOL)hasBrowsers;
+ (FCBrowser *)frontBrowser;
- (void)navigateTo:(NSString *)path history:(BOOL)push;
- (void)goBack;
- (void)goForward;
- (void)goEnclosing;
- (void)openItem:(NSString *)path;
- (void)selectionChanged;
@end
