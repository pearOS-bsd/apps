# SystemUIServer (the screenshot hot keys)

On a Mac `SystemUIServer` registers the window server's symbolic hot keys for Command-Shift-3, 4 and 5 (28-31, 184) and starts `/usr/sbin/screencapture` when one is pressed; this agent does the same (`main.m`).  On pearOS the menu extras are ControlCenter's, so nothing else is here.

    sh build.sh OUTDIR        # macOS
    sh build-bsd.sh OUTDIR    # FreeBSD (pearOS)

Needs on pearOS: the WindowServer and SkyLight that match hot keys and answer `HWCaptureDesktop` (branches `feature/screen-capture` of WindowServer, SkyLight and d).  Verified on the FreeBSD VM (2026-12-15) with the key presses injected: Command-Shift-3 writes a picture of the screen to the Desktop, and Command-Shift-4 followed by a drag writes the dragged rectangle.  Command-Shift-5 does nothing useful yet (`screencapture -U` is not written).  Not verified on a Mac (two programs registering the same keys), and not in the ISO.
