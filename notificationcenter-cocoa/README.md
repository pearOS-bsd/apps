# notificationcenter-cocoa

The desktop widgets of pearOS: Notification Center's widget host (`com.apple.notificationcenterui`) for the real AppKit.  One Objective-C source, a Mach-O on pearOS (built by `build-bsd.sh`, same way as `../finder-cocoa`) and a normal program on macOS.

| file | what |
|---|---|
| `main.m` | entry; `--selftest DIR [SAMPLE.plist]` runs the preference round trip |
| `NCModel.[hm]` | widget kinds, the keyed-archive writer / reader (`CHSWidget`), the store: load, save, grid rules |
| `NCDraw.[hm]` | Calendar Month and Date, World Clock, the placeholders of extensions we cannot run |
| `NCHost.[hm]` | one window per widget (level -2147483601), the minute clock, appearance and style, the context menu |
| `NCWidgetView.m` | a widget's view: drawing and drag |
| `NCPanel.[hm]` | the panel of the menu bar clock: serves `com.apple.notificationcenterui.menu`, the delivered notifications (usernoted over NSXPC), Edit Widgets |
| `NCPopup.[hm]` | the context menu as a window of ours (pearOS does not place NSMenu pop-ups of an inactive process) |
| `NCGallery.m` | Edit Widgets |
| `NCSelfTest.m`, `tests/check-widgets.py` | write, read back and compare; python checks the plists against the structure of the Mac's own file |
| `compat/NCAppKit.h` | AppKit declarations missing from `../finder-cocoa/compat/FCAppKit.h` for the build on FreeBSD |
| `launchd/` | the job `com.apple.notificationcenterui` (`@USER@` = the console user) |

Preferences, geometry, what runs and the plan for chronod: `docs/development/WIDGETS.md`.

Build on pearOS: `SDK_WORK=<oss tree> sh build-bsd.sh OUTDIR`.  Build on a Mac: `clang -fobjc-arc *.m -framework Cocoa`.
Test aids (environment): `NC_DOMAIN`, `NC_STYLE=color|mono`, `NC_VARIANT`, `NC_NOGLASS`, `NC_OPEN_GALLERY`, `NC_DEBUG`.

## The list comes from usernoted's store (round 8)

`NCStore.m` (`NCStoredDelivered`) reads `~/Library/Group Containers/group.com.apple.usernoted/db2/db` read-only, in Apple's schema (`app`, `record`, `record.data` plist `req{iden,titl,subt,body}`), the same file on pearOS (written by `d/bsd/usernoted`) and on a Mac.  The panel no longer asks usernoted for the list.  Clear All and a click still go to usernoted over the wsbsd protocol until the `com.apple.usernotifications.listener` selectors are served.  Test: `sh tests/store-test.sh OUT` (FreeBSD, GNUstep; writes with `WSUNStore`, reads with `NCStoredDelivered`; 6 checks pass).  `build-bsd.sh` links a `libsqlite3` text stub.
