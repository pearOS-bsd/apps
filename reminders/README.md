# Reminders

Our `Reminders.app` (`com.apple.reminders`, 7.0 / 3976.11): AppKit, one file, no daemon.  Window 768 x 692, 368 pt sidebar with the Today / Scheduled / All / Completed tiles, My Lists with counts, list header in the list colour, rows with circle, in-place title, notes / due line, New Reminder, search.  Reminders are iCalendar VTODO files in `~/Library/Reminders/<UUID>.list/` (`REM_DIR` elsewhere).

    sh build.sh OUTDIR        # macOS
    Reminders --selftest      # CI: VTODO parser, round trip, store

Verified on the Mac VM (macOS 26.7.2, x86_64, vGPU boot, 2026-12-17): builds with `sh build.sh OUT` (clang, no errors); `--selftest` passes; the app launches with `open -n` and draws its window. Created a reminder by typing; the file appeared.  Pictures: `~/.pear/pics/apps/reminders-*`.

Not the original's store (remindd, CoreData, iCloud) and not done: sections, groups, subtasks, smart lists, info popover, iCloud card: docs/development/apps/reminders.md.

CI: the build-only workflow waits for a hosted macOS runner.
