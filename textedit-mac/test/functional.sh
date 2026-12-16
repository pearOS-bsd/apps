#!/bin/sh
# functional.sh APP.app: opens a text file and an RTF file, types into the first, saves, and checks what is on disk and in the window title.  macOS.
set -e
D=$(mktemp -d); printf 'hello\n' > "$D/a.txt"; printf '{\\rtf1\\ansi Hello \\b bold\\b0}' > "$D/b.rtf"
pkill -x TextEdit || true; sleep 1; open -n -a "$1" "$D/a.txt" "$D/b.rtf"; sleep 8
T=$(osascript -e 'tell application "System Events" to tell process "TextEdit" to get name of every window'); echo "windows: $T"
osascript -e 'tell application "System Events" to tell process "TextEdit" to set frontmost to true' ; osascript -e 'tell application "System Events" to keystroke "x"'; sleep 1
osascript -e 'tell application "System Events" to keystroke "s" using command down'; sleep 2
echo "a.txt now: $(cat "$D/a.txt" | head -c 60)"; echo "b.rtf kind: $(file -b "$D/b.rtf")"
osascript -e 'tell application "System Events" to tell process "TextEdit" to get name of every window'
pkill -x TextEdit; rm -rf "$D"
