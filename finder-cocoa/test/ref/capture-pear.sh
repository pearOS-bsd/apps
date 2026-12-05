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
# aid "COMMAND": one line for the Finder's test aid /tmp/finder-do (FCBrowser.m)
aid() { [ -n "$1" ] || return 0; g "printf '$1\\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; }
# FINDER_BIN=/path/to/Finder: the Cocoa Finder built by build-bsd.sh is put into the guest first (E2E_MINE: vmboot.sh keeps it after a reboot)
FINDER_BIN=${FINDER_BIN:-}; [ -n "$FINDER_BIN" ] && export E2E_MINE=$FINDER_BIN
vm_ok || ensure_vm || { echo "VM not healthy"; exit 2; }
wait_boot_reports
g "pkill -x NotificationCenter" || true
fixture
# recover_ui first, in the Light appearance (its probe reads the title by OCR, which fails on a Dark window; a degraded window server is rebooted here, and a reboot loses everything done after the boot)
recover_ui || echo "recover_ui failed: the scene may be wrong"
if [ -n "$FINDER_BIN" ]; then
	F=/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
	if [ "$(md5sum < "$FINDER_BIN" | cut -d' ' -f1)" != "$(g "md5 -q $F")" ]; then
		scp -q $SSHK -P "$E2E_SSHPORT" "$FINDER_BIN" root@localhost:/tmp/Finder.cocoa
		g "rm -f $F; cp /tmp/Finder.cocoa $F; chmod 755 $F"; restart_finder "capture-pear: new Finder"; W 5
	fi
fi
# DYLD_BIN=/path/to/dyld (built by dyld/tools/sdk/build-dyld.sh with the version map past macOS 14.3): put into /usr/lib/dyld, then the Finder is restarted (a reboot of the VM, here or before, brings the ISO's dyld back: this is why it is done after recover_ui).
# Without it a Finder linked with SDK 26 stays in the classic look (docs/development/FINDER-PIXEL-DIFF.md item 4)
if [ -n "${DYLD_BIN:-}" ]; then
	scp -q $SSHK -P "$E2E_SSHPORT" "$DYLD_BIN" root@localhost:/tmp/dyld.new
	g 'test -f /tmp/dyld.orig-glass || cp /usr/lib/dyld /tmp/dyld.orig-glass; cp /tmp/dyld.new /usr/lib/dyld.tmp && chmod 755 /usr/lib/dyld.tmp && mv /usr/lib/dyld.tmp /usr/lib/dyld'
	restart_finder "capture-pear: new dyld"; W 5
fi
# NC_BIN=/path/to/NotificationCenter (built by apps/notificationcenter-cocoa/build-bsd.sh): the one that honours com.apple.WindowManager StandardHideWidgets (the Mac scene hides the widgets); /usr/libexec/pearos is
# read-only, so the app bundle is copied to a tmpfs and nullfs-mounted over it, then the running one is stopped (launchd starts the new one)
if [ -n "${NC_BIN:-}" ]; then
	NA=/usr/libexec/pearos/NotificationCenter.app
	if [ "$(md5sum < "$NC_BIN" | cut -d' ' -f1)" != "$(g "md5 -q $NA/Contents/MacOS/NotificationCenter")" ]; then
		scp -q $SSHK -P "$E2E_SSHPORT" "$NC_BIN" root@localhost:/tmp/NC.new
		g "mkdir -p /tmp/big/nc && rm -rf /tmp/big/nc/app && cp -R $NA /tmp/big/nc/app && cp /tmp/NC.new /tmp/big/nc/app/Contents/MacOS/NotificationCenter && mount -t nullfs /tmp/big/nc/app $NA; pkill -x NotificationCenter"
	fi
fi
# preferences go through cfprefsd (which keeps them in memory: a file written under it is not seen) by the Finder's test aid "pref": hidden widgets (Notification Center polls the key) and the Dark appearance of the
# the Mac scene is in the Dark SYSTEM appearance: not a preference here (AppleInterfaceStyle is not read), the Finder test aid "theme dark" sets the system theme (SLSSetAppearanceThemeLegacy, what Control Center does: windows, menus and the bar follow it), "dark" the application's
open_win /Users/alex 0; W 3
g "printf 'pref com.apple.WindowManager StandardHideWidgets bool 1\npref com.apple.WindowManager StageManagerHideWidgets bool 1\npref com.apple.finder ShowStatusBar bool 0\npref com.apple.finder ShowPathbar bool 0\npref -g AppleICUForce24HourTime bool 1\npref -g com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck bool 0\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; W 5
g 'strings /Users/alex/Library/Preferences/.GlobalPreferences.plist; mount | grep nullfs | tail -2; md5 -q /usr/libexec/pearos/NotificationCenter.app/Contents/MacOS/NotificationCenter' > "$OUT/.pear-work/prefs.txt" 2>&1
AP=${APPEARANCE:-dark}      # APPEARANCE=light|dark: the system appearance of the scene (the Mac side: capture-mac.sh APPEARANCE=...)
open_win /Users/alex 0; W 4; aid "theme $AP"; W 3; [ "$AP" = dark ] && aid dark; W 5; V key cmd+alt+w; W 2
g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'
fixture
# the guest's report copier (rc.d/macdesktop, every 5 s for 10 minutes after a start of that script, also one started by other work) puts "GPU report.txt" ... on the Desktop: clear them until none comes back
for _i in $(seq 1 100); do g 'cd /Users/alex/Desktop && rm -f *report.txt "WindowServer log.txt" "GL diagnosis.txt" "GL probe"*.txt'; sleep 7; g 'ls /Users/alex/Desktop | grep -qE "report|WindowServer log|GL "' || break; done
# the window folder of the Mac scene is called ftest (the title of the window shows it)
g 'D=/Users/alex/Documents; rm -rf $D/ftest; cp -R $D/e2e $D/ftest; chown -R alex:wheel $D/ftest'
# open_view MODE: icon 0, list 1, column 2, gallery 3.  The window must be OPENED at the Mac scene's frame (180,64 920x520; gallery 956x520): a frame set on a window that is already on the screen (the test aid
# "frame") leaves the sidebar and toolbar layers at their old places on pearOS (WindowServer layer positions of a resized window).  The Finder reads /tmp/finder-frame ("X Y W H", once) for the next window.
open_view() { local FW=920; [ "$1" = 3 ] && FW=956
	V key cmd+alt+w; W 2; g "printf '180 64 $FW 520' > /tmp/finder-frame; chmod 666 /tmp/finder-frame"; open_win /Users/alex/Documents/ftest "$1"; W 6
	V click 640 90; W 2      # an empty spot of the toolbar: the window becomes the key window (a window opened by the test aid is not; a selection is drawn grey in a window that is not key)
	aid "select Beta document.txt"; W 5; }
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
# the Apple menu, the Control Center panel and Spotlight (same clicks as capture-mac.sh)
if want 07-menu-apple; then V click 20 14; W 2; cap 07 menu-apple; V key Escape; W 1; fi
if want 08-controlcenter; then V click 1115 14; W 4; cap 08 controlcenter; V key Escape; W 2; V click 640 600; W 1; fi
if want 09-spotlight; then V key cmd+space; W 4; cap 09 spotlight; V key Escape; W 2; fi
if want 04-desktop-contextmenu; then V rclick 640 300; W 2; cap 04 desktop-contextmenu; V key Escape; W 1; fi
if want 05-getinfo; then open_view 0; aid "info Beta document.txt"; W 6; aid closewin; W 4; cap 05 getinfo; V key cmd+alt+w; fi
scp -q $SSHK -P "$E2E_SSHPORT" root@localhost:/tmp/Finder.log "$OUT/.pear-work/Finder.log" 2>/dev/null
echo "done: $OUT; compare with: python3 compare.py $OUT real pear"
