#!/bin/sh
# shot.sh "Audio MIDI Setup"|PATH.app OUT.png : starts the program with no saved window, takes the screen, quits it.  macOS.
N="Audio MIDI Setup"; ID=com.apple.audio.AudioMIDISetup
pkill -x "$N"; sleep 1; rm -rf "$HOME/Library/Saved Application State/$ID.savedState"; defaults delete $ID 2>/dev/null; killall cfprefsd; sleep 1
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
sleep 8; pkill UserNotificationCenter; screencapture -x "$2"; pkill -x "$N"
