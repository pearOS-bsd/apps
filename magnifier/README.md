# Magnifier

Objective-C AppKit program for the original `com.apple.Magnifier` 1.0 (1).  `sh build.sh OUTDIR` on macOS (APP_ID, APP_VERSION, APP_BUILD override).

Measured on the original (Mac VM, vGPU, no camera): 900 x 450 window at (190,155) titled "Untitled", sidebar with a "Live" tile and a round capture button,
inspector toggle at the right of the toolbar, content "No cameras found"; menus Magnifier, File, Edit, View, Camera, Image, Window, Help.
Ours: the same window, sidebar, toolbar and menus; the cameras are the AVFoundation video devices (none: "No cameras found"; one: its live picture).
Not written: capture, brightness/contrast and the colour filters, detection mode, documents (`com.apple.magnifier.document`): those items are disabled.
Docs: `docs/development/apps/magnifier.md`.
