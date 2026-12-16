#!/bin/sh
# shot.sh "APP" OUT.png [X Y]: quits Digital Color Meter, puts the pointer at X Y (default 900 150), starts APP (the original: "Digital Color Meter"; ours: a path to the .app), takes the picture of the screen.  macOS.
pkill -x "Digital Color Meter"; sleep 1; defaults delete com.apple.DigitalColorMeter 2>/dev/null; defaults -currentHost delete com.apple.DigitalColorMeter2 2>/dev/null; killall cfprefsd; sleep 1
H="$(cd "$(dirname "$0")" && pwd)"; [ -x /tmp/dcm-mouse ] || clang -o /tmp/dcm-mouse "$H/mouse.c" -framework ApplicationServices
/tmp/dcm-mouse "${3:-900}" "${4:-150}"
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
# an ad hoc signed build asks for screen recording at its first start (the lab Mac): allow it
(sleep 4; for i in 1 2 3; do osascript -e 'tell application "System Events" to tell process "UserNotificationCenter" to click button "Allow" of window 1' >/dev/null 2>&1 && break; sleep 2; done) &
sleep 9; /tmp/dcm-mouse "${3:-900}" "${4:-150}"; sleep 2; screencapture -x "$2"; pkill -x "Digital Color Meter"
