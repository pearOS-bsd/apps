# WindowManager (Cocoa): window tiling for pearOS

**Status (GPU VM, 2026-12-07).**  The agent is the server of `com.apple.windowmanager.server` the way the Mac's WindowManager is, and it answers (BSXPC replies work: the first version called the reply blocks with the wrong arguments, see `docs/development/WINDOW-SNAPPING.md`).  What it does: tiling requests (Window > Move & Resize, Fill, Center, Return to Previous Size, the green button's popover), the window tag and tiling state that AppKit's menu validation reads, the answer to a minimize / restore request, the drag to the screen edge with the tile preview.  The window drag itself is the window server's (`SLSPackagesDragWindowRelativeToMouse`, message 30183).  `inproc/WMInProcess.m` (the same behaviour inside the application, compiled into the Finder with `FC_EXTRA_SRC`) stays as the fallback of `iso/build.sh` when the agent does not build.

The tiling half of WindowManager.app (macOS 15 / 26), as a Cocoa agent on the real AppKit:

| file | what |
|---|---|
| `WMServer.m` | the BSXPC server of `com.apple.windowmanager.server` (the service AppKit's `WMClientWindowManager` connects to).  It keeps the windows the clients announce, answers a **tiling request** (`Window > Move & Resize`, the popover of the green button, `Fill`, `Center`: `_WMRequestTilingPositionActionInfo`) with a `_WMClientResizeWindowRequest` that AppKit carries out, and lets every fence of a transaction go.  Same classes, selectors and objects as the Mac's WindowManager (no protocol of our own). |
| `WMEdgeDrag.m` | the drag to the edge of the screen: every 30 ms it looks at the pointer, the left button and the windows (a window that follows the pointer is the one dragged), shows the **tile preview** while the pointer is in a hot zone and asks the window to take the tile when the button goes up; a tiled window dragged away gets its old size back.  Preferences `EnableTilingByEdgeDrag` / `EnableTopTilingByEdgeDrag` of `com.apple.WindowManager` (absent = YES). |
| `WMDebug.m` | debugging aids, off unless an environment variable is set: `WM_OSLOG=1` (os_log of Apple's frameworks and every `objc_exception_throw` to stderr: this found the reply-block problem), `WM_PROBE=1` (what BoardServices knows about the protocol), `WM_PROBE2=1` (the answers of the space and menu bar calls of SkyLight). |
| `WMTiling.c/.h` | the geometry, in plain C: tile frames of every tiling position and the hot zones, with the numbers measured on the Mac VM (`test/tiling_test.c` checks them; CI: `.github/workflows/windowmanager.yml`). |
| `WMSky.c` | the few SkyLight calls (window list, bounds, level) through `dlsym`. |
| `inproc/WMInProcess.m` | the in-process version (see above); `FC_EXTRA_SRC="$PWD/inproc/WMInProcess.m $PWD/WMTiling.c" sh ../finder-cocoa/build-bsd.sh OUT`.  `touch /tmp/wm-inproc-log` logs it to the application's log. |
| `Info.plist` | also linked into the program (`-sectcreate __TEXT __info_plist`): BoardServices reads `BSServiceDomains` of `com.apple.windowmanager.server` from it. |
| `launchd/com.apple.WindowManager.tiling.plist` | the job (MachServices `com.apple.windowmanager.server`, the console user). |
| `build-bsd.sh` | builds it on FreeBSD (`sh build-bsd.sh OUT`, like NotificationCenter); on a Mac: `clang -fobjc-arc -o WindowManager main.m WMServer.m WMEdgeDrag.m WMSky.c WMTiling.c -framework Cocoa -framework ApplicationServices -sectcreate __TEXT __info_plist Info.plist`. |

Evidence, measurements, status: `docs/development/WINDOW-SNAPPING.md`.  `WM_LOG=1` logs every step on stderr; `WM_FORCE_EDGE=1` ignores the preferences (tests on a Mac where the real WindowManager is switched off).  The executable must be called `WindowManager`: the window server lets that program order and watch the windows of every connection.

Run it by hand on the GPU VM (as root, a Mach-O runs natively; the first check-in of an unknown name by root makes the service): `mkdir /tmp/wmtest; cp WindowManager /tmp/wmtest; cd /tmp/wmtest; WM_LOG=1 ./WindowManager`.
