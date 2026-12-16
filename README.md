# apps

The programs of the desktop: `dock-cocoa/` (the Dock: a Mach-O program on the Mac's frameworks, wire-compatible with Apple's; the old GNUstep Dock was removed 2026-11-27), `finder/` (Finder and desktop), `topbar/` (SystemUIServer: the menu bar and its status items), `loginwindow/`, `terminal/`, `textedit/`, `ksa/` (Keyboard Setup Assistant), `uitest/`.  Each folder has its own `build.sh` / `Makefile`.

## loginwindow/session

What `loginwindow` does for the Apple menu: the handlers of its Apple events, the confirmation dialogs, the Force Quit panel. Build on a Mac: `sh loginwindow/session/build.sh OUT`. Status and evidence: `docs/development/APPLE-MENU.md` in the docs repository.
