# TV

Our `/System/Applications/TV.app` (`com.apple.TV 1.6.6`) as a program on the Mac's AppKit (Objective-C, one source file; the frame, sidebar, first-run page and menus are a JSON string at the top of `src/main.m`, produced from what the original shows on the Mac VM).

* **Window** 1151 x 628 as the original's: sidebar panel (Search, Home, Store; Library: Recently Added, Movies, TV Shows, Family Sharing; account row), the first-run dialog; Movies lists the files of ~/Movies and opens them on double click. The Apple TV and MLS channel rows are left out.
* **Menus**: the titles of the original's menu bar, read with the accessibility API (items we do not implement are greyed).
* First run: `WelcomeShown` (preference) hides the first-run page; `--args -WelcomeShown YES` for tests.

    sh build.sh OUTDIR     # macOS
    TV --selftest

Needs services we do not have (stated, not faked): the store, channels, Apple TV content (online, FairPlay); the in-app player.  Content areas say so.

Verified on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): builds, starts, draws the first-run page and the window; compared with the original's screenshot and frame by eye (not pixel by pixel).  Not done: icons (ours are not drawn yet), preference keys of the original, other languages, keyboard navigation of the sidebar.

CI: `.github/workflows/tv.yml` is build-only and waits for a hosted macOS runner; build and run were done on the Mac VM.
