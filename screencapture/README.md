# screencapture

Our `/usr/sbin/screencapture`: whole screens, a rectangle (`-R`), a window (`-l`), to files or the clipboard (`-c`), with `-t -T -D -m -r -p -x`, Apple's messages and usage text, the `com.apple.screencapture` preferences (`location`, `name`, `type`, `include-date`), the file names (`Screenshot 2026-12-14 at 16.50.28.png`, the time as the locale writes it) and the `kMDItemIsScreenCapture`, `kMDItemScreenCaptureType`, `kMDItemScreenCaptureGlobalRect` metadata.

    sh build.sh OUTDIR          # macOS
    sh test/oracle.sh TOOL DIR  # prints what TOOL does; CI diffs ours against Apple's on a macOS 26 runner

Not written: the interactive modes (`-i -w -W -s -U`, so Cmd-Shift-4 and 5), video, the floating thumbnail (`screencaptureui`), `-M -P -B -u -J -z`, the shutter sound is not checked.  Not compared by the test: the picture's pixels, `-l`.

On pearOS (`build-bsd.sh`, FreeBSD VM, 2026-12-15): Command-Shift-3 through `systemuiserver-cocoa` writes the screen to the Desktop, pixel for pixel what the window server composes.  It needs the `feature/screen-capture` branches of WindowServer, SkyLight and d.  A whole screen and `-R` use the display capture (`HWCaptureDesktop`); `-l` (the window list capture) is not answered by the window server yet.  The date in the file name falls back to the 24 hour form because NSDateFormatter gives nothing there.  Not in the ISO.
