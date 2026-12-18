# screencaptureui

Our `/System/Library/CoreServices/screencaptureui.app` (`com.apple.screencaptureui`, "Screenshot"): the interface of macOS screenshots, as `screencapture -U` and Command-Shift-5 show it.  Started by `apps/screencapture` when it gets `-U` (`PEAR_SCREENCAPTUREUI` names another path), it takes the picture itself and exits when the thumbnail is gone.

    sh build.sh OUTDIR                                   # macOS -> OUTDIR/screencaptureui.app
    OUTDIR/screencaptureui.app/Contents/MacOS/screencaptureui --selftest

Measured on the Mac VM (macOS 26.7.2) and equal on screen:

* the full-screen overlay (layer 24): 50 % black outside a dashed rectangle with eight handles (default 960 x 600 centred), the blue tint (24 %) over the window under the pointer in window mode;
* the glass pill (layer 1499, 550 x 50, left edge at the middle of the display, `toolbarOrigin` of `com.apple.screencaptureui`): close, entire screen, window, selection, the same three for recording, Options, Capture (Record in the recording modes, "Capture ⏱ 5s" with a timer), tooltips (layer 1000);
* the Options menu (Save to, Timer, Options, Capture; the recording modes swap Clipboard/Preview for QuickTime Player, add Microphone and "Show Mouse Clicks") and the preferences it writes to `com.apple.screencapture` (`location`, `location-last`, `target`, `captureDelay`, `show-thumbnail`, `save-selections`, `showsCursor`): the same keys and values as the original after the same clicks;
* the floating thumbnail (right click menu: Save to Desktop / Documents / Clipboard, Open in Mail / Preview / Photos, Show in Finder, Delete, Markup, Close) and the "Screenshot" window (960 x 600 at 160,80, layer 3).

All texts come from the original's own bundle at run time (`common/SystemBundle.h`; `Localizable.loctable`).  Pictures: `window-list` capture (`common/ScreenShotFile.h`, shared with `screencapture`), the original's file name (`Screenshot 2026-12-18 at 09.16.47.png`), location, type and `kMDItemScreenCapture*` metadata; the file lands where `com.apple.screencapture` says.

Not written: video recording (the buttons are drawn, Record does nothing), the Markup tools (`MarkupUI` is a private framework; the button is greyed), remembering the selection between runs, the pointer in the picture, the thumbnail's slide-out and stacking, the HDR popover, the Touch Bar, the Trim window.  Differences seen: the record-window symbol is drawn over `macwindow` (the catalog has no badge version), the pill's glass is `NSGlassEffectView` when the system has it, the Markup window's title is not left-aligned.  Not checked on pearOS (needs the window-list capture of the window server, see `screencapture/README.md`).

CI: `.github/workflows/screencaptureui.yml` (build and `--selftest` on a macOS runner).
