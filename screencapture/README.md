# screencapture

Our `/usr/sbin/screencapture`: whole screens, a rectangle (`-R`), a window (`-l`), to files or the clipboard (`-c`), with `-t -T -D -m -r -p -x`, Apple's messages and usage text, the `com.apple.screencapture` preferences (`location`, `name`, `type`, `include-date`), the file names (`Screenshot 2026-12-14 at 16.50.28.png`, the time as the locale writes it) and the `kMDItemIsScreenCapture`, `kMDItemScreenCaptureType`, `kMDItemScreenCaptureGlobalRect` metadata.

    sh build.sh OUTDIR          # macOS
    sh test/oracle.sh TOOL DIR  # prints what TOOL does; CI diffs ours against Apple's on a macOS 26 runner

Not written: the interactive modes (`-i -w -W -s -U`, so Cmd-Shift-4 and 5), video, the floating thumbnail (`screencaptureui`), `-M -P -B -u -J -z`, the shutter sound is not checked.  Not compared by the test: the picture's pixels, `-l`.

On pearOS it does not work yet: CoreGraphics takes a picture with the window server request 30258 (`HWCaptureDesktop`), which `SkyLight/server/sls_generic.c` does not implement, so `CGWindowListCreateImage` returns NULL (seen on the FreeBSD VM, 2026-12-15).  It is not built by the ISO.  Who calls it on a Mac, and with what arguments: `docs/development/DEFAULT-APPS.md`.
