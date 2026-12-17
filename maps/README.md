# Maps

Our `/System/Applications/Maps.app` (`com.apple.Maps 3.0`) as a program on the Mac's AppKit (Objective-C, one source file; the frame, sidebar, first-run page and menus are a JSON string at the top of `src/main.m`, produced from what the original shows on the Mac VM).

* **Window** 1024 x 698 as the original's: sidebar panel (search field, Places: Pinned, Saved Places, Guides, Routes), map area with its control column, the first-run page "Get Notified when Friends Share Their ETAs".
* **Menus**: the titles of the original's menu bar, read with the accessibility API (items we do not implement are greyed).
* First run: `WelcomeShown` (preference) hides the first-run page; `--args -WelcomeShown YES` for tests.

    sh build.sh OUTDIR     # macOS
    Maps --selftest

Needs services we do not have (stated, not faked): Apple's map tiles, search, directions, sharing and Look Around (online, GeoServices); location services.  Content areas say so.

Verified on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): builds, starts, draws the first-run page and the window; compared with the original's screenshot and frame by eye (not pixel by pixel).  Not done: icons (ours are not drawn yet), preference keys of the original, other languages, keyboard navigation of the sidebar.

CI: `.github/workflows/maps.yml` is build-only and waits for a hosted macOS runner; build and run were done on the Mac VM.
