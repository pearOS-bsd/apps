# System Settings (our own)

One Objective-C source on the real AppKit for pearOS and macOS.  A window with a sidebar of settings panes, a search field, back / forward and the pane title in the toolbar,
and `x-apple.systempreferences:` URLs.  The panes (`SSPanes.m`) change the real settings through CFPreferences (cfprefsd, the preference domains and keys the system reads)
and through the real services (CoreAudio, CoreGraphics); a control that cannot change a real setting is disabled.  Pane icons are our own drawn tiles, or the installed
pane bundles' icons through IconServices when they exist.  The panes that are not written leave the detail side empty.  See `docs/development/apps/systemsettings.md`.

    sh build-mac.sh out                                  # macOS; LS_SETTINGS=<LaunchServices>/settings
    "out/System Settings.app/Contents/MacOS/System Settings" [-r ROOT] [--sidebar] [x-apple.systempreferences:ID]

`SETTINGS_SHOT=/path.png` writes a picture of the window and quits.  The pearOS build (`build-bsd.sh`) was not updated for `SSUI.m` / `SSPanes.m` yet.
