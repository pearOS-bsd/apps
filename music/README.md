# Music

Our `/System/Applications/Music.app` (`com.apple.Music`) as a program on the Mac's AppKit (Objective-C, one source file; the frame, sidebar, first-run page and menus are a JSON string at the top of `src/main.m`, produced from what the original shows on the Mac VM).

* **Window** 980 x 600 as the original's: sidebar panel (Search, Home; Library: Recently Added, Artists, Albums, Songs; Store: iTunes Store), the player bar, the first-run dialog; Songs lists the audio files of ~/Music and opens them on double click. The menus are the TV program's with Music names (the original's tree was not captured).
* **Menus**: the titles of the original's menu bar, read with the accessibility API (items we do not implement are greyed).
* First run: `WelcomeShown` (preference) hides the first-run page; `--args -WelcomeShown YES` for tests.

    sh build.sh OUTDIR     # macOS
    Music --selftest

Needs services we do not have (stated, not faked): Apple Music, the store, radio, recommendations (online, DRM); the in-app player (the bar is drawn, play does nothing), the iTunes library database.  Content areas say so.

Verified on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): builds, starts, draws the first-run page and the window; compared with the original's screenshot and frame by eye (not pixel by pixel).  Not done: icons (ours are not drawn yet), preference keys of the original, other languages, keyboard navigation of the sidebar.

CI: `.github/workflows/music.yml` is build-only and waits for a hosted macOS runner; build and run were done on the Mac VM.
