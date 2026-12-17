# Clock

Clock (`com.apple.clock`, 1.1 / 62; the Mac Clock app of macOS 26) as a program on the Mac's AppKit: dark window 1024 x 698 at 128,31 with the tab bar (World Clock, Alarms, Stopwatch, Timers) and the Add button in the title bar.  World Clock: a map frame with meridians and the day/night curve (our own drawing, no continents), analog faces (black, white numerals, orange second hand) with the city's time and offset; Add takes a time zone identifier.  Alarms: list with a switch, stored in the preferences (`alarms`; the original's store was not read), no alerts yet.  Stopwatch: start/stop, lap, reset.  Timers: hours-minutes-seconds field, countdown, beep at the end.

    sh build.sh OUTDIR     # macOS

Compared with the original on the Mac VM (vGPU VM, 2026-12-17): window frame and screenshot side by side; built and run there. Differences are listed below.

CI: the build-only workflow waits for a hosted macOS runner.

Compared (2026-12-17): window frame 128,31,1024,698 against Apple's 128,30,1024,699; tab bar, Stopwatch (the count runs, Lap/Stop buttons), Timers (hr/min/sec, Radial popup, Cancel/Start) and the Alarms empty state ("No Alarms" with the alarm icon) side by side.  Differences: no continents or city marker on the map (artwork not in the repository), no sunrise/sunset lines, small steppers under the Timers digits, no alarm editing sheet, the Timer popup has only the default entry.
