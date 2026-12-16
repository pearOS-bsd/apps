# Clock

Clock (`com.apple.clock`, 1.1 / 62; the Mac Clock app of macOS 26) as a program on the Mac's AppKit: dark window 1024 x 698 at 128,31 with the tab bar (World Clock, Alarms, Stopwatch, Timers) and the Add button in the title bar.  World Clock: a map frame with meridians and the day/night curve (our own drawing, no continents), analog faces (black, white numerals, orange second hand) with the city's time and offset; Add takes a time zone identifier.  Alarms: list with a switch, stored in the preferences (`alarms`; the original's store was not read), no alerts yet.  Stopwatch: start/stop, lap, reset.  Timers: hours-minutes-seconds field, countdown, beep at the end.

    sh build.sh OUTDIR     # macOS

Compared with the original on the Mac VM: the World Clock screen only (window frame, tab bar, map area and face cards by screenshot); the other three pages were not seen yet.  No sunrise/sunset lines, no alarm editing sheet, no sounds, no continents on the map (artwork not in the repository).

CI: the build-only workflow waits for a hosted macOS runner.
