#!/bin/bash
# drag-once.sh: no recover_ui, no reboot: window on e2e, drag Alpha.txt onto Folder1, wait, report the live Finder pid
cd "$(dirname "$0")/.."; . ./lib.sh; . ./scenarios.sh; mkdir -p "$E2E_OUT"; echo "output: $E2E_OUT"
live() { g 'for p in $(pgrep -x Finder); do s=$(ps -o state= -p $p); case "$s" in Z*) ;; *) echo $p;; esac; done | head -1'; }
g "rm -f /tmp/finder-crash.txt"; fixture
if [ -n "$TRACE" ]; then g 'dmesg -c > /dev/null; rm -f /root/dm.log; (while :; do dmesg -c >> /root/dm.log; sleep 1; done) > /dev/null 2>&1 & echo $! > /root/dm.pid; sysctl kern.darwinator.debug=1; kill -TERM $(pgrep -x Finder | head -1)'; sleep 30; fi
p0=$(live); echo "live Finder $p0"
close_windows; open_win /Users/alex/Documents/e2e 0; for _w in $(seq 1 ${SLOWN:-8}); do cur; if _p=$(winfind "$E2E_OUT/cur.png"); then set -- $_p; RX=$1; RY=$2; break; fi; V settle 4; done; V settle ${SLOWS:-3}
[ -n "$DRAGXY" ] && { set -- $DRAGXY; RX=$1; RY=$2; }; [ -z "$DRAGXY" ] && [ "${RY:-0}" -gt 250 ] && { RX=205; RY=89; }   # winfind fails in the Dark appearance: give the red button by hand
echo "window at $RX $RY"; shot sy-before

if [ -n "$DRAGABS" ]; then V drag $DRAGABS; else V drag $((RX + 352)) $((RY + 71)) $((RX + 576)) $((RY + 71)); fi; W ${SLOWD:-3}; shot sy-after
echo "Alpha in Folder1: $(g 'test -f /Users/alex/Documents/e2e/Folder1/Alpha.txt && echo yes || echo no')"
for _t in $(seq 1 25); do g 'grep -q "Incorrect checksum" /tmp/Finder.log' && break; V settle 4; done
ADDR=$(g 'grep -o "freed object 0x[0-9a-f]*" /tmp/Finder.log | head -1 | cut -c14-')
echo "corrupt block: $ADDR"
if [ -n "$ADDR" ]; then
  A=$(printf '0x%x' $((ADDR - 512)))
  g "lldb21 -p $p0 -b -o 'memory read -c 1280 $A' -o 'thread backtrace all' 2>&1 | head -400" > "$E2E_OUT/memdump.txt"; head -c 9000 "$E2E_OUT/memdump.txt"
fi
p1=$(live)
if [ -n "$TRACE" ]; then g 'sysctl kern.darwinator.debug=0; kill $(cat /root/dm.pid); dmesg -c >> /root/dm.log'; scp -q $SSHK -P $E2E_SSHPORT root@localhost:/root/dm.log "$E2E_OUT/dm.log"; fi
echo "RUN: finder pid $p0 -> $p1 $([ "$p0" = "$p1" ] && echo SURVIVED || echo DIED)"
scp -q $SSHK -P $E2E_SSHPORT root@localhost:/tmp/Finder.log "$E2E_OUT/Finder.log"; scp -q $SSHK -P $E2E_SSHPORT root@localhost:/tmp/finder-crash.txt "$E2E_OUT/finder-crash.txt"
g 'grep -n -i "malloc\|checksum\|corrupt" /tmp/Finder.log | head -8 | cut -c1-400; head -14 /tmp/finder-crash.txt 2>/dev/null | cut -c1-200'
