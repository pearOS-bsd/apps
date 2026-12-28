#!/bin/bash
# vmboot.sh: (re)boot the GPU test VM (pearOS ISO + virgl GPU, VNC :9 = 127.0.0.1:5909, ssh 2226), sign in as alex over the
# keyboard of the VM, start sshd over the serial console, and put the Finder under test back.  Use it only when the VM is dead
# (the window server stops taking new clients, the screen stays frozen): everything the ISO does not hold is lost (/System edits).
#   ISO=...  CACHE=...  FINDER=/path/to/Finder (built Cocoa Finder, copied to the guest after boot; optional)
# The display is "-display egl-headless" plus "-vnc"; run-vm.sh of the iso repo has no -vnc, so a copy with it is made in $WORK.
D=${E2E_VMDIR:-$HOME/.pear/rbvm}; ISO=${ISO:-$(ls -t $HOME/.pear/isotest/d?.iso 2>/dev/null | head -1)}; CACHE=${CACHE:-$HOME/.pear/isotest/cache.img}
E2E_DIR=$(cd "$(dirname "$0")" && pwd); K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
RUN=$D/run-vm-vnc.sh; sed 's|-monitor unix:|-vnc 127.0.0.1:11 -monitor unix:|' "$HOME/pearOS/iso/tools/run-vm.sh" > "$RUN"
python3 -I "$E2E_DIR/mon.py" "$D/monitor.sock" quit >/dev/null 2>&1; sleep 8; rm -f "$D/vars.fd" "$D/serial.sock" "$D/monitor.sock"
# the VM is down now: put the fonts that macdeps/fonts.sh took from the Mac (Keyboard.ttf = the key glyphs of the menus, Apple Symbols ...) into the cache disk (never while a VM uses it); FONTS=dir overrides, FONTS=none skips
FONTS=${FONTS:-$HOME/.pear/macdeps-fonts}; [ "$FONTS" != none ] && [ -d "$FONTS" ] && mcopy -o -i "$CACHE" "$FONTS"/* ::/Fonts/ 2>&1 | tail -2
# the Quick Look programs (macdeps/framework-resources.sh output: the *.qldisplay display bundles, QuickLookUIService, ViewBridgeAuxiliary ...): a cache disk without them gives "Can't load Display Bundles" in the panel (s20) and blank previews; MACFW=dir overrides, MACFW=none skips
MACFW=${MACFW:-$HOME/.pear/macdeps-fw}
if [ "$MACFW" != none ] && [ -d "$MACFW/System" ] && ! mdir -i "$CACHE" ::System/Library/Frameworks/QuickLookUI.framework/PlugIns/Text.qldisplay/Contents/MacOS/Text >/dev/null 2>&1; then
	echo "vmboot: the cache disk has no Quick Look programs, copying $MACFW into it"; mcopy -s -o -i "$CACHE" "$MACFW/System" "$MACFW/usr" ::/ 2>&1 | tail -2
fi
screen -dmS rbvm bash -c "cd $HOME/pearOS/iso && GL=1 WORK=$D SSH_KEY=$HOME/fbsd-vm/id_ed25519.pub SSHPORT=2226 SMBIOS=wsbsd-gl RAM=16384 CPUS=8 DISPLAY_OPT=egl-headless sh $RUN $ISO $CACHE > $D/qemu.out 2>&1"
sleep 200; for k in p e a r ret; do python3 -I "$E2E_DIR/mon.py" "$D/monitor.sock" "sendkey $k"; done; sleep 55
. "$E2E_DIR/lib.sh"; ensure_ssh || { echo "no ssh"; exit 1; }
if [ -n "$FINDER" ]; then
	scp -q $K -P 2226 "$FINDER" root@localhost:/tmp/Finder.cocoa && ssh $K -p 2226 root@localhost 'F=/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder; rm -f $F; cp /tmp/Finder.cocoa $F; chmod 755 $F; kill -9 $(pgrep -x Finder); sleep 40; pgrep -x Finder' < /dev/null
fi
