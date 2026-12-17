# Script Editor

Script Editor (`com.apple.ScriptEditor2`, 2.11 / 235) as a program on the Mac's AppKit and OSAKit: document based (`.scpt` compiled scripts, `.applescript` text, `.scptd` bundles), the toolbar (Record, Stop, Run, Compile | show/hide results), the language and element bar, the script pane and the Description / Result / Log pane with its three-icon switch.  Run compiles with `OSAScript` and shows the display value (`return 6*7` gives `42` in Result and Log); a compile error selects the range and shows the message.

    sh build.sh OUTDIR ; sh test/shot.sh "Script Editor"|PATH out.png     # macOS

Compared with the original on the Mac VM (2026-12-16): window 700 x ~682 at 20,33, same toolbar glyphs and group, same bar and the lower pane, same File menu items in the main part.  Differences: no syntax colouring, no element popup contents, no Record (beeps), Stop does not interrupt a running script, no Dictionary browser, no Open Dictionary, no Settings window, no formatted (pretty-printed) text after compile, Script menu without the language-specific entries.

CI: the build-only workflow (`.github/workflows/scripteditor.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
