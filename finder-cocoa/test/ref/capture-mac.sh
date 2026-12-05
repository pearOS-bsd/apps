#!/bin/sh
# capture-mac.sh: pixel reference images of the Finder that is running on the Mac VM (the real Finder, or the Cocoa Finder
# once it replaced it), for the comparison with pearOS.  Runs on the laptop, drives the Mac VM over ssh (osascript, screencapture,
# cgev for pointer and keys), copies the PNGs to OUT.
#
#   sh capture-mac.sh [OUT] [TAG]       OUT default ~/.pear/finder-reference, TAG default "real" (file names TAG-NN-name.png)
#
# Prerequisites on the Mac (see README.md): the Mac VM started (reims-ctl start mac), ssh on port 2229, `cgev` built to ~/ref/cgev
# (clang -fobjc-arc -o ~/ref/cgev cgev.m -framework Cocoa -framework CoreGraphics), the fixture made by `sh capture-mac.sh --fixture`,
# the Accessibility and Apple Events TCC rows of sshd-keygen-wrapper, 1280x800 display.
# The scene: wallpaper dark-mode.jpg (pearOS's default), widgets hidden, ~/Desktop = the e2e fixture, window folder ~/Documents/ftest,
# window frame 920x520 at (180,64) (AppleScript bounds {180,64,1100,584}: the frame the Cocoa Finder opens its first window with, content 920x436 under the toolbar).
# TAG real: the real Finder is driven by AppleScript.  TAG cocoa (any other): the Cocoa Finder has no scripting, it is driven by its test aid /tmp/finder-open
# (path and view mode) and by pointer clicks (cgev).
HERE=$(cd "$(dirname "$0")" && pwd)
M() { ssh -p ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=15 alex@localhost "$@"; }
SCPM() { scp -q -P ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$@"; }
FIX="$HERE/../e2e/fixture-photo.png"
BOUNDS="180, 64, 1100, 584"

fixture() {
	SCPM "$FIX" alex@localhost:/tmp/fixture-photo.png
	M 'pkill -x Numbers; pkill -x TextEdit; pkill -x Preview; cd ~/Desktop && for f in *; do rm -rf "$f"; done; rm -f .DS_Store; sleep 1; mkdir "Alpha Folder"; echo hello > "Alpha Folder/inside.txt"; echo b > Beta.txt; cp /tmp/fixture-photo.png Delta.png; echo e > Epsilon.txt; echo "a,b" > Gamma.csv
D=~/Documents/ftest; rm -rf $D; mkdir -p $D/Folder1/Sub $D/Folder2; for f in Alpha.txt "Beta document.txt" Gamma.csv "A rather long file name that wraps.txt"; do echo x > "$D/$f"; done
cp /tmp/fixture-photo.png $D/pic.png; echo y > $D/Folder1/inner.txt
defaults write com.apple.WindowManager StandardHideWidgets -bool true; defaults write com.apple.WindowManager StageManagerHideWidgets -bool true'
}

shot() { # shot NN name : screenshot of the whole display
	f="${TAG}-$1-$2.png"; M "screencapture -x /tmp/ref-shot.png" && SCPM alex@localhost:/tmp/ref-shot.png "$OUT/$f" && echo "$f"
}
osa() { M "osascript -e '$1'" ; }
cg() { M "~/ref/cgev $*"; }

setup() {
	[ "$TAG" = real ] || { cg key cmd+alt+w; cg click 640 300; sleep 2; return; }
	M 'osascript -e "tell application \"Finder\" to close every window"; osascript -e "tell application \"Finder\" to set desktop picture to POSIX file \"/Users/alex/Pictures/ref/wallpaper.jpg\""; osascript -e "tell application \"Finder\" to activate"' >/dev/null 2>&1
	cg click 640 300; sleep 2
}

open_window_cocoa() { # open_window_cocoa MODE(0 icons 1 list 2 columns 3 gallery) CLICK_X CLICK_Y : the item to select
	cg key cmd+alt+w; sleep 2; M "printf '/Users/alex/Documents/ftest\\n$1' > /tmp/finder-open.tmp; mv /tmp/finder-open.tmp /tmp/finder-open"; sleep 5; cg click $2 $3; sleep 2; }
open_window() { # open_window VIEW : icon view, list view, column view, flow view (the gallery view of the Finder's scripting dictionary)
	osa "tell application \"Finder\"
	close every window
	set w to make new Finder window to (POSIX file \"/Users/alex/Documents/ftest\" as alias)
	set bounds of w to {$BOUNDS}
	try
		set sidebar width of w to 200
	end try
	set current view of w to $1
	select item \"Beta document.txt\" of folder (POSIX file \"/Users/alex/Documents/ftest\" as alias)
	activate
end tell" >/dev/null; sleep 4
}

main() {
	OUT=${1:-$HOME/.pear/finder-reference}; TAG=${2:-real}; mkdir -p "$OUT"
	# APPEARANCE=light|dark (default dark): the system appearance of the scene (System Events; the Mac's own live switch)
	osa "tell application \"System Events\" to tell appearance preferences to set dark mode to $([ "${APPEARANCE:-dark}" = dark ] && echo true || echo false)" >/dev/null; sleep 3
	setup
	shot 01 desktop
	for v in icon list column flow; do
		if [ "$TAG" = real ]; then open_window "$v view"; else case $v in icon) open_window_cocoa 0 670 165;; list) open_window_cocoa 1 600 228;; column) open_window_cocoa 2 500 228;; flow) open_window_cocoa 3 633 573;; esac; fi
		shot 02 window-$v
		[ "$TAG" = real ] && M "osascript -e 'tell application \"Finder\" to get bounds of front window'" > "$OUT/$TAG-02-window-$v.bounds"
	done
	# menus: click the title in the menu bar (x of the titles: File 126, Edit 170, View 217, Go 260 at 1280x800), screenshot, Escape
	n=03; for t in "File 126" "Edit 170" "View 217" "Go 260"; do set -- $t
		cg click $2 14; sleep 2; shot $n menu-$(echo $1 | tr A-Z a-z); cg key esc; sleep 1; done
	# the Apple menu, the Control Center panel and Spotlight
	if [ "$TAG" = real ]; then osa 'tell application "Finder" to close every window' >/dev/null; else cg key cmd+alt+w; fi; sleep 1
	cg click 20 14; sleep 2; shot 07 menu-apple; cg key esc; sleep 1
	cg click 1115 14; sleep 4; shot 08 controlcenter; cg key esc; sleep 2; cg click 640 600; sleep 1
	cg key cmd+space; sleep 4; shot 09 spotlight; cg key esc; sleep 2
	# context menu on the desktop (empty spot), no window
	if [ "$TAG" = real ]; then osa 'tell application "Finder" to close every window' >/dev/null; else cg key cmd+alt+w; fi; sleep 1
	cg rclick 640 300; sleep 2; shot 04 desktop-contextmenu; cg key esc; sleep 1
	# Get Info of Beta document.txt (window folder) : its own window
	if [ "$TAG" != real ]; then open_window_cocoa 0 670 165; cg key cmd+i; sleep 4; shot 05 getinfo; cg key cmd+alt+w
		SCPM "$HERE/dump-menus.applescript" alex@localhost:/tmp/dump-menus.applescript && M 'osascript /tmp/dump-menus.applescript' > "$OUT/$TAG-06-menus.txt" 2>&1; echo "done: $OUT"; return; fi
	osa 'tell application "Finder"
	set f to (POSIX file "/Users/alex/Documents/ftest/Beta document.txt" as alias)
	open information window of f
	activate
end tell' >/dev/null; sleep 4; shot 05 getinfo
	osa 'tell application "Finder" to close every information window' >/dev/null 2>&1
	# every menu of the menu bar, titles and key equivalents, from the accessibility tree (text, for diff)
	SCPM "$HERE/dump-menus.applescript" alex@localhost:/tmp/dump-menus.applescript && M 'osascript /tmp/dump-menus.applescript' > "$OUT/$TAG-06-menus.txt" 2>&1
	echo "done: $OUT"
}
case "$1" in --fixture) fixture;; *) main "$@";; esac
