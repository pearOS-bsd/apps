#!/bin/bash
# trace-drag.sh [MallocVars]: the Finder that launchd starts runs behind a wrapper (Malloc variables), a DTrace script (dbg/co.d) logs every kernel write into the
# Finder's memory (copyout, suword, ...), mmap and vm_map_remove; then drag-once.sh; the logs come back to $E2E_OUT.  Holds the lock: call under flock.
#   ./trace-drag.sh "MallocDebugReport=stderr MallocErrorAbort=1"
MV="${1:-MallocDebugReport=stderr MallocErrorAbort=1}"
D="$(cd "$(dirname "$0")" && pwd)"
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
g() { ssh $K -p 2224 root@localhost "$@" < "${IN:-/dev/null}"; }
M=/System/Library/CoreServices/Finder.app/Contents
IN="$D/co.d" g 'cat > /root/co.d'
g "mkdir -p $M/Resources/real; [ -f $M/Resources/real/Finder ] || mv $M/MacOS/Finder $M/Resources/real/Finder
printf '#!/bin/sh\nexec env $MV $M/Resources/real/Finder \"\$@\"\n' > $M/MacOS/Finder; chmod 755 $M/MacOS/Finder; cat $M/MacOS/Finder
kill -TERM \$(pgrep -x Finder | head -1); sleep 45; pgrep -x Finder"
N="${N:-6}"
for it in $(seq 1 $N); do
P=$(g 'pgrep -x Finder | head -1')
echo "== run $it Finder $P"
g "rm -f /root/co.log; (cd /root; nohup dtrace -s co.d $P > /root/co.log 2>&1 &) ; sleep 3"
"$D/drag-once.sh" > /tmp/drag-once.out 2>&1; cat /tmp/drag-once.out | cut -c1-300
g 'pkill dtrace; sleep 3'
mkdir -p "$D/../out/last-trace"
if grep -q DIED /tmp/drag-once.out; then
  g 'cat /root/co.log' > "$D/../out/last-trace/co.log"; cp /tmp/drag-once.out "$D/../out/last-trace/drag-once.out"
  ls -la "$D/../out/last-trace/co.log"; break
fi
sleep 5
done
