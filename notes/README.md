# Notes

Our `Notes.app` (`com.apple.Notes`, 4.13 / 3146.141.6): AppKit, one file, links libsqlite3, no daemon.  Window 1000 x 660, folders 228 | list 280 | note 491, toolbar as the original, notes grouped by date, rich text editor, Recently Deleted, import RTF / text / HTML, export RTF.  Database: legacy NotesV7.storedata layout (ZACCOUNT, ZFOLDER, ZNOTE, ZNOTEBODY with HTML) in `~/Library/Containers/com.apple.Notes/Data/Library/Notes/` (`NOTES_DB` elsewhere).

    sh build.sh OUTDIR        # macOS
    Notes --selftest          # CI: store, HTML round trip

Verified on the Mac VM (macOS 26.7.2, x86_64, vGPU boot, 2026-12-17): builds with `sh build.sh OUT` (clang, no errors); `--selftest` passes; the app launches with `open -n` and draws its window. Typed a note; it was stored with its title and snippet and the folder count updated.  Pictures: `~/.pear/pics/apps/notes-*`.

NOT written: the current NoteStore.sqlite (protobuf, CloudKit); Apple's Notes does not open our database: docs/development/apps/notes.md.

CI: the build-only workflow waits for a hosted macOS runner.
