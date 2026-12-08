#!/bin/bash
# session.sh TAG [nows] : run under flock /tmp/glvm.lock.  Deploys pixel's WindowServer.$TAG + Finder.$TAG on the GPU VM and shoots 4 views x light/dark into ~/.pear/glass/pixel/shots/$TAG
TAG=${1:?tag}; NOWS=$2
P=$HOME/.pear/glass/pixel; D=$P/shots/$TAG; mkdir -p $D
. ${LISTVIEW_LIB:-$HOME/.pear/glass/listview/lib.sh}
V() { python3 ~/.pear/glass/wt-pixel-apps/finder-cocoa/test/e2e/vncctl.py "$@"; }
SC() { scp -q -P 2224 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$@"; }
G 'mkdir -p /root/px; rm -f /tmp/finder-nav.txt'
SC $P/bin/Finder.$TAG root@localhost:/root/px/Finder.$TAG; G "chmod 755 /root/px/*"
if [ "$NOWS" != nows ]; then
  G 'umount -f /usr/libexec/pearos/wsbridge 2>/dev/null; true'
  bash ~/pearOS/apps/finder-cocoa/test/e2e/dbg/deploy-ws.sh $P/bin/WindowServer.$TAG || { for i in $(seq 1 40); do sleep 5; G "pgrep -x Finder >/dev/null && pgrep -x Dock >/dev/null" && break; done; }; sleep 20
fi
F=/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
G "i=0; while mount | grep -q ' on $F '; do pkill -9 -x Finder; umount -f $F 2>/dev/null; i=\$((i+1)); [ \$i -gt 15 ] && break; sleep 1; done; mount -t nullfs /root/px/Finder.$TAG $F && echo mounted Finder"
G 'touch /tmp/ca-defer; pkill -x NotificationCenter'
for t in 1 2 3; do G 'pkill -9 -x Finder'; sleep 14; openwin 0; sleep 8; aid nav; sleep 3; if G 'test -s /tmp/finder-nav.txt'; then echo "pixel Finder is running"; break; fi; echo "not my Finder yet ($t)"; done
G 'pgrep -lx Finder Dock'
for AP in light dark; do
  aid "theme $AP"; sleep 3; [ $AP = dark ] && aid dark; sleep 3
  for m in 0 1 2 3; do
    V key cmd+alt+w; sleep 2
    G "printf '180 64 920 520' > /tmp/finder-frame; chmod 666 /tmp/finder-frame"
    openwin $m; sleep 8; V click 640 90; sleep 2; aid "select Beta document.txt"; sleep 4
    V shot $D/m-$AP-$m.png; aid nav; sleep 2; G 'cat /tmp/finder-nav.txt' > $D/nav-$AP-$m.txt 2>&1
  done
done
V key cmd+alt+w; aid "theme light"; sleep 3
G 'ls /tmp/finder-crash.txt 2>&1; pgrep -lx Finder'
echo "VM released"
