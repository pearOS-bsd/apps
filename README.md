# apps

The programs of the desktop: `dock-cocoa/` (the Dock: a Mach-O program on the Mac's frameworks, wire-compatible with Apple's; the old GNUstep Dock was removed 2026-11-27), `finder/` (Finder and desktop), `topbar/` (SystemUIServer: the menu bar and its status items), `loginwindow/`, `terminal/`, `textedit/`, `ksa/` (Keyboard Setup Assistant), `uitest/`.  Each folder has its own `build.sh` / `Makefile`.

`launchers/` holds the small applications of macOS that only ask another program to act (Mission Control, Apps, Time Machine ...).

`screencapture/` is /usr/sbin/screencapture (non-interactive), `systemuiserver-cocoa/` the agent that takes the screenshot hot keys.
