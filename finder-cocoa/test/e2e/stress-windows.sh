#!/bin/bash
# stress-windows.sh [N]: N cycles of "open a Finder window, open the File menu, close everything" with resource counts (res-counts.sh) and a screenshot after each cycle, for the degraded
# window server of docs/development/MENUS.md 13: the window server's resident size, the Mach allocations and the picture must stay flat (a window drawn like the first one: diff 0).
# Needs the lib.sh environment (E2E_SSHPORT, E2E_VNC, E2E_OUT); a private VM: E2E_SSHPORT=2225 E2E_VNC=5911 E2E_VMDIR=~/.pear/wsvm2.  Output: $E2E_OUT/counts.txt, w<N>.png.
cd "$(dirname "$0")"; . ./lib.sh
N=${1:-60}; mkdir -p "$E2E_OUT"
scp -q $SSHK -P "$E2E_SSHPORT" ./res-counts.sh root@localhost:/tmp/counts.sh
g 'touch /tmp/finder-debug; chmod 666 /tmp/finder-debug'; wmpref 0
for i in $(seq 1 "$N"); do
	open_win /Users/alex 0; V settle 3
	V click 126 15; V settle 2; V key Escape; V settle 1
	V shot "$E2E_OUT/w$i.png"
	echo "$i $(g 'sh /tmp/counts.sh')" | tee -a "$E2E_OUT/counts.txt"
	V click 640 20; V key Escape; V click 700 660; V key cmd+alt+w; V settle 2
done
