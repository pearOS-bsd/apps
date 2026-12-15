# The launcher applications

Eleven small applications macOS ships that only ask another program to do something.  Each was read from the Mac's binary (macOS 26.7.2, x86_64, static disassembly) and does the same calls.

| application on a Mac | name on pearOS | what it does |
|---|---|---|
| Apps | Apps | `CoreDockSendNotification(com.apple.launchpad.toggle)` |
| Mission Control | Pear Control | `CoreDockSendNotification`: argv[1] 0 `com.apple.expose.awake` (default), 1 `com.apple.showdesktop.awake`, 2 `com.apple.expose.front.awake` |
| Siri | Piri | `LSOpenCFURLRef(/System/Library/CoreServices/Siri.app)` |
| Time Machine | Pime Machine | argv[1] 0 distributed `com.apple.peabody.show` (default), 1 opens `x-apple.systempreferences:com.apple.Time-Machine-Settings.extension`, 2 `com.apple.peabody.backupnow`, 3 cancels the running backup (`_CSBackup*`), 4 `com.apple.peabody.browseOtherDisks` |
| About This Mac | About This Mac | XPC to `com.apple.systemprofiler`: `messagestring=showAboutThisMac`, `origin=spotlight-launcher`, then quits |
| AirDrop, Computer, Network, Recents, iCloud Drive, All My Files (in Finder.app) | PearDrop, Computer, Network, Recents, Pear Cloud Drive, All My Files | AppleScript `tell app "Finder" to «event fndrovir» "<name>"` |

Identifiers, versions, executable names and paths are the Mac's, so programs that look for them find these.  The display and bundle names of Apple's trademarks are ours (`docs/development/DEFAULT-APPS.md`); `apple` as the second argument of the build keeps the Mac's names, to stand in for an original.  The icons are drawn by `tools/mkicon.py`; nothing of Apple's is used.

    sh build.sh OUTDIR [ours|apple]       # macOS
    sh build-bsd.sh OUTDIR [ours|apple]   # FreeBSD (pearOS)
    sh test/compare.sh OUTDIR [/]         # macOS, OUTDIR built with "apple"; with "/" the Mac's originals are traced too

State (2026-12-15): on macOS 26.7.2 the 21 runs of `test/compare.sh` print the same calls for ours and for Apple's.  On pearOS all build; ten run and exit 0, `About This Mac` did not exit within 60 s without a window server.  What the calls then do on pearOS is NOT verified, and parts of it are missing: our Dock does not handle `com.apple.launchpad.toggle` or the expose notifications from here, our Finder has no handler for the `fndr`/`ovir` Apple event (pearOS does not route Apple events between processes), and there is no `com.apple.systemprofiler` service.
