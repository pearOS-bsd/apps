#!/bin/bash
# deploy-stack.sh [WS=window server] [DOCK=Dock binary] [CC=ControlCenter binary] [LSD=launchservicesd binary] [LAUNCHD=Mach launchd of d] [GLYPHS=CoreGlyphs.car]: swap any of the three in the running GPU VM in ONE restart of the stack, then type the password at
# the login window over the VM's monitor.  Same recipe as deploy-ws.sh / deploy-dock.sh (read their headers); the ControlCenter app is copied to a tmpfs directory and nullfs-mounted over
# /usr/libexec/pearos/ControlCenter.app (the image is read-only).  Run under flock /tmp/glvm.lock.  A reboot brings the ISO's binaries back: deploy again after one.
#   WS=./WindowServer DOCK=./Dock CC=./ControlCenter flock /tmp/glvm.lock bash deploy-stack.sh
E2E_DIR=$(cd "$(dirname "$0")/.." && pwd)
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
D=${E2E_VMDIR:-$HOME/.pear/dyldvm}
[ -n "$WS" ] && { scp -q $K -P 2224 "$WS" root@localhost:/root/WindowServer.new || exit 1; }
[ -n "$DOCK" ] && { scp -q $K -P 2224 "$DOCK" root@localhost:/root/Dock.new || exit 1; }
[ -n "$CC" ] && { scp -q $K -P 2224 "$CC" root@localhost:/root/ControlCenter.new || exit 1; }
[ -n "$GLYPHS" ] && { scp -q $K -P 2224 "$GLYPHS" root@localhost:/root/CoreGlyphs.new || exit 1; }
[ -n "$LAUNCHD" ] && { scp -q $K -P 2224 "$LAUNCHD" root@localhost:/root/launchd.new || exit 1; }
[ -n "$LSD" ] && { scp -q $K -P 2224 "$LSD" root@localhost:/root/launchservicesd.new || exit 1; }
ssh $K -p 2224 root@localhost "WS=${WS:+1} DOCK=${DOCK:+1} CC=${CC:+1} LSD=${LSD:+1} LAUNCHD=${LAUNCHD:+1} GLYPHS=${GLYPHS:+1} sh -s" <<'EOT'
/usr/libexec/pearos/boot/macdesktop onestop >/dev/null 2>&1; /usr/libexec/pearos/boot/wsbsd_macstack onestop >/dev/null 2>&1
for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wm-stub; do pkill -9 -f "$p" 2>/dev/null; done
sleep 3
if [ -n "$WS" ]; then W=/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer; rm -f $W; cp /root/WindowServer.new $W; chmod 755 $W; md5 -q $W; fi
if [ -n "$DOCK" ]; then W=/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock; rm -f $W; cp /root/Dock.new $W; chmod 755 $W; md5 -q $W; fi
if [ -n "$GLYPHS" ]; then A=/usr/share/pearos/glyphs/CoreGlyphs.car; umount $A 2>/dev/null; mkdir -p /tmp/big; cp /root/CoreGlyphs.new /tmp/big/CoreGlyphs.car; mount -t nullfs /tmp/big/CoreGlyphs.car $A && md5 -q $A; fi
if [ -n "$LSD" ]; then A=/usr/libexec/pearos/launchservicesd; umount $A 2>/dev/null; cp /root/launchservicesd.new /tmp/big/launchservicesd.new 2>/dev/null || { mkdir -p /tmp/big; cp /root/launchservicesd.new /tmp/big/launchservicesd.new; }; chmod 755 /tmp/big/launchservicesd.new; mount -t nullfs /tmp/big/launchservicesd.new $A && md5 -q $A; fi
if [ -n "$LAUNCHD" ]; then A=/sbin/launchd; umount $A 2>/dev/null; mkdir -p /tmp/big; cp /root/launchd.new /tmp/big/launchd.new; chmod 755 /tmp/big/launchd.new; mount -t nullfs /tmp/big/launchd.new $A && md5 -q $A; fi
if [ -n "$CC" ]; then
	A=/usr/libexec/pearos/ControlCenter.app; umount $A 2>/dev/null; rm -rf /tmp/big/ccapp; mkdir -p /tmp/big/ccapp && cp -R $A/. /tmp/big/ccapp/ && cp /root/ControlCenter.new /tmp/big/ccapp/Contents/MacOS/ControlCenter && chmod 755 /tmp/big/ccapp/Contents/MacOS/ControlCenter && mount -t nullfs /tmp/big/ccapp $A && md5 -q $A/Contents/MacOS/ControlCenter
fi
(/usr/libexec/pearos/boot/wsbsd_macstack onestart; /usr/libexec/pearos/boot/macdesktop onestart) >/root/deploy-stack.log 2>&1 &
EOT
sleep 75
for k in p e a r ret; do python3 -I "$E2E_DIR/mon.py" "$D/monitor.sock" "sendkey $k"; done
for i in $(seq 1 40); do sleep 5; ssh $K -p 2224 root@localhost 'pgrep -x Finder >/dev/null && pgrep -x Dock >/dev/null' 2>/dev/null && { echo "session up after $((i * 5)) s"; exit 0; }; done
echo "no Finder and Dock after the login"; exit 1
