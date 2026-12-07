# WindowManager (Cocoa): window tiling for pearOS

**Status (GPU VM, 2026-12-07).**  The Mac's way (this directory's agent: the BSXPC server of `com.apple.windowmanager.server`) is written and its geometry is tested, but it cannot run yet: BoardServices traps (signal 5) when a reply block of that service is called on pearOS, and AppKit waits for those replies.  What ships is `inproc/WMInProcess.m`: the same behaviour done inside the application (compiled into the Finder with `FC_EXTRA_SRC`, `iso/build.sh` does it): the tile requests of `-[NSWMWindowCoordinator requestTilingForWindow:tilingPosition:]`, the window tag that enables the menu items, and the drag to the screen edge with the tile preview.  The window drag itself is the window server's (WindowServer `SLSPackagesDragWindowRelativeToMouse`, message 30183).  See `docs/development/WINDOW-SNAPPING.md`.

The tiling half of WindowManager.app (macOS 15 / 26), as a Cocoa agent on the real AppKit:

| file | what |
|---|---|
| `WMServer.m` | the BSXPC server of `com.apple.windowmanager.server` (the service AppKit's `WMClientWindowManager` connects to).  It keeps the windows the clients announce, answers a **tiling request** (`Window > Move & Resize`, the popover of the green button, `Fill`, `Center`: `_WMRequestTilingPositionActionInfo`) with a `_WMClientResizeWindowRequest` that AppKit carries out, and lets every fence of a transaction go.  Same classes, selectors and objects as the Mac's WindowManager (no protocol of our own). |
| `WMEdgeDrag.m` | the drag to the edge of the screen: every 30 ms it looks at the pointer, the left button and the windows (a window that follows the pointer is the one dragged), shows the **tile preview** while the pointer is in a hot zone and asks the window to take the tile when the button goes up; a tiled window dragged away gets its old size back.  Preferences `EnableTilingByEdgeDrag` / `EnableTopTilingByEdgeDrag` of `com.apple.WindowManager` (absent = YES). |
| `WMTiling.c/.h` | the geometry, in plain C: tile frames of every tiling position and the hot zones, with the numbers measured on the Mac VM (`test/tiling_test.c` checks them; CI: `.github/workflows/windowmanager.yml`). |
| `WMSky.c` | the few SkyLight calls (window list, bounds, level) through `dlsym`. |
| `inproc/WMInProcess.m` | the in-process version (see above); `FC_EXTRA_SRC="$PWD/inproc/WMInProcess.m $PWD/WMTiling.c" sh ../finder-cocoa/build-bsd.sh OUT`.  `touch /tmp/wm-inproc-log` logs it to the application's log. |
| `Info.plist` | also linked into the program (`-sectcreate __TEXT __info_plist`): BoardServices reads `BSServiceDomains` of `com.apple.windowmanager.server` from it. |
| `launchd/com.apple.WindowManager.tiling.plist` | the job (MachServices `com.apple.windowmanager.server`, the console user). |
| `build-bsd.sh` | builds it on FreeBSD (`sh build-bsd.sh OUT`, like NotificationCenter); on a Mac: `clang -fobjc-arc -o WindowManager main.m WMServer.m WMEdgeDrag.m WMSky.c WMTiling.c -framework Cocoa -framework ApplicationServices -sectcreate __TEXT __info_plist Info.plist`. |

Evidence, measurements, status: `docs/development/WINDOW-SNAPPING.md`.  `WM_LOG=1` logs every step on stderr; `WM_FORCE_EDGE=1` ignores the preferences (tests on a Mac where the real WindowManager is switched off).  The executable must be called `WindowManager`: the window server lets that program order and watch the windows of every connection.

Run it by hand on the GPU VM (as root, a Mach-O runs natively; the first check-in of an unknown name by root makes the service): `mkdir /tmp/wmtest; cp WindowManager /tmp/wmtest; cd /tmp/wmtest; WM_LOG=1 ./WindowManager`.
