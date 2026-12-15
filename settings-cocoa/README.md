# System Settings (our own)

One Objective-C source on the real AppKit for pearOS and macOS.  Milestone 2 of `docs/development/SYSTEM-SETTINGS.md` in the docs repository:
a window with the sidebar of the installed panes (order and sections of System Settings' `Sidebar.plist`), a search field, the pane title in the
window title, and `x-apple.systempreferences:` URLs.  The pane itself is **not hosted yet** (ExtensionKit / ViewBridge, milestone 4): the detail side
shows what the registry knows about the pane.  The registry is `LaunchServices/settings` (SPRegistry), shared with the `settingspanes` tool.

    sh build-mac.sh out                                  # macOS; LS_SETTINGS=<LaunchServices>/settings
    sh build-bsd.sh out                                  # pearOS (FreeBSD), the way finder-cocoa builds
    "out/System Settings.app/Contents/MacOS/System Settings" [-r ROOT] [--dump [URL]] [x-apple.systempreferences:...]
    sh test/check.sh "<app binary>" <settingspanes>      # made-up panes, no Apple file

`SETTINGS_SHOT=/path.png` writes a picture of the window and quits (used by CI).
