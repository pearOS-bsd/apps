#!/bin/sh
# lib.sh: shared helpers for the Finder end-to-end tests (source it).  Environment: E2E_SSHPORT (2224), E2E_VNC (5909), E2E_OUT (screenshot dir), E2E_KEY
E2E_DIR=$(cd "$(dirname "${BASH_SOURCE:-$0}")" && pwd)
: "${E2E_SSHPORT:=2224}" "${E2E_VNC:=5909}" "${E2E_KEY:=$HOME/fbsd-vm/id_ed25519}" "${E2E_VMDIR:=$HOME/.pear/dyldvm}"
: "${E2E_OUT:=$E2E_DIR/out/$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$E2E_OUT"
export VNC_PORT=$E2E_VNC
SSHK="-i $E2E_KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10 -o ServerAliveInterval=20"
# g CMD...: run a command in the guest as root (stdin closed)
g() { timeout 90 ssh $SSHK -p "$E2E_SSHPORT" root@localhost "$@" < /dev/null; }
# ga CMD: run as alex
ga() { g "su alex -c '$*'"; }
V() { python3 "$E2E_DIR/vncctl.py" "$@"; }
# shot NAME: screenshot into $E2E_OUT/NAME.png
shot() { V shot "$E2E_OUT/$1.png"; }
# px X Y: print "R G B" of a pixel of the current screen
px() { python3 -I -c "
import sys,subprocess
sys.path.insert(0,'$E2E_DIR')
import vncctl
v=vncctl.VNC($E2E_VNC); im=v.frame(); print(*im.getpixel(($1,$2)))"; }
# ensure_ssh: start sshd in the guest over the serial console when ssh refuses
ensure_ssh() {
	g true 2>/dev/null && return 0
	PUB="$(awk '{print $1" "$2}' "$E2E_KEY.pub")"
	python3 -I "$E2E_DIR/ser.py" "$E2E_VMDIR/serial.sock" "" "alex" "pear" "su -" "echo '$PUB' > /var/run/k.pub; ssh-keygen -q -t ed25519 -N '' -f /var/run/hk; mkdir -p /var/empty; /usr/sbin/sshd -h /var/run/hk -o AuthorizedKeysFile=/var/run/k.pub -o PermitRootLogin=yes -o UsePAM=yes -o StrictModes=no -o PidFile=/var/run/sshd_t.pid" > /dev/null 2>&1
	sleep 3; g true
}
# gs: run the script on stdin in the guest as root with /bin/sh (root's login shell is zsh)
gs() { timeout 120 ssh $SSHK -p "$E2E_SSHPORT" root@localhost sh -s; }
