# Journal

Objective-C AppKit program for the original `com.apple.journal` 2.0 (49.120.2).  Built and run on macOS (the Mac VM is the build check);
`sh build.sh OUTDIR` makes `OUTDIR/Journal.app` (`APP_VERSION`, `APP_BUILD`, `APP_ID` override the Info.plist values).

Measured on the original (Mac VM with the vGPU, first run): window 918 x 699 at (181,30), a modal "Welcome to Journal" sheet (482 x 600)
with a Continue button, then the timeline: sidebar (Insights card, Places card, Journals list with "Journal" 0), toolbar (sidebar button,
"+", Search), content "Journal" with the empty state "No Entries / To add an entry, click the plus button.".  One Continue; no sign-in.
The original writes `LastShownOnboardingVersionDefaultsKey = (26, 7, 2)` to its preferences; we write the same key.

Not written: entries, the editor behind "+", search, Insights and Places contents, sync (the original's store and services were not
reachable).  Those controls are disabled, not faked.  The butterfly is our own drawing, not Apple's artwork.
Docs: `docs/development/apps/journal.md`.
