# screencapture

Our `/usr/sbin/screencapture`: whole screens, a rectangle (`-R`), a window (`-l`), to files or the clipboard (`-c`), with `-t -T -D -m -r -p -x`, Apple's messages and usage text, the `com.apple.screencapture` preferences (`location`, `name`, `type`, `include-date`), the file names (`Screenshot 2026-12-14 at 16.50.28.png`, the time as the locale writes it) and the `kMDItemIsScreenCapture`, `kMDItemScreenCaptureType`, `kMDItemScreenCaptureGlobalRect` metadata.

    sh build.sh OUTDIR          # macOS
    sh test/oracle.sh TOOL DIR  # prints what TOOL does; CI diffs ours against Apple's on a macOS 26 runner

`-i` and `-s` drag out a rectangle (`src/select.m`; Control sends it to the clipboard, Escape cancels).  Its look (dimming, crosshair, size label) was NOT compared with Apple's, and on pearOS the overlay is **invisible** (it takes the drag and `drawRect:` runs, but nothing reaches the screen).  `-U` starts `apps/screencaptureui` (the toolbar of Command-Shift-5, window selection, thumbnail; `PEAR_SCREENCAPTUREUI` names its path) and waits for it.  The preference, picture and file-name code is shared with it in `common/ScreenShotFile.h`.  Not written: window selection by `-w -W` and the space key of `-i`, video, `-M -P -B -u -J -z`, the shutter sound is not checked.  Not compared by the test: the picture's pixels, `-l`.

On pearOS (`build-bsd.sh`, FreeBSD VM, 2026-12-15): Command-Shift-3 through `systemuiserver-cocoa` writes the screen to the Desktop, pixel for pixel what the window server composes.  It needs the `feature/screen-capture` branches of WindowServer, SkyLight and d.  Command-Shift-4 with an injected drag writes exactly the dragged rectangle.  A whole screen and `-R` use the display capture (`HWCaptureDesktop`); `-l` (the window list capture) is not answered by the window server yet.  The date in the file name falls back to the 24 hour form because NSDateFormatter gives nothing there.  Not in the ISO.
