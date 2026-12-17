#!/bin/sh
# shot.sh "Activity Monitor"|PATH.app OUT.png : starts the program with no saved window, takes the screen, quits it.  macOS.
pkill -x "Activity Monitor"; sleep 1; rm -rf "$HOME/Library/Saved Application State/com.apple.ActivityMonitor.savedState"; defaults delete com.apple.ActivityMonitor 2>/dev/null; killall cfprefsd; sleep 1
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
sleep 10; pkill UserNotificationCenter; screencapture -x "$2"; pkill -x "Activity Monitor"
