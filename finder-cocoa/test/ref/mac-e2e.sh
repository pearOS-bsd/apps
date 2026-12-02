#!/bin/bash
# mac-e2e.sh: the end-to-end scenarios of test/e2e/scenarios.sh (s01-s15), run against the Finder that is running on the Mac VM
# (the Cocoa Finder once `finder-switch.sh ours` ran, or the real Finder with `real`, where the test aid /tmp/finder-open does not exist
# and the window is opened by AppleScript).  Input: cgev (CGEvent) over ssh; output: screencapture + tesseract (test/e2e/imgtool.py) and the
# Mac's file system.  Usage:  bash mac-e2e.sh [OUTDIR] [TAG] [s01 s02 ...]     PASS / FAIL per scenario in OUTDIR/results.txt
HERE=$(cd "$(dirname "$0")" && pwd); IT="python3 -I $HERE/../e2e/imgtool.py"
OUT=${1:-$HOME/.pear/finder-e2e-mac/$(date +%Y%m%d-%H%M%S)}; TAG=${2:-cocoa}; shift 2 2>/dev/null; WANT="${*:-s01 s02 s03 s04 s05 s06 s07 s08 s09 s10 s11 s12 s13 s14 s15}"
mkdir -p "$OUT"; : > "$OUT/results.txt"; : > "$OUT/checks.txt"; : > "$OUT/notes.txt"
SSHO="-p ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=20"
g() { ssh $SSHO alex@localhost "$@"; }
V() { if [ "$1" = type ]; then g "~/ref/cgev type '$2'"; else g "~/ref/cgev $*"; fi; }
W() { sleep "$1"; }
shot() { g "screencapture -x /tmp/e2e-shot.png" && scp -q -P ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR alex@localhost:/tmp/e2e-shot.png "$OUT/${1:-cur}.png"; }
cur() { shot cur; }
has() { local a; a=$(printf '%s' "$1" | tr -d ' \n'); printf '%s' "$2" | tr -d ' \n' | grep -qiF -- "$a"; }
ocr() { $IT ocr "$OUT/${1}.png" $2 $3 $4 $5; }
FAILED=0
ck() { local d=$1 r; shift; if [ "$1" = until_ ]; then "$@" >/dev/null 2>&1; else eval "$@" >/dev/null 2>&1; fi; r=$?; if [ $r -eq 0 ]; then echo "    ok   $d" >> "$OUT/checks.txt"; else echo "    FAIL $d" | tee -a "$OUT/checks.txt" >&2; FAILED=$((FAILED + 1)); fi; }
# poll COND for up to N seconds (default 12)
until_() { local t=${2:-12}; while [ $t -gt 0 ]; do eval "$1" >/dev/null 2>&1 && return 0; sleep 1; t=$((t - 1)); done; return 1; }
finder_pid() { g 'pgrep -x Finder | head -1'; }
fixture() { sh "$HERE/capture-mac.sh" --fixture; g 'rm -rf ~/.Trash/* ~/.Trash/.[!.]* 2>/dev/null; rm -f /tmp/finder-crash.txt'; }
close_all() { V key cmd+alt+w; W 1; V click 640 400; W 1; }
# the desktop's icon column: slot N centre
SX=1214; sy() { echo $((70 + 112 * $1)); }
pills() { python3 -I - "$1" <<'PY'
import sys
import numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
o = ""
for n in range(5):
    y = 104 + 112 * n; r = a[y:y + 26, 1150:1280]
    c = int(((r[..., 2] > 195) & (r[..., 0] < 60) & (r[..., 1] > 70) & (r[..., 1] < 140)).sum())
    o += "1" if c > 200 else "0"
print(o)
PY
}
PILLS() { cur; [ "$(pills "$OUT/cur.png")" = "$1" ]; }
# window: open ~/Documents/ftest in a view (0 icons 1 list 2 columns 3 gallery); the Cocoa Finder has the test aid, the real Finder AppleScript
openwin() { close_all
	if [ "$TAG" = real ]; then V=("icon view" "list view" "column view" "flow view"); g "osascript -e 'tell application \"Finder\" to make new Finder window to (POSIX file \"/Users/alex/Documents/ftest\" as alias)' -e 'tell application \"Finder\" to set bounds of front window to {180, 64, 1100, 584}' -e 'tell application \"Finder\" to set current view of front window to ${V[${2:-0}]}'" >/dev/null
	else g "printf '${1:-/Users/alex/Documents/ftest}\\n${2:-0}' > /tmp/finder-open.tmp; mv /tmp/finder-open.tmp /tmp/finder-open"; fi; W 5; }
