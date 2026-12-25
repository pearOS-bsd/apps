#!/bin/sh
# deploy-ko.sh KO: swap the darwinator module of the running GPU VM without a reboot (MENUS.md 12). Run on the laptop.
KO=${1:?}
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
scp -q $K -P 2224 "$KO" root@localhost:/root/darwinator.ko.new || exit 1
ssh $K -p 2224 root@localhost 'sh -s' <<'EOT'
sysctl kern.darwinator > /root/dz-sysctl.txt 2>&1
/usr/libexec/pearos/boot/macdesktop onestop >/dev/null 2>&1; /usr/libexec/pearos/boot/wsbsd_macstack onestop >/dev/null 2>&1
# repeated swaps leave supervisors of the stack (macdesktop onestart ...) that start the programs again while we kill them: they go first
pkill -9 -f 'boot/macdesktop' 2>/dev/null; pkill -9 -f 'boot/wsbsd_macstack' 2>/dev/null
for r in 1 2 3; do for p in launchd-mach /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wm-stub /root/wmtest/; do pkill -9 -f "$p" 2>/dev/null; done; sleep 2; done
# the module is a file called darwinator.ko (the ISO's) or darwinator.ko.new (an earlier swap): unload by id
KID() { kldstat | awk '/darwinator/ { print $1 }'; }
for r in 1 2 3 4 5; do kldunload -i $(KID) 2>&1 && break; sleep 3; pkill -9 -f 'boot/macdesktop'; for p in launchd-mach /usr/libexec/ /System/ /tmp/big/ WindowServer /root/wmtest/; do pkill -9 -f "$p" 2>/dev/null; done; done
kldload /root/darwinator.ko.new 2>&1
sysctl kern.darwinator.dyld=1 kern.darwinator.two_volumes=2 >/dev/null
kldstat | grep darwinator
(/usr/libexec/pearos/boot/wsbsd_macstack onestart; /usr/libexec/pearos/boot/macdesktop onestart) >/root/deploy-ko.log 2>&1 &
EOT
