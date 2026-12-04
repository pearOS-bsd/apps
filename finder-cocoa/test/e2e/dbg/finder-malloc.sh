#!/bin/bash
# finder-malloc.sh "MallocVars": Finder started by hand with malloc debugging (launchd stopped), then s12 once; shows the result. Holds the lock (call under flock).
MV="$1"
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
ssh $K -p 2224 root@localhost 'sh -s' <<EOT
P=\$(pgrep -x Finder | head -1)
ENVV=\$(procstat -e \$P | tail -1 | sed 's/^ *[0-9]* *Finder *//')
echo "\$ENVV" > /root/finder.env
L=\$(pgrep -f "^/usr/libexec/launchd /System/Library/LaunchAgents")
kill -STOP \$L; echo \$L > /root/launchd.pid
kill -TERM \$P; sleep 4
cat > /root/run-finder.sh <<EOS
cd /
exec env -i \$ENVV $MV /System/Library/CoreServices/Finder.app/Contents/MacOS/Finder > /tmp/Finder.log 2>&1
EOS
chmod 755 /root/run-finder.sh
touch /tmp/finder-debug; chmod 666 /tmp/finder-debug
su alex -c 'nohup sh /root/run-finder.sh > /dev/null 2>&1 &'
sleep 30; pgrep -x Finder
EOT
SLOWN=12 SLOWS=5 SLOWD=10 SLOWE=30 "$(dirname "$0")/drag-once.sh"
ssh $K -p 2224 root@localhost 'grep -n -i "malloc\|checksum\|corrupt" /tmp/Finder.log | head -10 | cut -c1-300; true'
ssh $K -p 2224 root@localhost 'kill -CONT $(cat /root/launchd.pid); pkill -x Finder; sleep 1; pgrep -x Finder'
