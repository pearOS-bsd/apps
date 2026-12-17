# Calendar

Our `Calendar.app` (`com.apple.iCal`, 16.0 / 3036.4.14): AppKit, one file, no daemon.  Window 935 x 598 as the original, toolbar (calendar list, notifications, +, Day / Week / Month / Year, search), big month title with previous / Today / next, Day, Week, Month and Year views, event editor, search, calendar list (hidden at first as in the original).  Events are iCalendar files, one per event, in `~/Library/Calendars/<UUID>.calendar/Events/` (`CAL_DIR` elsewhere); Import / Export read and write .ics.

    sh build.sh OUTDIR        # macOS
    Calendar --selftest       # CI: parser, RRULE, round trip, store

Verified on the Mac VM (macOS 26.7.2, x86_64, vGPU boot, 2026-12-17): builds with `sh build.sh OUT` (clang, no errors); `--selftest` passes; the app launches with `open -n` and draws its window. Compared with the original: same window size, toolbar order, month grid, weekend shading, today circle, menu titles.  Pictures: `~/.pear/pics/apps/calendar-*`.

Differences and what needs daemons (CalendarAgent, iCloud, alerts, inspector, quick-event popover, drag): docs/development/apps/calendar.md.

CI: the build-only workflow (`.github/workflows/calendar.yml`) waits for a hosted macOS runner; the build and comparison were done on the Mac VM.
