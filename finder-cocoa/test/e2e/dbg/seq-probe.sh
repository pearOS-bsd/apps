#!/bin/bash
# seq-probe.sh: run-all.sh that saves wswins + a screenshot after every scenario (probe.txt, probe-sNN.png) to find the scenario after which windows break (glass/tabfix investigation).  Paths assume ~/.pear/glass/tabfix/apps; run with an absolute path.
# run-all.sh [-k] [-n] [01 02 ...]: the end-to-end tests of the Cocoa Finder on a pearOS VM (see README.md).
#   -k  keep the fixture at the end (do not put the original ~/Desktop files back)
#   -n  no lock (otherwise: flock /tmp/glvm.lock, shared with the other agents that use the VM)
# prints PASS / FAIL per scenario; screenshots and checks go to $E2E_OUT (default test/e2e/out/<time>/)
cd $HOME/.pear/glass/tabfix/apps/finder-cocoa/test/e2e; KEEP=0; LOCK=1
while [ "${1#-}" != "$1" ]; do case $1 in -k) KEEP=1;; -n) LOCK=0;; esac; shift; done
if [ $LOCK = 1 ] && [ -z "$E2E_LOCKED" ]; then E2E_LOCKED=1 exec flock -w 900 /tmp/glvm.lock "$0" -n $([ $KEEP = 1 ] && echo -k) "$@"; fi
. ./lib.sh; . ./scenarios.sh
ensure_ssh || { echo "no ssh to the VM (port $E2E_SSHPORT)"; exit 2; }
wait_boot_reports
g "touch /tmp/finder-debug; chmod 666 /tmp/finder-debug" || true
# the glass layout's coordinates (W_STAT_Y, the band, the slider) are those of the 920 x 520 window at 180,64 of the Mac capture: a Finder that opens its default window (920 x 436 at 180,96) fails s08 (3 of 7: the status bar
# is read 84 px below the window).  deploy-all.sh removes /tmp/finder-frame, merger4's runs had it from the pictures (shots.sh) that came before them.
[ "$E2E_LAYOUT" = glass ] && { g "printf '180 64 920 520' > /tmp/finder-frame; chmod 666 /tmp/finder-frame" || true; }   # the Finder logs clicks, drags and file opens to /tmp/Finder.log (FCDebug); the scenarios copy the tail into notes.txt
g "pkill -x NotificationCenter" || true   # the widgets of the Notification Center move around and cover the icon column
mkdir -p ~/.pear/tmp; scp -q $SSHK -P "$E2E_SSHPORT" root@localhost:/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder "$E2E_FINDER" 2>/dev/null
# 03 (opens Preview) and 12 (drag and drop) last: a started Preview leaves a window in the middle of the screen that takes no input on the VM (it cannot be closed, and killing it risks the window server), and a drag session that does not end leaves the Finder in its modal loop
# 14 (stability: no Finder death in dmesg, same process since the start) comes before 20 (Quick Look): a Finder that dies in 20 is that scenario's finding, not a stability failure of the scenarios before it
ALL="01 02 04 05 06 07 08 09 10 13 36 22 23 24 25 26 27 28 29 30 31 32 33 37 11 15 16 17 18 21 19 14 20 34 35 38 03 12"; SEL="${*:-$ALL}"
NAMES="39 Services menu of a running Finder: an application installed later shows up|38 gaps: text file icon is a white page, gallery inspector kind and dates as the Mac|36 window management (Window > Move and Resize, window drag, edge drag, minimize)|37 Services menu: pbs serves the list, the submenu follows the selection|34 selected sidebar row in Light and Dark|35 scroll pocket: content under the toolbar fades and blurs like the Mac|28 desktop: Use Stacks, open a stack, the desktop View Options|29 Group By in the column view|30 Connect to Server favorites|31 search token and saved search|32 Finder Settings panes|33 Get Info permissions table and ACL|21 popup menus open again and again (File, context), also after a Light/Dark switch|01 desktop shows files and menu bar|02 selection: click, rubber band, cmd-click|03 double click opens folder window / application|04 New Folder and rename|05 duplicate, trash, empty trash|06 toolbar view buttons|07 sidebar, back/forward, enclosing folder|08 path bar, status bar, icon size|09 search field|10 Get Info|11 context menus (popups)|12 drag and drop between windows and desktop|13 close windows, Dock tile|14 stability|15 menus of the menu bar|16 menu bar menus: content, actions, escape, repeated openings, help, context menu|17 click wallpaper to reveal desktop|18 desktop widgets: Edit Widgets, add, drag, remove|19 Dark/Light through the Control Center: window, menu, menu bar ink|20 Quick Look: Space opens the panel (text, folder, picture), arrows, Esc, Cmd-Y"
mkdir -p "$E2E_OUT"; echo "e2e output: $E2E_OUT"; : > "$E2E_OUT/results.txt"
# the Finder's desktop must be the test fixture; remember the original files
gs <<'EOF3'
S=/Users/alex/.e2e-stash; mkdir -p $S/desk
cd /Users/alex/Desktop; for f in * .[!.]*; do case "$f" in "*"|".[!.]*") continue;; Alpha\ Folder|Beta.txt|Delta.png|Epsilon.txt|Gamma.csv) continue;; esac; mv "$f" $S/desk/ 2>/dev/null; done
chown -R alex:wheel $S
EOF3
fixture
P_START=$(finder_pid); echo "Finder pid at start: $P_START" | tee -a "$E2E_OUT/notes.txt"; T_START=$(g 'date +%s')
NPASS=0; NFAIL=0
for n in $SEL; do
	fn=s$n; name=$(echo "$NAMES" | tr '|' '\n' | grep "^$n " | cut -d' ' -f2-)
	CHECKS_FAILED=0; CHECKS_TOTAL=0; echo "== s$n $name" >> "$E2E_OUT/checks.txt"
	ensure_finder 2>/dev/null; $fn > "$E2E_OUT/s$n.log" 2>&1
	if [ $CHECKS_FAILED = 0 ] && [ $CHECKS_TOTAL -gt 0 ]; then r=PASS; NPASS=$((NPASS + 1)); else r=FAIL; NFAIL=$((NFAIL + 1)); fi
	{ echo "== after s$n $(date +%T)"; g 'WS_SOCKET=/var/run/WindowServer.sock wswins | tee /tmp/wsw.txt | wc -l; sort -k2 -n -r /tmp/wsw.txt | head -1 | cut -c1-60; cat /tmp/wsw.txt'; g "pgrep -x Finder"; } >> "$E2E_OUT/probe.txt" 2>&1; V shot "$E2E_OUT/probe-s$n.png" >/dev/null 2>&1
	echo "$r  s$n  $name  ($((CHECKS_TOTAL - CHECKS_FAILED))/$CHECKS_TOTAL checks)" | tee -a "$E2E_OUT/results.txt"
	grep -A99 "== s$n " "$E2E_OUT/checks.txt" | grep FAIL | sed 's/^ */      /'
done
P_END=$(finder_pid); echo "Finder pid at end: $P_END"
[ "$P_END" = "$P_START" ] || echo "NOTE: the Finder was restarted during the run"
if [ $KEEP = 0 ]; then gs <<'EOF3'
S=/Users/alex/.e2e-stash; cd /Users/alex/Desktop; rm -rf ./* ./.[!.]* 2>/dev/null; mv $S/desk/* $S/desk/.[!.]* . 2>/dev/null; chown -R alex:wheel /Users/alex/Desktop
EOF3
fi
wmpref 1 || true       # the default of the Mac again (Always) after the run
echo "passed $NPASS, failed $NFAIL   (details: $E2E_OUT/checks.txt, screenshots in $E2E_OUT)"
[ $NFAIL = 0 ]
