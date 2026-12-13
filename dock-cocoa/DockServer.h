/* The Mach services the Dock PROVIDES (com.apple.dock.server first): check in with the bootstrap server and receive. The launchd job must declare the names in MachServices
 * (research/dock-trace/dock-switch.sh does).  First step: every message is logged (id, size, the first bytes) to /tmp/dock-server.log so that the protocol can be read from real clients (AppKit asks the
 * Dock to minimize a window); no reply is sent yet. */
#import <Foundation/Foundation.h>
void DockServerStart(const char *serviceName);
#import <mach/mach.h>
typedef BOOL (^DockMinimizeHandler)(uint32_t windowID, NSString *title, BOOL animate, mach_port_t client, uint64_t psn);
void DockServerSendSelectWindow(mach_port_t client, uint32_t windowID);   /* CoreDock client message 97000 (_XSelectWindow): the application brings the window back (AppKit: -[NSWindow _selectWindow:] -> _doRestoreComingFromDock:forceActivation:wantsToBeKey:) */
void DockServerSetMinimizeHandler(DockMinimizeHandler h);       /* called on the main queue for every window of message 96508; YES: the window is minimized (the answer to the application is TransactionComplete with result 1; 0 means "restored") */
typedef void (^DockRestoreHandler)(uint32_t windowID);
void DockServerSetRestoreHandler(DockRestoreHandler h);         /* message 96509: the application brings a minimized window back, its tile goes */
void DockDebugLog(NSString *line);          /* the debug log (see DockServer.m) */
