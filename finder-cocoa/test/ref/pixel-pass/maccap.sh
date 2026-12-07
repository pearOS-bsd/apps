#!/bin/bash
# captures the Mac Finder ftest window: 4 views x light/dark x status bar on/off
. ~/.pear/glass/pixel/m.sh
D=$HOME/.pear/glass/pixel/mac; mkdir -p $D
SB() { # on|off
 want=$1; [ $want = on ] && lbl="Show Status Bar" || lbl="Hide Status Bar"
 M "osascript -e 'tell application \"System Events\" to tell process \"Finder\" to try' -e 'click menu item \"$lbl\" of menu 1 of menu bar item \"View\" of menu bar 1' -e 'end try'"; }
for AP in light dark; do
  dm=false; [ $AP = dark ] && dm=true
  M "osascript -e 'tell application \"System Events\" to tell appearance preferences to set dark mode to $dm'"; sleep 3
  for SBS in on off; do
    M "osascript -e 'tell application \"Finder\" to close every window' -e 'tell application \"Finder\" to make new Finder window to (POSIX file \"/Users/alex/Documents/ftest\" as alias)' -e 'tell application \"Finder\" to activate'"; sleep 2
    SB $SBS
    for v in 0 1 2 3; do
      case $v in 0) vn="icon view";; 1) vn="list view";; 2) vn="column view";; 3) vn="flow view";; esac
      M "osascript -e 'tell application \"Finder\" to set current view of front window to $vn' -e 'tell application \"Finder\" to set bounds of front window to {180,64,1100,584}' -e 'tell application \"Finder\" to select file \"Beta document.txt\" of folder (POSIX file \"/Users/alex/Documents/ftest\" as alias)' -e 'tell application \"Finder\" to activate'"
      sleep 4
      M 'screencapture -x /tmp/mc.png'; SCPM alex@localhost:/tmp/mc.png $D/$AP-sb$SBS-$v.png
    done
  done
done
M "osascript -e 'tell application \"Finder\" to close every window' -e 'tell application \"System Events\" to tell appearance preferences to set dark mode to false'"
