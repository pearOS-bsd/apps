# PowerChime

Our `/System/Library/CoreServices/PowerChime.app` (`com.apple.PowerChime`, `LSUIElement`): the sound when the charger is connected.

    sh build.sh OUTDIR
    PC_LOG=1 OUTDIR/PowerChime.app/Contents/MacOS/PowerChime
    PowerChime --simulate "Battery Power,AC Power"      # test aid: feeds those states to the same handler

What is known comes from the Mac's binary (strings) and from runs on a Mac VM without battery, see the header of `src/main.m`.  Done: the notify key `com.apple.system.powersources.source` (`d/darwin/powerd` keeps it on pearOS), the providing power source through IOKit, attach detection, `ChimeOnAllHardware` / `ChimeOnNoHardware` of `com.apple.PowerChime`, `connect_power.aif` from the system app's Resources (never copied), a user-activity assertion so the display wakes.  Not done: the battery HUD (BatteryUIKit `BatteryWindow`; never seen), the debounce, dark wake rules.

Checked on the Mac VM (2026-12-18): with `--simulate` a chime is attempted on Battery to AC only and only with an InternalBattery or `ChimeOnAllHardware`; `ChimeOnNoHardware` false disables it; a post of the key by root reaches the process (a post by a normal user does not: notifyd refuses `com.apple.system.*` keys from non-root); the sound loads but `-[NSSound play]` returns NO on the VM (no audio device), so playing was not heard.  Not run on pearOS.  The launchd job `launchd/com.apple.powerchime.plist` runs it from login (d's launchd has no notify events).