# toolbar of the first window at (180,64): back 577, forward 612, icons 668, list 703, columns 739, gallery 776 (y 90); search 975; sidebar x 260: Desktop 245, Documents 277
TB=90

reset() { close_all; fixture; W 4; V click 640 400; W 2; }

s01() { reset; shot s01-desktop
	bar=$(ocr s01-desktop 0 0 420 30); echo "menubar: $bar" >> "$OUT/notes.txt"
	for m in Finder File Edit View Go Window Help; do ck "menu bar has '$m'" has "$m" "'$bar'"; done
	grid=$(ocr s01-desktop 1130 40 150 560); echo "grid: $grid" >> "$OUT/notes.txt"
	for f in "Alpha Folder" Beta.txt Delta.png Epsilon.txt Gamma.csv; do ck "desktop shows '$f'" has "'$f'" "'$grid'"; done
	g 'echo z > ~/Desktop/Zeta.txt'; ck "a new file shows up on the desktop by itself" until_ "cur; has Zeta \"\$(ocr cur 1130 40 150 700)\"" 20
	shot s01-live; g 'rm -f ~/Desktop/Zeta.txt'; W 3; }
s02() { reset
	ck "click selects the first icon only" until_ "V click $SX $(sy 0); PILLS 10000"; shot s02-click
	ck "click on another icon moves the selection" until_ "V click $SX $(sy 1); PILLS 01000"
	ck "click on empty desktop deselects" until_ "V click 600 450; PILLS 00000"
	ck "rubber band over three icons selects them" until_ "V drag 1140 40 1275 330; PILLS 11100"; shot s02-band
	V click 600 450; W 1; V click $SX $(sy 3); ck "cmd-click adds to the selection" until_ "V cmdclick $SX $(sy 4); PILLS 00011"
	V click 640 600; ck "Cmd-A selects every icon" until_ "V key cmd+a; PILLS 11111"; shot s02-all; V click 600 450; W 1; }
s03() { reset; P0=$(finder_pid); V dclick $SX $(sy 0); W 5; shot s03-folder
	ck "double click on a folder opens a window titled 'Alpha Folder'" has "'Alpha Folder'" "\"\$(ocr s03-folder 270 74 300 30)\""
	ck "the window lists inside.txt" has inside.txt "\"\$(ocr s03-folder 380 120 700 300)\""
	close_all; g 'pkill -x TextEdit'; V dclick $SX $(sy 1); W 10; shot s03-textfile
	ck "double click on Beta.txt starts TextEdit" "[ -n \"\$(g 'pgrep -x TextEdit')\" ]"; g 'pkill -x TextEdit'; W 2
	V dclick $SX $(sy 2); W 10; shot s03-png; ck "double click on Delta.png starts Preview" "[ -n \"\$(g 'pgrep -x Preview')\" ]"; g 'pkill -x Preview'
	ck "the Finder survived" "[ \"\$(finder_pid)\" = \"$P0\" ]"; V click 600 450; W 1; }
