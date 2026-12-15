# Stickies

Our `/System/Applications/Stickies.app` (`com.apple.Stickies`, version 10.3): notes on the desktop, written from what the program of macOS 26.7.2 shows and stores.

* **Notes**: a borderless window with a 12 point spine (close box, zoom box, collapse box; only the front note shows them), six colours (Yellow, Blue, Green, Pink, Purple, Gray; the values are the ones of the original's saved state), rich text, Float on Top, Translucent, collapse (to the spine) and zoom.
* **Files**: `~/Library/Containers/com.apple.Stickies/Data/Library/Stickies/<UUID>.rtfd` for each note and `.SavedStickiesState` (an array with `Frame`, `ExpandedSize`, `ExpandFrameY`, `Floating`, `Translucent`, `StickyColor`, `SpineColor`, `ControlColor`, `HighlightColor`, `SpellCheckingTypes`, `UUID`, `ZOrder`, back to front) as the original writes them; the original opens ours and the reverse.  `STICKIES_DIR` puts them elsewhere (tests).
* **Menus**: the same titles, order, shortcuts and submenus as the original (`test/menu-reference.txt` is its menu tree read with the accessibility API; `test/scenario.js` drives both programs and prints what the accessibility API says).
* **Make Sticky** service, close alert ("If you don't save this note, its contents will be lost.": Save…, Delete Note, Cancel), Import / Export Text, Print, Arrange By.

    sh build.sh OUTDIR                      # macOS
    Stickies --selftest                     # CI: the files and keys

Compared with the original on the Mac VM (macOS 26.7.2, 2026-12-15): the two notes of its first run, same files, same screen: 6 of 130200 pixels differ (a corner); the menu tree: equal but `Add Link...` (AppKit turns the three dots into an ellipsis here); the scenario (new note under the front one, 300 x 200, collapse to 12 points, zoom, the close alert 260 x 302): equal except that a title with a typed line break differs and the zoom's first press of the original did not register in the run.

Not done: the About panel text, the Help book, Arrange By details (the original's exact layout), Export All to Notes (it runs an AppleScript for Notes), the services of other programs into Stickies beyond Make Sticky, the dock menu, translucent look not compared, other languages (no `.lproj`).
On pearOS (the Mac-built binary on the FreeBSD VM, 2026-12-15): it starts, draws the note and its menu bar, saves the files; with spell checking on it died in `LanguageIdentifier.c` (a data file of the system is missing there): `SN_NO_SPELL=1` turns the checks off.  A build on FreeBSD (no Mac) is not written: it needs AppKit declarations for the open header tree.
