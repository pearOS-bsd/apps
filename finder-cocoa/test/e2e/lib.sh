#!/bin/sh
# lib.sh: shared helpers for the Finder end-to-end tests (source it).  Environment: E2E_SSHPORT (2224), E2E_VNC (5909), E2E_OUT (screenshot dir), E2E_KEY
E2E_DIR=$(cd "$(dirname "${BASH_SOURCE:-$0}")" && pwd)
: "${E2E_SSHPORT:=2224}" "${E2E_VNC:=5909}" "${E2E_KEY:=$HOME/fbsd-vm/id_ed25519}" "${E2E_VMDIR:=$HOME/.pear/dyldvm}"
: "${E2E_OUT:=$E2E_DIR/out/$(date +%Y%m%d-%H%M%S)}"

export VNC_PORT=$E2E_VNC
SSHK="-i $E2E_KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 -o ServerAliveInterval=20"
# g CMD...: run a command in the guest as root (stdin closed)
g() { timeout 90 ssh $SSHK -p "$E2E_SSHPORT" root@localhost "setopt nonomatch 2>/dev/null; $*" < /dev/null; }
# ga CMD: run as alex
ga() { g "su alex -c '$*'"; }
V() { python3 "$E2E_DIR/vncctl.py" "$@"; }
# shot NAME: screenshot into $E2E_OUT/NAME.png
shot() { mkdir -p "$E2E_OUT"; V shot "$E2E_OUT/$1.png"; }
# px X Y: print "R G B" of a pixel of the current screen
px() { python3 -I -c "
import sys,subprocess
sys.path.insert(0,'$E2E_DIR')
import vncctl
v=vncctl.VNC($E2E_VNC); im=v.frame(); print(*im.getpixel(($1,$2)))"; }
# ensure_ssh: start sshd in the guest over the serial console when ssh refuses
ensure_ssh() {
	g true 2>/dev/null && return 0
	PUB="$(awk '{print $1" "$2}' "$E2E_KEY.pub")"
	python3 -I "$E2E_DIR/ser.py" "$E2E_VMDIR/serial.sock" "" "alex" "pear" "su -" "echo '$PUB' > /var/run/k.pub; ssh-keygen -q -t ed25519 -N '' -f /var/run/hk; mkdir -p /var/empty; /usr/sbin/sshd -h /var/run/hk -o AuthorizedKeysFile=/var/run/k.pub -o PermitRootLogin=yes -o UsePAM=yes -o StrictModes=no -o PidFile=/var/run/sshd_t.pid" > /dev/null 2>&1
	sleep 3; g true
}
# gs: run the script on stdin in the guest as root with /bin/sh (root's login shell is zsh)
gs() { timeout 120 ssh $SSHK -p "$E2E_SSHPORT" root@localhost sh -s; }

# ---- test framework -------------------------------------------------------------------------------------
IT() { python3 -I "$E2E_DIR/imgtool.py" "$@"; }
CHECKS_FAILED=0; CHECKS_TOTAL=0
# ck "description" COMMAND...: run COMMAND (via eval); record PASS/FAIL of the check
ck() { d="$1"; shift; CHECKS_TOTAL=$((CHECKS_TOTAL + 1))
	if eval "$@" >/dev/null 2>&1; then echo "    ok   $d" >> "$E2E_OUT/checks.txt"; else echo "    FAIL $d    [$*]" | tee -a "$E2E_OUT/checks.txt" >&2; CHECKS_FAILED=$((CHECKS_FAILED + 1)); fi; }
# ckx "description" CMD ARGS...: like ck but runs CMD with its arguments as they are (no eval): for try / PILLS / OCRHAS
ckx() { d="$1"; shift; CHECKS_TOTAL=$((CHECKS_TOTAL + 1))
	if "$@" >/dev/null 2>&1; then echo "    ok   $d" >> "$E2E_OUT/checks.txt"; else echo "    FAIL $d" | tee -a "$E2E_OUT/checks.txt" >&2; CHECKS_FAILED=$((CHECKS_FAILED + 1)); fi; }
# has TEXT STRING: STRING contains TEXT (case-insensitive)
has() { local _a; _a=$(printf '%s' "$1" | tr -d ' \n'); printf '%s' "$2" | tr -d ' \n' | grep -qiF -- "$_a"; }
# has_not TEXT STRING: STRING does not contain TEXT
has_not() { ! has "$@"; }
# ghas TEST...: "test" in the guest (as root), e.g. ghas -e '/Users/alex/Desktop/untitled folder'
gtest() { local _q; _q=$(printf '%q ' "$@"); g "test $_q"; }
# gone: a path does not exist in the guest
gnot() { local _q; _q=$(printf '%q ' "$@"); ! g "test $_q"; }
# desk_path NAME
DESK=/Users/alex/Desktop; DOCS=/Users/alex/Documents/e2e; TRASH=/Users/alex/.Trash

# the icon grid of the desktop (64 px icons, 5 items in the first column, from the top right): centre of slot N (0-based)
slot_x() { echo 1214; }
slot_y() { echo $((75 + 112 * $1)); }
# pills: which of the first 6 desktop slots show a selection pill on the label (a string like 101000)
pills() { python3 -I - "$1" <<'PY'
import sys; sys.path.insert(0, "/")
import numpy as np
from PIL import Image
a = np.asarray(Image.open(sys.argv[1]).convert("RGB")).astype(int)
o = ""
for n in range(6):
    y = 105 + 112 * n; r = a[y:y + 26, 1150:1280]
    c = int(((r[..., 2] > 195) & (r[..., 0] < 45) & (r[..., 1] > 70) & (r[..., 1] < 130)).sum())
    o += "1" if c > 200 else "0"
print(o)
PY
}
# E2E_FOREIGN_WIN: the rectangle where Preview's window opens (its close button must not be taken for a Finder window's: Preview's window takes no input on the VM and stays until Preview is killed)
# winfind SHOT: position of the active Finder window as "RX RY" (centre of its red close button), empty if none (x < 120 is skipped, and the calendar widget's rectangle 10 40 180 175: its red "today" dot (76,107 one day, 135,107 on a Saturday) is not a window button; the Photos widget card 10 220 360 175 has a red petal in its coloured icon since 2026-12-06; 2026-12-05 it made recover_ui reboot the VM in a loop)
# WF_EDGE: more rectangles (";"-separated "X Y W H") to ignore; s17 uses it for the 48 px sliver of a window that slid to a screen edge: with the glass window (956 px wide, centre right of the screen's) it slides RIGHT and its red close button stays visible in the sliver
winfind() { b=$(IT_IGNORE="${E2E_FOREIGN_WIN:-470 262 340 250};10 40 180 175;10 220 360 175${WF_EDGE:+;$WF_EDGE}" IT bbox "$1" 255 95 87 20 120 40 1160 560); [ "$b" = none ] && return 1; set -- $b; echo $((($1 + $3) / 2)) $((($2 + $4) / 2)); }
# window-relative offsets from the red button (measured on the pearOS ISO, 2026-12-02, window 920 x 436 with the full-height sidebar and the toolbar of FCBrowser.m):
# the Liquid Glass toolbar (SDK 26, as the Mac's: measured on macOS 26.7.2, window 920 wide, red button at 206,90): the Back / Forward capsule, the title, ONE view pop-up button (the current view's glyph and up/down
# chevrons; its menu "as Icons / as List / as Columns / as Gallery" has items 24 px apart, the current one over the popup), the Group By pop-up, the capsule of Share / Edit Tags / Action, and the search magnifier
# (a click on it opens the search field); the sidebar rows are 32 px apart (changed 2026-12-04: Custom 32 pt rows, back and forward navigational at the leading edge, the title after them: its OCR box starts at RX + 255)
W_BACK=201; W_FWD=235; W_VIEW=613; W_VIEW_ALT=520; W_GROUP=671; W_SHARE=739; W_TAGS=776; W_ACTION=813; W_SEARCH=867; W_SIDE=57; W_SLIDER=833
W_Y_RECENTS=42; W_Y_APPS=138; W_Y_DESK=170; W_Y_DOCS=202; W_Y_DOWN=234; W_Y_HOME=330; W_CONT_X=174; W_CONT_Y=26
# E2E_LAYOUT=glass (DEFAULT, the Tahoe / Liquid Glass Finder: SDK 26 link + the dyld with the extended version map) | classic (FC_SDK=14.0 Finder).  Window 920 x 520 on the Mac, radius 26, the sidebar FLOATS (8,8 200 x 504 inside the
# window, glass, radius 26) and the content runs under it to the window's left edge; red close button at window (26,26) in both layouts (Mac capture ~/.pear/cmp3/mac-finder-light.png: window x 180..1100, red centre 206,90), so
# RX / RY keep their meaning and the sidebar rows (Recents +42 ... alex +330) are the same as the classic ones (measured on the Mac: Recents y 132, Applications 228, Desktop 260, Documents 292, Downloads 324, alex 420 for RY 90).
# What moves: the toolbar (Back +200 / Forward +236 on the Mac; the view mode is ONE popup there, so view_mode uses Cmd-1..4 in this layout), the search magnifier (+867) and where the content starts (RX + 188: the
# floating sidebar's right edge is at window x 208 = RX + 182, W_CONT_X keeps OCR boxes out of it; the width reaches the window's right edge RX + 894).
: "${E2E_LAYOUT:=glass}"
W_CONT_W=720; W_BAND_Y=365; W_STAT_Y=396       # the bottom band (path bar + status bar) and the status bar line, relative to the traffic lights
if [ "$E2E_LAYOUT" = glass ]; then W_BACK=200; W_FWD=236; W_SEARCH=867; W_CONT_X=188; W_CONT_W=$((894 - W_CONT_X)); W_BAND_Y=445; W_STAT_Y=480; fi       # (merge 2026-12-07: 480 again, measured on the 920 x 520 window of glass/all: the status line and the slider are at screen y 570 = RY + 480; 456 dragged inside the content.)  Harness note of glass/harness: W_STAT_Y 456, not 480: the status line and the icon-size slider are centred 456 px under the traffic lights (screen y 546 of window 64..584; the path bar line is at 482), measured on s08-before.png of the 2026-12-07 glass run; 480 hit the path bar
# click on a window-relative point (needs RX RY)
wclick() { V click $((RX + $1)) $((RY + $2)); }
# title of the active window (OCR of the title band)
wtitle() { IT ocr "$1" $((RX + 255)) $((RY - 14)) 300 28; }

# wait N seconds (slow software compositor: 9 FPS)
W() { V settle "${1:-2}"; }
# opens a Finder window through the test aid: open_win PATH [MODE]
open_win() { g "printf '%s\n%s' '$1' '${2:-0}' > /tmp/finder-open.tmp; chown alex /tmp/finder-open.tmp; mv /tmp/finder-open.tmp /tmp/finder-open"; W 4; }
# the File / Edit / View / Go / Window menu titles are at these x positions in the menu bar (y 15)
M_FINDER=73; M_FILE=126; M_EDIT=170; M_VIEW=217; M_GO=261; M_WINDOW=315; M_HELP=373
# menu CLICK_X ITEM_Y: open a menu and click the item (menu items are 24 px apart, the first at y 48 for File)
menu_open() { V click "$1" 15; W 3; }
finder_pid() { g 'pgrep -x Finder | head -1'; }
close_all() { V click 640 20 key Escape; V key cmd+alt+w; W 1.5; }

# ---- known state before every scenario (cascade guard) -------------------------------------------------------
# A scenario that fails half way leaves things that make every later one fail the same way: a popup menu that is still open (it takes
# every key and click), Finder windows (the next window opens under or beside them, the .DS_Store of the folder remembers the last view),
# a started Preview / TextEdit that took the key focus.  recover_ui puts all of that right through the Finder itself (no kill -9:
# that can wedge the window server), and restarts the Finder with SIGTERM (launchd starts a new one) when it does not answer.
# A started application (Preview, TextEdit) is left alone unless it is in front: then Cmd-Q quits it as a user would.  Never kill one: SIGTERM stays pending in these
# processes (procstat -i: a Cocoa application's threads block it) and SIGKILL of a window server client wedges the window server of the VM (the screen stops
# updating, the Dock and menu bar lose their windows: FINDER-E2E.md bug 7); a Preview that stays does not harm the Finder's scenarios when they start by activating it
# (the click on the desktop in close_windows, the click into the new window in win_open).
STRAYS="Preview TextEdit Stickies Notes"
strays_running() { g "for a in $STRAYS; do pgrep -x \$a; done" | grep -q .; }
kill_strays() { strays_running || return 0
	V key cmd+q; W 3; strays_running && echo "kill_strays: a started application is still running after Cmd-Q (left alone)" >> "$E2E_OUT/notes.txt"; return 0; }
# probe_window: the Finder builds a window and draws its chrome where it belongs.  A window asked for through the test aid (ONE per call: each Finder window is one CA context of the window server)
# must add an updateStatus line to the debug log (the run loop is alive) and show its title ("alex") right of the sidebar.  PROBE says what is wrong: dead (no window built), degraded (built, but the
# title or the red close button is not where it belongs: with the window server of the ISO of 2026-12-03 the layers of later windows lose their positions after some ten windows; WindowServer cfeb45f
# "a layer id that a new context commits belongs to it" fixes it, not in the ISO yet; a reboot of the VM is the way back), ok.
PROBE=ok
probe_window() { local _n _i _p; PROBE=dead; _n=$(g 'grep -c "updateStatus" /tmp/Finder.log'); open_win /Users/alex 0 >/dev/null 2>&1
	for _i in 1 2 3 4 5 6; do [ "$(g 'grep -c "updateStatus" /tmp/Finder.log')" -gt "${_n:-0}" ] 2>/dev/null && { PROBE=degraded; break; }; V settle 2; done
	[ $PROBE = dead ] && return 1
	for _i in 1 2 3 4; do cur; if _p=$(winfind "$E2E_OUT/cur.png"); then set -- $_p; RX=$1; RY=$2; has alex "$(wtitle "$E2E_OUT/cur.png")" && { PROBE=ok; return 0; }; fi; V settle 2; done
	echo "probe_window: window built but its chrome is wrong (title not at its place)" >> "$E2E_OUT/notes.txt"; return 1; }
# any_window: a Finder window (red close button) is on the screen
any_window() { cur; winfind "$E2E_OUT/cur.png" >/dev/null; }
# close_windows: close every Finder window with the Finder's own commands (Escape for a popup, Cmd-Option-W, then Cmd-W / the red button)
close_windows() { local _i _p
	for _i in 1 2 3 4; do V key Escape; V click 640 20; V key Escape; V click 700 660; V key cmd+alt+w; W 1.5; any_window || return 0       # the click on the desktop makes the Finder the active application (a Preview that started in front keeps the keys otherwise)
		V key cmd+w; W 1; any_window || return 0
		if _p=$(winfind "$E2E_OUT/cur.png"); then set -- $_p; V click "$1" "$2"; W 1.5; fi; done
	! any_window; }
restart_finder() { echo "restart_finder: $*" >> "$E2E_OUT/notes.txt"; g 'kill -TERM $(pgrep -x Finder)' ; sleep 6; ensure_finder; g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'; P_START=$(finder_pid); V click 640 400; W 2; }       # P_START: s10 / s14 compare the Finder's pid with the one of the start; a restart made here is not a crash
# reboot_vm: the window server of the VM is degraded or wedged: reboot (vmboot.sh, about 3 min), wait out the guest's report copying, put the fixtures back
reboot_vm() { echo "reboot_vm: $*" >> "$E2E_OUT/notes.txt"; [ -n "$E2E_NO_REBOOT" ] && { echo "reboot_vm suppressed (E2E_NO_REBOOT: the VM is shared with other workers and a hand-deployed glass Finder is not recognised by recover_ui)" >> "$E2E_OUT/notes.txt"; return 1; }; FINDER="${E2E_MINE:-$E2E_FINDER}" bash "$E2E_DIR/vmboot.sh" >> "$E2E_OUT/vmboot.log" 2>&1; g "pkill -x NotificationCenter" || true; g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'; wait_boot_reports; fixture; P_START=$(finder_pid); }
# recover_ui: no popup, no window, the Finder alive and drawing its windows right; the fixture folders' remembered window state removed.  Escalation: close through the Finder; a Finder that does
# not answer is restarted (SIGTERM, once); a window server that draws wrong or does not draw (PROBE degraded) gets the VM rebooted.
# desk_reset: the Desktop's .DS_Store is gone (recover_ui removed it) but the running Finder still holds the places of the icons an earlier scenario moved, stacked or dragged (s03 then found Gamma.csv before Delta.png): its test aid "deskreset" forgets them, the icons fill the column in name order again as on a fresh Desktop (the Mac's first free cell)
desk_reset() { g "printf 'deskreset\\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; sleep 3; }
recover_ui() { local _try
	for _try in 1 2; do
		close_windows
		if probe_window; then close_windows; g 'rm -f /Users/alex/Documents/e2e/.DS_Store /Users/alex/Desktop/.DS_Store /Users/alex/.DS_Store /Users/alex/Documents/.DS_Store /Users/alex/Documents/e2e-dst/.DS_Store'; any_window || { desk_reset; return 0; }; fi
		if [ $PROBE = dead ] && [ $_try = 1 ]; then restart_finder "the Finder built no window"; else reboot_vm "the window server draws wrong or the Finder stays dead (probe: $PROBE)"; fi
	done
	return 1; }
# the e2e folder alone, as the fixture makes it (a scenario that moves its files, s12, starts from it: the drop of an earlier run that left Alpha.txt in Folder1 shifted every icon and made the next run drag the wrong file)
fixture_e2e() { gs <<'EOF4'
D=/Users/alex/Documents/e2e; rm -rf $D; mkdir -p $D/Folder1/Sub $D/Folder2
for f in Alpha.txt "Beta document.txt" Gamma.csv "A rather long file name that wraps.txt"; do echo x > "$D/$f"; done
cp /tmp/fixture-photo.png $D/pic.png 2>/dev/null; echo y > $D/Folder1/inner.txt
chown -R alex:wheel /Users/alex/Documents/e2e
EOF4
}
# desktop fixture (5 known items in one column) and the folder fixtures
fixture() { scp -q $SSHK -P "$E2E_SSHPORT" "$E2E_DIR/fixture-photo.png" root@localhost:/tmp/fixture-photo.png; gs <<'EOF2'
cd /Users/alex/Desktop && rm -rf ./* ./.[!.]* 2>/dev/null; sleep 5; rm -rf ./.[!.]* 2>/dev/null
mkdir "Alpha Folder"; echo hello > "Alpha Folder/inside.txt"; echo b > Beta.txt; echo "a,b" > Gamma.csv; cp /tmp/fixture-photo.png Delta.png; echo e > Epsilon.txt
D=/Users/alex/Documents/e2e; rm -rf $D /Users/alex/Documents/e2e-dst; mkdir -p $D/Folder1/Sub $D/Folder2 /Users/alex/Documents/e2e-dst/Target
for f in Alpha.txt "Beta document.txt" Gamma.csv "A rather long file name that wraps.txt"; do echo x > "$D/$f"; done
cp /tmp/fixture-photo.png $D/pic.png; echo y > $D/Folder1/inner.txt
rm -rf /Users/alex/.Trash/* /Users/alex/.Trash/.[!.]* 2>/dev/null
chown -R alex:wheel /Users/alex/Desktop /Users/alex/Documents
EOF2
	W 3; }
# ensure_finder: wait (up to 90 s) for the Finder process, launchd restarts it when it dies
ensure_finder() { i=0; while [ -z "$(finder_pid)" ] && [ $i -lt 30 ]; do sleep 3; i=$((i + 1)); done; [ $i -gt 0 ] && sleep 30; return 0; }

# ---- tolerant actions -------------------------------------------------------------------------------------
# The VM handles input slowly and sometimes late or not at all (see FINDER-E2E.md): an action is repeated until its
# condition holds.  try ATTEMPTS "ACTION" "CONDITION": run ACTION, poll CONDITION (a shell expression, screenshot taken by it)
# for about 8 s, repeat the action up to ATTEMPTS times.  Every extra attempt is logged in lost-input.txt.
try() { local _n=$1 _a="$2" _c="$3" _i=1 _t
	while [ $_i -le $_n ]; do eval "$_a"; _t=0
		while [ $_t -lt 6 ]; do
			if eval "$_c" >/dev/null 2>&1; then [ $_i -gt 1 ] && echo "$_i attempts: $_a" >> "$E2E_OUT/lost-input.txt"; return 0; fi
			_t=$((_t + 1)); done
		echo "no effect after attempt $_i: $_a" >> "$E2E_OUT/lost-input.txt"; _i=$((_i + 1)); done
	return 1; }
# cur: screenshot to $E2E_OUT/cur.png (the VNC client wiggles the pointer first, so that the guest redraws)
cur() { V shot "$E2E_OUT/cur.png"; }
# PILLS PATTERN: the selection pills of the first 6 desktop slots equal PATTERN (e.g. 100000)
PILLS() { cur; [ "$(pills "$E2E_OUT/cur.png")" = "$1" ]; }
# OCRHAS TEXT X Y W H: TEXT is read in the region of a fresh screenshot
OCRHAS() { local _x="$1"; shift; cur; has "$_x" "$(IT ocr "$E2E_OUT/cur.png" "$@")"; }
# GWAIT TEST...: the guest "test" succeeds within 8 s
GWAIT() { local _k=0 _q; _q=$(printf '%q ' "$@"); while [ $_k -lt 14 ]; do g "test $_q" && return 0; V settle 1.2; _k=$((_k + 1)); done; return 1; }

# PWAIT NAME: a process of that name runs in the guest within 17 s (pgrep must run in the guest: "$(pgrep ...)" inside a ck command line ran on the host)
PWAIT() { local _k=0; while [ $_k -lt 14 ]; do [ -n "$(g "pgrep -x $1")" ] && return 0; V settle 1.2; _k=$((_k + 1)); done; return 1; }

# ---- health of the VM -------------------------------------------------------------------------------------
# After some actions (a menu of the menu bar or a context menu opened) the window server of the VM stops showing new
# windows and updating the screen (see FINDER-E2E.md, bug 1): vm_ok tells, vm_recover reboots the VM (about 5 min) and puts
# the Finder under test back.  The binary is kept in $E2E_FINDER (fetched from the guest at the start of a run).
: "${E2E_FINDER:=$HOME/.pear/tmp/e2e-finder}"
vm_ok() { g true 2>/dev/null || return 1; cur; has Finder "$(IT ocr "$E2E_OUT/cur.png" 0 0 420 30)" && has Help "$(IT ocr "$E2E_OUT/cur.png" 0 0 420 30)"; }
vm_recover() { echo "VM not healthy: rebooting it" >> "$E2E_OUT/notes.txt"; FINDER="${E2E_MINE:-$E2E_FINDER}" bash "$E2E_DIR/vmboot.sh" >> "$E2E_OUT/vmboot.log" 2>&1; g "pkill -x NotificationCenter" || true; fixture; }
# ensure_vm: the desktop is up (menu bar drawn); otherwise wait a little, then reboot the VM (the login window and a wedged window server are what other work on the shared VM leaves behind)
ensure_vm() { vm_ok && return 0; sleep 20; vm_ok && return 0; vm_recover; vm_ok; }
# wait_boot_reports: the guest copies its reports onto the Desktop every 5 s for ten minutes after a boot (/etc/rc.d/macdesktop): wait until that is over
wait_boot_reports() { local up; up=$(g 'echo $(( $(date +%s) - $(sysctl -n kern.boottime | sed "s/.*sec = \([0-9]*\),.*/\1/") ))'); [ -n "$up" ] && [ "$up" -lt 720 ] 2>/dev/null && { echo "VM up $up s: waiting for the guest's report copying to stop"; sleep $((720 - up)); }; true; }
vm_check() { vm_ok || { vm_ok || vm_recover; }; }

# in_order TEXT W1 W2 ...: the words occur in TEXT in this order (OCR text, spaces ignored)
in_order() { python3 -I - "$@" <<'PY'
import sys
t = sys.argv[1].replace(" ", "").lower(); p = -1
for w in sys.argv[2:]:
    i = t.find(w.lower(), p + 1)
    if i < 0: sys.exit(1)
    p = i
PY
}

# ---- click wallpaper to reveal desktop (com.apple.WindowManager EnableStandardClickToShowDesktop) ------------------------------------------------
# wmpref 0|1: the preference through the Finder's test aid (/tmp/finder-wmpref; there is no defaults(1) on the image).  Every scenario but s17 runs with 0: the harness clicks the empty
# desktop all the time (deselect, activate the Finder) and with 1 each such click would slide every window to the screen edge.
wmpref() { g "printf '%s' '$1' > /tmp/finder-wmpref; chmod 666 /tmp/finder-wmpref; chown alex /tmp/finder-wmpref"; local _i; for _i in 1 2 3 4 5 6 7 8; do sleep 1; g 'test ! -e /tmp/finder-wmpref' && break; done; WMPREF=$1; }
# wm_daemon: the WindowManager daemon (d/darwin/windowmanager, showdesktop.c) runs ("wm-stub" is the name a test copy gets: the window server gives the Dock's rights to the executables Dock, wm-stub and WindowManager)
wm_daemon() { g 'pgrep -x WindowManager || pgrep -x wm-stub'; }