s04() { reset; g 'rm -rf ~/Desktop/untitled\ folder* ~/Desktop/Named*'; V click 600 450; V key cmd+shift+n; W 3; shot s04-newfolder
	ck "Cmd-Shift-N creates 'untitled folder' on disk" until_ "g 'test -d ~/Desktop/\"untitled folder\"'" 15
	W 3; V type "Named One"; W 1; V key return; W 3; shot s04-renamed
	ck "typing a name and Return renames it on disk" until_ "g 'test -d ~/Desktop/\"Named One\"'" 10
	ck "the old name is gone" "! g 'test -e ~/Desktop/\"untitled folder\"'"
	V click 600 450; W 1; V click $SX $(sy 0); W 1; V key return; W 2; V type "Alpha Renamed"; V key return; W 3
	ck "Return on a selected icon renames it" until_ "g 'test -d ~/Desktop/\"Alpha Renamed\"'" 10
	g 'mv ~/Desktop/"Alpha Renamed" ~/Desktop/"Alpha Folder"; rm -rf ~/Desktop/"Named One"'; V click 600 450; W 1; }
s05() { reset; V click $SX $(sy 1); W 1; V key cmd+d; W 3; shot s05-dup
	ck "Cmd-D duplicates Beta.txt as 'Beta copy.txt'" until_ "g 'test -f ~/Desktop/\"Beta copy.txt\"'" 10
	V click 600 450; W 1; V click $SX $(sy 1); W 1; V key cmd+delete; W 3
	ck "Beta.txt is in ~/.Trash" until_ "g 'test -e ~/.Trash/Beta.txt'" 10; ck "Beta.txt left the desktop" "! g 'test -e ~/Desktop/Beta.txt'"
	V key cmd+shift+delete; W 3; shot s05-empty-confirm; V key return; W 4
	ck "Empty Trash empties ~/.Trash" "[ -z \"\$(g 'ls -A ~/.Trash')\" ]"; ck "the Finder is still running" "[ -n \"\$(finder_pid)\" ]"; V click 600 450; W 1; }
s06() { reset; openwin /Users/alex/Documents/ftest 0; shot s06-icons
	ck "icon view lists Alpha" has Alpha "\"\$(ocr s06-icons 380 100 700 300)\""
	V click 703 $TB; W 3; shot s06-list; b=$(ocr s06-list 380 120 720 260); echo "list: $b" >> "$OUT/notes.txt"
	ck "list view has the column headers 'Name' and 'Kind'" "has Kind '$b' && has Name '$b'"; ck "list view shows all 7 rows" "has Gamma '$b' && has pic '$b'"
	V click 739 $TB; W 3; shot s06-columns; ck "column view differs from the list view" "[ \$(python3 -I $HERE/../e2e/imgtool.py diff $OUT/s06-list.png $OUT/s06-columns.png 380 120 700 400 | tr -d .) -gt 300 ]"
	V click 776 $TB; W 3; shot s06-gallery; ck "gallery view differs from the column view" "[ \$(python3 -I $HERE/../e2e/imgtool.py diff $OUT/s06-gallery.png $OUT/s06-columns.png 380 120 700 400 | tr -d .) -gt 300 ]"
	V click 668 $TB; W 3; shot s06-icons2; ck "icon button brings the icon view back" "[ \$(python3 -I $HERE/../e2e/imgtool.py diff $OUT/s06-icons2.png $OUT/s06-icons.png 380 120 700 300 | tr -d .) -lt 300 ]"; }
s07() { reset; openwin /Users/alex/Documents/ftest 0
	cur; ck "the window is titled ftest" has ftest "\"\$(ocr cur 270 74 200 30)\""
	V click 260 245; W 3; shot s07-desktop; ck "sidebar click on Desktop shows 'Alpha Folder'" has "'Alpha Folder'" "\"\$(ocr s07-desktop 380 100 700 300)\""
	V click 577 $TB; W 3; shot s07-back; ck "Back returns to ftest" has Alpha "\"\$(ocr s07-back 380 100 700 300)\""
	V click 612 $TB; W 3; shot s07-forward; ck "Forward goes to Desktop again" has "'Alpha Folder'" "\"\$(ocr s07-forward 380 100 700 300)\""
	V click 700 450; V key cmd+up; W 3; shot s07-up; ck "Cmd-Up opens the enclosing folder (alex: lists bisect, Library)" has bisect "\"\$(ocr s07-up 380 100 700 300)\""
	V click 262 277; W 3; shot s07-documents; ck "sidebar click on Documents lists ftest" has ftest "\"\$(ocr s07-documents 380 100 700 400)\""; }
