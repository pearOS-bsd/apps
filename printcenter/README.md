# Print Center

Objective-C AppKit program for the original `com.apple.printcenter` 1.0 (32.7).  `sh build.sh OUTDIR` on macOS (APP_ID, APP_VERSION, APP_BUILD override).

Measured on the original (Mac VM, vGPU, no printer): 900 x 450 window at (190,155), sidebar 250 wide with "All Jobs" and a "+" at the foot, title "No Printers",
three grey placeholder bars in the content; menus Print Center, File, Edit, View, Printer, Job, Window, Help.
Ours: the same window, sidebar and menus.  Not written: printers and jobs (they come from the printing system's daemon), so the Printer and Job items are disabled and "+" does nothing.
Docs: `docs/development/apps/printcenter.md`.
