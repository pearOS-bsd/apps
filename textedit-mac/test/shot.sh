#!/bin/sh
# shot.sh "TextEdit"|PATH.app OUT.png: starts the program with no saved state, opens a new document, takes the picture of the screen, quits it.  macOS.
pkill -x TextEdit; sleep 1; rm -rf "$HOME/Library/Saved Application State/com.apple.TextEdit.savedState"; defaults delete com.apple.TextEdit 2>/dev/null; killall cfprefsd; sleep 1
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
sleep 7; osascript -e 'tell application "System Events" to tell process "TextEdit" to if (count of windows) is 0 then keystroke "n" using command down'; sleep 3; screencapture -x "$2"; pkill -x TextEdit