s08() { reset; openwin /Users/alex/Documents/ftest 0; shot s08-before; ck "the status bar shows '7 items'" has "'7 items'" "\"\$(ocr s08-before 560 552 360 30)\""
	V click 800 400; V key cmd+alt+p; W 3; shot s08-pathbar; ck "Cmd-Option-P shows the path bar with 'Documents'" has Documents "\"\$(ocr s08-pathbar 380 520 700 60)\""
	V key cmd+alt+p; W 2; V key cmd+slash; W 3; shot s08-nostatus; ck "Cmd-/ hides the status bar" "! has \"'7 items'\" \"\$(ocr s08-nostatus 560 552 360 30)\""
	V key cmd+slash; W 3; shot s08-status; ck "Cmd-/ shows the status bar again" has "'7 items'" "\"\$(ocr s08-status 560 552 360 30)\""
	V drag 1040 568 1080 568; W 3; shot s08-size; ck "dragging the slider changes the icon size" "[ \$(python3 -I $HERE/../e2e/imgtool.py diff $OUT/s08-status.png $OUT/s08-size.png 380 120 700 400 | tr -d .) -gt 800 ]"; }
s09() { reset; openwin /Users/alex/Documents/ftest 0; V click 975 $TB; W 2; V type Gamma; W 3; shot s09-search; b=$(ocr s09-search 380 100 700 300)
	ck "typing 'Gamma' keeps Gamma.csv" has Gamma "'$b'"; ck "typing 'Gamma' hides Alpha.txt" "! has Alpha '$b'"; ck "the status bar counts 1 item" has "'1 item'" "\"\$(ocr s09-search 560 552 360 30)\""
	V key cmd+a; V key delete; W 3; shot s09-cleared; ck "clearing the search shows all items again" has Alpha "\"\$(ocr s09-cleared 380 100 700 300)\""; }
s10() { reset; openwin /Users/alex/Documents/ftest 1; V click 600 208; W 2; V key cmd+i; W 5; shot s10-info; t=$(ocr s10-info 0 30 1280 740); echo "info: $t" >> "$OUT/notes.txt"
	ck "Cmd-I opens an info window with 'Kind' and 'Size'" "has Kind '$t' && has Size '$t'"; P=$(finder_pid); V key cmd+w; W 3; ck "closing the info window does not kill the Finder" "[ \"\$(finder_pid)\" = \"$P\" ]"; }
s11() { reset; V rclick 600 450; W 3; shot s11-desktop-menu; t=$(ocr s11-desktop-menu 300 60 700 700); echo "desktop context menu: $t" >> "$OUT/notes.txt"
	ck "right click on the desktop opens a menu with 'New Folder'" has "'New Folder'" "'$t'"; ck "the desktop menu has 'Change Desktop Background' or 'Change Wallpaper'" "has Background '$t' || has Wallpaper '$t'"
	V key esc; W 2; V click 600 300; W 2; V rclick $SX $(sy 1); W 3; shot s11-icon-menu; t=$(ocr s11-icon-menu 1000 40 280 600); echo "icon context menu: $t" >> "$OUT/notes.txt"
	ck "right click on an icon opens a menu with 'Get Info'" has "'Get Info'" "'$t'"; ck "the icon menu has 'Move to Trash'" has Trash "'$t'"; V key esc; W 2; V click 600 300; W 2; }
