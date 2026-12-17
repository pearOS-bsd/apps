# News

Our `/System/Applications/News.app` (`com.apple.news 11.5`) as a program on the Mac's AppKit (Objective-C, one source file; the frame, sidebar, first-run page and menus are a JSON string at the top of `src/main.m`, produced from what the original shows on the Mac VM).

* **Window** 900 x 670 as the original's: the first-run page ("Welcome to News", Continue), then the window with a sidebar (Search, Today, Following: placeholders, the original's sidebar was hidden behind its first-run page when measured).
* **Menus**: the titles of the original's menu bar, read with the accessibility API (items we do not implement are greyed).
* First run: `WelcomeShown` (preference) hides the first-run page; `--args -WelcomeShown YES` for tests.

    sh build.sh OUTDIR     # macOS
    News --selftest

Needs services we do not have (stated, not faked): all stories, channels, topics and subscriptions (Apple News service, online).  Content areas say so.

Verified on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): builds, starts, draws the first-run page and the window; compared with the original's screenshot and frame by eye (not pixel by pixel).  Not done: icons (ours are not drawn yet), preference keys of the original, other languages, keyboard navigation of the sidebar.

CI: `.github/workflows/news.yml` is build-only and waits for a hosted macOS runner; build and run were done on the Mac VM.
