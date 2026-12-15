#!/bin/sh
# shot.sh "Calculator"|PATH.app OUT.png [TREE.txt]: starts the program, takes the picture of the screen, (prints the accessibility tree), quits it.  macOS.
pkill -x Calculator; sleep 1; defaults delete com.apple.calculator 2>/dev/null; killall cfprefsd; sleep 1
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
sleep 7; screencapture -x "$2"; [ -n "$3" ] && osascript -l JavaScript /tmp/calctree.js > "$3" 2>&1; pkill -x Calculator
