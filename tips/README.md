# Tips

Our `/System/Applications/Tips.app` (bundle id `com.apple.helpviewer`, 26.7): a window of 908 x 698 with the toolbar (Show Sidebar, Previous / Next, Home), the home page (heading, search field, user guide card, three featured topics, tip collections), collection and tip pages, back / forward history, the collections sidebar (hidden at first) and the original's menu bar titles.

    sh build.sh OUTDIR     # macOS
    Tips --selftest

Compared with the original on the Mac VM (macOS 26.7.2, 2026-12-17): same window frame, same toolbar buttons, same heading, search field and card positions, same menu titles (File, Edit, View, Window, Help; the Window menu's Move & Resize and tiling items come from AppKit).

Not done: Apple's tips and user guides (downloaded from Apple's servers with Apple's artwork; ours are our own texts and symbols), the user guide categories row, Help Search, links between guides, other languages.

CI: `.github/workflows/tips.yml` is build-only and waits for a hosted macOS runner; build and comparison were done on the Mac VM.
