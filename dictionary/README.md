# Dictionary

Dictionary (`com.apple.Dictionary`, 2.3.0 / 294) as a program on the Mac's AppKit and DictionaryServices: search field, back / forward and A / A text size buttons in the toolbar, the source bar (All, Dictionary, Thesaurus, Apple, Wikipedia) and the page.  The dictionaries are not ours and not in the repository: they are read at run time from the system's with `DCSCopyAvailableDictionaries` and `DCSCopyTextDefinition` (plain text, no HTML pages), and the source bar filters them by name.

    sh build.sh OUTDIR ; sh test/shot.sh "Dictionary"|PATH out.png     # macOS

Compared with the original on the Mac VM (2026-12-16): same window position and size, same toolbar order, same source bar and start page text ("Type a word to look up in…" / "New Oxford American Dictionary").  Differences: definitions are shown as plain text, not the dictionaries' styled HTML pages (no WebKit view); the source buttons' look; no Settings window, no pronunciation, no hyperlinks inside definitions, no history menu.  On pearOS the DictionaryServices calls need the system's `DictionaryServices` and its data (not available in the lab stack).

CI: the build-only workflow (`.github/workflows/dictionary.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
