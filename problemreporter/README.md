# Problem Reporter

Our `/System/Library/CoreServices/Problem Reporter.app` (`com.apple.ProblemReporter`, `LSUIElement`): the "<App> quit unexpectedly" window.

    sh build.sh OUTDIR
    "OUTDIR/Problem Reporter.app/Contents/MacOS/Problem Reporter" ~/Library/Logs/DiagnosticReports/X.ips

Measured on the Mac VM (2026-12-18, a Cocoa app crashing two seconds after launch): the window, its AX tree and the Show Details state are in the header of `src/main.m`; the AX tree of ours matches (520 x 195 at (380, 156), details 1000 x 699 at (280, 30), every control frame equal).  Pictures: `problemreporter-window.png` (the Mac's) and `problemreporter-ours-window.png`.

* NOT captured: the Apple event `ReportCrash` sends.  `ReportCrash` starts the app by its fixed path (a stub with the same bundle id registered in Launch Services was not used) and refuses `DYLD_INSERT_LIBRARIES`, so neither a stand-in nor an injected logger saw it.  Needs dtrace on `AESendMessage` or a decompile.  Ours takes the report as a file argument or an open-document event (`.ips`, `.crash`); that is a guess about the form.
* Nothing is sent to Apple (no cloud), so the second sentence of the text is left out.  The Comments field opens a text area whose text is not stored (not measured on the Mac).  Reopen opens the `.app` containing `procPath`.
* Texts come from the system app's `Localizable.loctable` at run time (`common/SystemBundle.h`).  Not run on pearOS.
