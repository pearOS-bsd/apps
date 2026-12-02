#!/bin/bash
# run-all.sh [-k] [-n] [01 02 ...]: the end-to-end tests of the Cocoa Finder on a pearOS VM (see README.md).
#   -k  keep the fixture at the end (do not put the original ~/Desktop files back)
#   -n  no lock (otherwise: flock /tmp/glvm.lock, shared with the other agents that use the VM)
# prints PASS / FAIL per scenario; screenshots and checks go to $E2E_OUT (default test/e2e/out/<time>/)
cd "$(dirname "$0")"; KEEP=0; LOCK=1
while [ "${1#-}" != "$1" ]; do case $1 in -k) KEEP=1;; -n) LOCK=0;; esac; shift; done
if [ $LOCK = 1 ] && [ -z "$E2E_LOCKED" ]; then E2E_LOCKED=1 exec flock -w 900 /tmp/glvm.lock "$0" -n $([ $KEEP = 1 ] && echo -k) "$@"; fi
. ./lib.sh; . ./scenarios.sh
ensure_ssh || { echo "no ssh to the VM (port $E2E_SSHPORT)"; exit 2; }
# the first ten minutes (the wait is 12) after a boot the guest copies its reports ("GPU report.txt", "Hardware report.txt", ... from /etc/rc.d/macdesktop) onto every Desktop every 5 s: they would take slots of the desktop fixture
up=$(g 'echo $(( $(date +%s) - $(sysctl -n kern.boottime | sed "s/.*sec = \([0-9]*\),.*/\1/") ))'); [ -n "$up" ] && [ "$up" -lt 720 ] 2>/dev/null && { echo "VM up $up s: waiting for the guest's report copying to stop"; sleep $((720 - up)); }
g "pkill -x NotificationCenter" || true   # the widgets of the Notification Center move around and cover the icon column
mkdir -p ~/.pear/tmp; scp -q $SSHK -P "$E2E_SSHPORT" root@localhost:/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder "$E2E_FINDER" 2>/dev/null
ALL="01 02 03 04 05 06 07 08 09 12 13 11 15 16 10 14"; SEL="${*:-$ALL}"
NAMES="01 desktop shows files and menu bar|02 selection: click, rubber band, cmd-click|03 double click opens folder window / application|04 New Folder and rename|05 duplicate, trash, empty trash|06 toolbar view buttons|07 sidebar, back/forward, enclosing folder|08 path bar, status bar, icon size|09 search field|10 Get Info|11 context menus (popups)|12 drag and drop between windows and desktop|13 close windows, Dock tile|14 stability|15 menus of the menu bar|16 menu bar menus: content, actions, escape, repeated openings, help, context menu"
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
	echo "$r  s$n  $name  ($((CHECKS_TOTAL - CHECKS_FAILED))/$CHECKS_TOTAL checks)" | tee -a "$E2E_OUT/results.txt"
	grep -A99 "== s$n " "$E2E_OUT/checks.txt" | grep FAIL | sed 's/^ */      /'
done
P_END=$(finder_pid); echo "Finder pid at end: $P_END"
[ "$P_END" = "$P_START" ] || echo "NOTE: the Finder was restarted during the run"
if [ $KEEP = 0 ]; then gs <<'EOF3'
S=/Users/alex/.e2e-stash; cd /Users/alex/Desktop; rm -rf ./* ./.[!.]* 2>/dev/null; mv $S/desk/* $S/desk/.[!.]* . 2>/dev/null; chown -R alex:wheel /Users/alex/Desktop
EOF3
fi
echo "passed $NPASS, failed $NFAIL   (details: $E2E_OUT/checks.txt, screenshots in $E2E_OUT)"
[ $NFAIL = 0 ]
