#!/bin/bash
# deploy-ws.sh WINDOWSERVER: swap the window server of the running GPU VM without a reboot (MENUS.md 12 / FINDER-PIXEL-DIFF.md), then type the password
# at the login window over the VM's monitor (a click first would be lost).  Run on the laptop, under flock /tmp/glvm.lock (the session of every other worker dies).
# A reboot (or the harness's reboot_vm) brings the ISO's window server back: deploy again after one.
WS=${1:?WindowServer binary}
E2E_DIR=$(cd "$(dirname "$0")/.." && pwd)
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
D=${E2E_VMDIR:-$HOME/.pear/dyldvm}
scp -q $K -P 2224 "$WS" root@localhost:/root/WindowServer.new || exit 1
ssh $K -p 2224 root@localhost 'sh -s' <<'EOT'
service macdesktop onestop >/dev/null 2>&1; service wsbsd_macstack onestop >/dev/null 2>&1
for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wm-stub; do pkill -9 -f "$p" 2>/dev/null; done
sleep 3
W=/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer
rm -f $W; cp /root/WindowServer.new $W; chmod 755 $W; md5 -q $W
(service wsbsd_macstack onestart; service macdesktop onestart) >/root/deploy-ws.log 2>&1 &
EOT
sleep 75
for k in p e a r ret; do python3 -I "$E2E_DIR/mon.py" "$D/monitor.sock" "sendkey $k"; done
for i in $(seq 1 40); do sleep 5; ssh $K -p 2224 root@localhost 'pgrep -x Finder >/dev/null && pgrep -x Dock >/dev/null' 2>/dev/null && { echo "session up after $((i * 5)) s"; exit 0; }; done
echo "no Finder and Dock after the login"; exit 1
