/* com.apple.dock.fullscreen: what AppKit asks the Dock when a window enters or leaves full screen (AppKit 26: _NSFullScreenDockConnection*, an XPC dictionary per request with the integer key "message").
 * The Dock makes the full-screen space (SkyLight, type 4), puts the windows into it and shows it; the application then does the transition itself.  Own code, BSD-2-Clause. */
void DockFullScreenStart(void);
#import <Foundation/Foundation.h>
void DockFullScreenAnswer(void *request, void *reply);     /* fills the reply dictionary of a request dictionary (xpc_object_t both; the service calls it, and so does test/fullscreen_test.m) */