s12() { reset; openwin /Users/alex/Documents/ftest 0; shot s12-before; P=$(finder_pid)
	V drag 558 165 782 165; W 3; shot s12-onto-folder; ck "the Finder survives the start of a drag" "[ \"\$(finder_pid)\" = \"$P\" ]"
	ck "dragging Alpha.txt onto Folder1 moves it into the folder" until_ "g 'test -f ~/Documents/ftest/Folder1/Alpha.txt'" 10; ck "Alpha.txt left the window's folder" "! g 'test -e ~/Documents/ftest/Alpha.txt'"
	V drag 670 165 640 650; W 3; shot s12-to-desktop; g 'ls ~/Desktop ~/Documents/ftest' >> "$OUT/notes.txt"
	ck "dragging an icon (Folder1, the third after Alpha.txt left) from the window to the desktop puts it on the desktop" until_ "g 'test -d ~/Desktop/Folder1'" 10; }
s13() { reset; openwin /Users/alex/Documents/ftest 0; V key cmd+w; W 3; shot s13-closed; ck "Cmd-W closes the front window" "! has ftest \"\$(ocr s13-closed 180 64 920 60)\""
	V click 68 762; W 5; shot s13-dock; ck "clicking the Finder tile in the Dock opens a window when none is open" "[ \$($IT count $OUT/s13-dock.png 255 95 87 20 0 40 1280 560) -gt 20 ]"; close_all; }
s14() { ck "no crash report /tmp/finder-crash.txt" "! g 'test -e /tmp/finder-crash.txt'"; ck "the Finder is the same process as at the start of the run" "[ \"\$(finder_pid)\" = \"$P_START\" ]"
	cpu=$(g 'top -l 2 -s 2 -pid $(pgrep -x Finder | head -1) -stats cpu | tail -1'); echo "Finder idle CPU: $cpu%" >> "$OUT/notes.txt"; ck "the Finder uses under 10 % CPU when idle" "[ \"\${cpu%%.*}\" -lt 10 ]"
	rss=$(g 'ps -o rss= -p $(pgrep -x Finder | head -1)'); echo "Finder RSS: $((rss / 1024)) MB" >> "$OUT/notes.txt"; ck "resident memory under 600 MB" "[ ${rss:-0} -lt 614400 ]"; }
s15() { reset; g 'osascript /tmp/dump-menus.applescript' > "$OUT/menus.txt" 2>&1 || { scp -q -P ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$HERE/dump-menus.applescript" alex@localhost:/tmp/; g 'osascript /tmp/dump-menus.applescript' > "$OUT/menus.txt" 2>&1; }
	for m in "File:Finder Window" "Edit:Undo" "View:as Icons" "Go:Documents" "Window:Minimize" "Help:Guide"; do name=${m%%:*}; want=${m#*:}
		ck "the $name menu has '$want' (accessibility tree)" "sed -n '/^## $name\$/,/^## /p' $OUT/menus.txt | grep -qi '$want'"; done
	for m in "Edit:126:14" ; do :; done
	V click 126 14; W 3; shot s15-File; V key esc; W 2; V click 126 14; W 3; V click 150 48; W 5; shot s15-newwindow; ck "File > New Finder Window opens a window" "[ \$($IT count $OUT/s15-newwindow.png 255 95 87 20 0 40 1280 560) -gt 20 ]"; close_all; }

P_START=$(finder_pid); echo "Finder pid at start: $P_START ($(g "ps -o command= -p $P_START"))" >> "$OUT/notes.txt"
for s in $WANT; do echo "== $s" >> "$OUT/checks.txt"; FAILED=0; $s; if [ $FAILED -eq 0 ]; then echo "PASS $s" | tee -a "$OUT/results.txt"; else echo "FAIL $s ($FAILED checks)" | tee -a "$OUT/results.txt"; fi; done
echo "output: $OUT"
