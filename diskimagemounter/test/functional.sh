#!/bin/sh
# functional.sh APP.app: makes a disk image with one file, opens it with the program, checks it got mounted, then ejects it.  macOS.
set -e
D=$(mktemp -d); mkdir "$D/x"; echo hi > "$D/x/f.txt"; hdiutil create -quiet -srcfolder "$D/x" -volname PearMount "$D/t.dmg"
open -a "$1" "$D/t.dmg"; sleep 6
if [ -f /Volumes/PearMount/f.txt ]; then echo "mounted: $(cat /Volumes/PearMount/f.txt)"; else echo "NOT mounted"; fi
hdiutil detach -quiet /Volumes/PearMount || true; rm -rf "$D"
