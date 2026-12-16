# apps

The programs of the desktop: `dock-cocoa/` (the Dock: a Mach-O program on the Mac's frameworks, wire-compatible with Apple's; the old GNUstep Dock was removed 2026-11-27), `finder/` (Finder and desktop), `topbar/` (SystemUIServer: the menu bar and its status items), `loginwindow/`, `terminal/`, `textedit/`, `ksa/` (Keyboard Setup Assistant), `uitest/`.  Each folder has its own `build.sh` / `Makefile`.

## loginwindow/session

What `loginwindow` does for the Apple menu: the handlers of its Apple events, the confirmation dialogs, the Force Quit panel. Build on a Mac: `sh loginwindow/session/build.sh OUT`. Status and evidence: `docs/development/APPLE-MENU.md` in the docs repository.

`launchers/` holds the small applications of macOS that only ask another program to act (Mission Control, Apps, Time Machine ...).

`screencapture/` is /usr/sbin/screencapture (non-interactive), `systemuiserver-cocoa/` the agent that takes the screenshot hot keys.

Applications of macOS written for pearOS (docs/development/DEFAULT-APPS.md): `launchers/` (Apps, Mission Control, Siri, Time Machine, About This Mac, Screenshot, the Finder's place openers), `screencapture/`, `systemuiserver-cocoa/` (screenshot hot keys), `stickies/`, `digitalcolormeter/`, `calculator/` (Basic mode), `textedit-mac/` (the Mach-O TextEdit).  Each has a README with what was compared with the original and what was not.
