#!/bin/sh
# deploy-ko.sh KO: swap the darwinator module of the running GPU VM without a reboot (MENUS.md 12). Run on the laptop.
KO=${1:?}
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
scp -q $K -P 2224 "$KO" root@localhost:/root/darwinator.ko.new || exit 1
ssh $K -p 2224 root@localhost 'sh -s' <<'EOT'
sysctl kern.darwinator > /root/dz-sysctl.txt 2>&1
service macdesktop onestop >/dev/null 2>&1; service wsbsd_macstack onestop >/dev/null 2>&1
for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wm-stub; do pkill -9 -f "$p" 2>/dev/null; done
sleep 3
kldunload darwinator 2>&1 || { sleep 3; pkill -9 -f /System/; kldunload darwinator 2>&1; }
kldload /root/darwinator.ko.new 2>&1
sysctl kern.darwinator.dyld=1 kern.darwinator.two_volumes=2 >/dev/null
kldstat | grep darwinator
(service wsbsd_macstack onestart; service macdesktop onestart) >/root/deploy-ko.log 2>&1 &
EOT
