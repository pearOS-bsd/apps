#!/bin/sh
# shot.sh "Voice Memos"|PATH.app OUT.png: starts the program, takes the picture of the screen, quits it.  macOS.
pkill -x "Voice Memos"; sleep 1
case "$1" in /*) open -n "$1" ;; *) open -a "$1" ;; esac
sleep 8; screencapture -x "$2"; pkill -x "Voice Memos"
