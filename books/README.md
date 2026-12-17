# Books

Our `/System/Applications/Books.app` (`com.apple.iBooksX`) as a program on the Mac's AppKit (Objective-C, one source file; the frame, sidebar, first-run page and menus are a JSON string at the top of `src/main.m`, produced from what the original shows on the Mac VM).

* **Window** 1024 x 698 as the original's: sidebar panel (Search, Home, Book Store; Library: All, Want to Read, Finished, Books, Audiobooks, PDFs, My Samples; My Collections; account row), the first-run sheet; the Books and PDFs entries list the files of the original's library folder and open them on double click.
* **Menus**: the titles of the original's menu bar, read with the accessibility API (items we do not implement are greyed).
* First run: `WelcomeShown` (preference) hides the first-run page; `--args -WelcomeShown YES` for tests.

    sh build.sh OUTDIR     # macOS
    Books --selftest

Needs services we do not have (stated, not faked): the Book Store, Reading Goals, iCloud library and audiobooks (online); reading (EPUB / PDF rendering) is not written.  Content areas say so.

Verified on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17): builds, starts, draws the first-run page and the window; compared with the original's screenshot and frame by eye (not pixel by pixel).  Not done: icons (ours are not drawn yet), preference keys of the original, other languages, keyboard navigation of the sidebar.

CI: `.github/workflows/books.yml` is build-only and waits for a hosted macOS runner; build and run were done on the Mac VM.

Note: `open` refuses to launch a bundle with the id `com.apple.iBooksX` from outside /System on the Mac VM (error -10664), so the run and the pictures used the same build with the id changed to `org.pearos.test.books` (PlistBuddy).  On the ISO the id would be launched by its path.
