# Font Book

Font Book (`com.apple.FontBook`, 11.0 / 526.4.0.1 so that LaunchServices accepts the bundle id) as a program on the Mac's AppKit: unified toolbar (sidebar button, title and typeface count, filter, grid/sample/list, size slider, info, search), source list (Fonts, Languages, Collections, Smart Collections) and a collection view of typeface tiles ("Aa" sample in the face, number of styles, family name).  Families come from `NSFontManager`; Fixed Width is the smart collection of fixed-pitch faces; the five collections are hand lists.

    sh build.sh OUTDIR ; sh test/shot.sh "Font Book"|PATH out.png     # macOS

Compared with the original on the Mac VM (2026-12-16): same window size and position, sidebar 158 pt, six columns of 117 pt tiles at the same offsets, same toolbar order.  Differences: the original's sidebar is an inset glass panel and the disabled (grey) fonts of the original (fonts that are not installed) are not shown: that list is not available here, the typeface count differs (the original counts 362 enabled typefaces, here every installed style), Sample and List modes list every family with its name and style count (Sample adds a line in the face); no detail/preview pane, no validation, no Add Fonts, collections are fixed.

CI: the build-only workflow (`.github/workflows/fontbook.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
