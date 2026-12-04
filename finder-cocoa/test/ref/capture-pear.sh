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
# FINDER_BIN=/path/to/Finder: the Cocoa Finder built by build-bsd.sh is put into the guest first (E2E_MINE: vmboot.sh keeps it after a reboot)
FINDER_BIN=${FINDER_BIN:-}; [ -n "$FINDER_BIN" ] && export E2E_MINE=$FINDER_BIN
vm_ok || ensure_vm || { echo "VM not healthy"; exit 2; }
wait_boot_reports
g "pkill -x NotificationCenter" || true
fixture
if [ -n "$FINDER_BIN" ]; then
	F=/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
	if [ "$(md5sum < "$FINDER_BIN" | cut -d' ' -f1)" != "$(g "md5 -q $F")" ]; then
		scp -q $SSHK -P "$E2E_SSHPORT" "$FINDER_BIN" root@localhost:/tmp/Finder.cocoa
		g "rm -f $F; cp /tmp/Finder.cocoa $F; chmod 755 $F"; restart_finder "capture-pear: new Finder"; W 5
	fi
fi
# NC_BIN=/path/to/NotificationCenter (built by apps/notificationcenter-cocoa/build-bsd.sh): the one that honours com.apple.WindowManager StandardHideWidgets (the Mac scene hides the widgets); /usr/libexec/pearos is
# read-only, so the app bundle is copied to a tmpfs and nullfs-mounted over it, then the running one is stopped (launchd starts the new one)
if [ -n "${NC_BIN:-}" ]; then
	NA=/usr/libexec/pearos/NotificationCenter.app
	if [ "$(md5sum < "$NC_BIN" | cut -d' ' -f1)" != "$(g "md5 -q $NA/Contents/MacOS/NotificationCenter")" ]; then
		scp -q $SSHK -P "$E2E_SSHPORT" "$NC_BIN" root@localhost:/tmp/NC.new
		g "mkdir -p /tmp/big/nc && rm -rf /tmp/big/nc/app && cp -R $NA /tmp/big/nc/app && cp /tmp/NC.new /tmp/big/nc/app/Contents/MacOS/NotificationCenter && mount -t nullfs /tmp/big/nc/app $NA"
	fi
fi
g 'P=/Users/alex/Library/Preferences/com.apple.WindowManager.plist; [ -f $P.orig ] || cp $P $P.orig; printf "%s\n" "<?xml version=\"1.0\" encoding=\"UTF-8\"?><plist version=\"1.0\"><dict><key>EnableStandardClickToShowDesktop</key><true/><key>StandardHideWidgets</key><true/><key>StageManagerHideWidgets</key><true/></dict></plist>" > $P; chown alex:wheel $P; pkill -x NotificationCenter' || true; sleep 8
recover_ui || echo "recover_ui failed: the scene may be wrong"
g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'
fixture
# the window folder of the Mac scene is called ftest (the title of the window shows it)
g 'D=/Users/alex/Documents; rm -rf $D/ftest; cp -R $D/e2e $D/ftest; chown -R alex:wheel $D/ftest'
open_view() { FW=920; [ "$1" = 3 ] && FW=956; # open_view MODE: icon 0, list 1, column 2, gallery 3; the window is put at the Mac scene's frame (180,64 920x520) by the Finder's test aid, "Beta document.txt" selected
	V key cmd+alt+w; W 2; open_win /Users/alex/Documents/ftest "$1"; W 3
	g "printf 'frame 180 64 $FW 520\nselect Beta document.txt\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; W 6; }
V click 640 300; W 2
# only= scenes: ONLY="02-window-icon 03-menu-file" captures just those (names without the tag)
want() { [ -z "$ONLY" ] && return 0; case " $ONLY " in *" $1 "*) return 0;; esac; return 1; }
cap() { want "$1-$2" || return 0; V shot "$OUT/$TAG-$1-$2.png"; echo "$TAG-$1-$2.png"; }
cap 01 desktop
for v in "icon 0 670 165" "list 1 600 228" "column 2 500 228" "flow 3 633 573"; do set -- $v; want 02-window-$1 || continue
	open_view "$2"; cap 02 window-$1; done
n=03; for t in "file 126" "edit 170" "view 217" "go 260"; do set -- $t; want $n-menu-$1 || continue
	V click "$2" 14; W 2; cap $n menu-$1; V key Escape; W 1; done
V key cmd+alt+w; W 1
if want 04-desktop-contextmenu; then V rclick 640 300; W 2; cap 04 desktop-contextmenu; V key Escape; W 1; fi
if want 05-getinfo; then open_view 0; V key cmd+i; W 4; cap 05 getinfo; V key cmd+alt+w; fi
echo "done: $OUT; compare with: python3 compare.py $OUT real pear"
