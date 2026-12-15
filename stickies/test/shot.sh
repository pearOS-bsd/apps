#!/bin/sh
# shot.sh APP_EXEC STATE_DIR OUT.png [env]: starts Stickies (Apple's, or ours with STICKIES_DIR) over a copy of the notes, takes the picture of the screen, quits it.  macOS.
pkill -x Stickies; sleep 1
if [ "$4" = ours ]; then STICKIES_DIR="$2" "$1" >/dev/null 2>&1 & else open -a "$1"; fi
sleep 8; screencapture -x "$3"; pkill -x Stickies
