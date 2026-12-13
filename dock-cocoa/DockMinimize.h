/* The windows that applications minimized into the Dock (CoreDock's message 96508 of com.apple.dock.server, see DockServer.m): the Dock takes the window off the screen and keeps a tile for it
 * between the folders and the Trash; a click on the tile puts the window back.  Own code, BSD-2-Clause. */
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
@interface DockMinimized : NSObject
@property uint32_t windowID;
@property (copy) NSString *title;          /* the window's title (the tile's label) */
@property (copy) NSString *appPath;        /* the application's bundle: its icon is the tile's picture (the real Dock shows the window's image with the icon in a corner) */
@property uint32_t client;                 /* the send right of the application's CoreDock port (message 96519): SelectWindow goes there */
@property CGRect frame;                    /* the window's frame (top left origin) when it was minimized */
@end
NSArray<DockMinimized *> *DockMinimizedWindows(void);
BOOL DockMinimizeWindow(uint32_t windowID, NSString *title, BOOL animate, uint32_t client, uint64_t psn);     /* YES: the window has a tile (psn: the process serial number the application sent: its icon) */
void DockRestoreMinimized(DockMinimized *m);                                    /* the application is asked to bring the window back (CoreDock SelectWindow), the tile goes */
void DockForgetMinimized(uint32_t windowID);                                   /* the application restored the window itself: the tile goes */
void DockMinimizedSetChangedHandler(void (^h)(void));                           /* the list changed: the controller rebuilds the tiles */
