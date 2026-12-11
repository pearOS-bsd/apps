#!/bin/bash
# post-shot.sh NAME [light|dark]: the picture taken after a full e2e run (close all windows, open ~/Documents/ftest in the icon view, select Beta); paths assume ~/.pear/glass/tabfix.
# shot.sh NAME [light|dark]: the post-e2e picture of ISO 28 (shots28.sh): close all windows, open ~/Documents/ftest in the icon view at 180,64 920x520, select Beta, picture -> pics/NAME.png
B=$HOME/.pear/glass/tabfix; E=$B/apps/finder-cocoa/test/e2e; D=$B/pics; NAME=${1:-shot}; AP=${2:-light}
SSHG="ssh -i $HOME/fbsd-vm/id_ed25519 root@localhost -p 2224 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR"
G() { $SSHG "$@" < /dev/null; }
V() { python3 $E/vncctl.py "$@"; }
aid() { G "printf '$1\\n' > /tmp/finder-do.tmp; chown alex /tmp/finder-do.tmp; mv /tmp/finder-do.tmp /tmp/finder-do"; }
openwin() { G "printf '/Users/alex/Documents/ftest\\n$1' > /tmp/finder-open.tmp; chown alex /tmp/finder-open.tmp; mv /tmp/finder-open.tmp /tmp/finder-open"; }
G 'touch /tmp/ca-defer; pkill -x NotificationCenter'
G 'D=/Users/alex/Documents/ftest; if [ ! -d $D ]; then mkdir -p $D/Folder1/Sub $D/Folder2; for f in Alpha.txt "Beta document.txt" Gamma.csv "A rather long file name that wraps.txt"; do echo x > "$D/$f"; done; echo y > $D/Folder1/inner.txt; chown -R alex:wheel $D; fi'
aid "theme $AP"; sleep 3; [ $AP = dark ] && aid dark; sleep 3
V key cmd+alt+w; sleep 2
G "printf '180 64 920 520' > /tmp/finder-frame; chmod 666 /tmp/finder-frame"
openwin 0; sleep 8; V click 640 90; sleep 2; aid "select Beta document.txt"; sleep 4
V shot $D/$NAME.png
G 'pgrep -lx Finder'
