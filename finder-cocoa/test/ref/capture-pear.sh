#!/bin/bash
# capture-pear.sh: the same scene as capture-mac.sh (docs/development/FINDER-MAC-TEST.md), photographed on the pearOS GPU test VM,
# for the pixel comparison with the real Finder (compare.py).  Output files: OUT/pear-NN-name.png (TAG pear), next to the
# real-NN-name.png that capture-mac.sh made.  Run it on a fresh, good boot of the VM (test/e2e/vmboot.sh), under the VM lock:
#
#   flock /tmp/glvm.lock sh capture-pear.sh [OUT]       OUT default ~/.pear/finder-reference
#
# The scene is the one of capture-mac.sh: ~/Desktop = the e2e fixture (Alpha Folder, Beta.txt, Delta.png, Epsilon.txt, Gamma.csv),
# window folder ~/Documents/ftest (Alpha.txt, "Beta document.txt", Gamma.csv, a long name, pic.png, Folder1, Folder2), widgets hidden
# by killing NotificationCenter, window frame 920x520 at (180,64) = what the Finder opens first, "Beta document.txt" selected.
HERE=$(cd "$(dirname "$0")" && pwd); E2E_DIR=$HERE/../e2e
OUT=${1:-$HOME/.pear/finder-reference}; TAG=pear; mkdir -p "$OUT"
E2E_OUT=$OUT/.pear-work; export E2E_OUT; mkdir -p "$E2E_OUT"
. "$E2E_DIR/lib.sh"
ensure_ssh || { echo "no ssh to the VM"; exit 2; }
wait_boot_reports
g "pkill -x NotificationCenter" || true
fixture
# the window folder of the Mac scene is called ftest (the title of the window shows it)
g 'D=/Users/alex/Documents; rm -rf $D/ftest; cp -R $D/e2e $D/ftest; chown -R alex:wheel $D/ftest'
cap() { V shot "$OUT/$TAG-$1-$2.png"; echo "$TAG-$1-$2.png"; }
open_view() { # open_view MODE CLICK_X CLICK_Y: icon 0, list 1, column 2, gallery 3
	V key cmd+alt+w; W 2; open_win /Users/alex/Documents/ftest "$1"; W 5; V click "$2" "$3"; W 2; }
V click 640 300; W 2
cap 01 desktop
for v in "icon 0 670 165" "list 1 600 228" "column 2 500 228" "flow 3 633 573"; do set -- $v
	open_view "$2" "$3" "$4"; cap 02 window-$1; done
n=03; for t in "file 126" "edit 170" "view 217" "go 260"; do set -- $t
	V click "$2" 14; W 2; cap $n menu-$1; V key Escape; W 1; done
V key cmd+alt+w; W 1; V rclick 640 300; W 2; cap 04 desktop-contextmenu; V key Escape; W 1
open_view 0 670 165; V key cmd+i; W 4; cap 05 getinfo; V key cmd+alt+w
echo "done: $OUT; compare with: python3 compare.py $OUT real pear"
