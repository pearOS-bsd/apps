#!/bin/bash
# deploy-pbs.sh PBS [RESTRICTIONS.plist]: put the Services menu server (d/darwin/pbs) into the running GPU VM without a reboot, the way the ISO has it after the
# next build: the job com.apple.pbs (d/darwin/pbs/launchd) joins the launchd jobs of the image, the program is /tmp/big/pbs (the image is read-only: the jobs
# directory is a nullfs copy with the one job more, the program a file of /tmp/big).  The launchd of the stack reads its jobs only at its start, so the stack is
# restarted in ONE go (deploy-stack.sh: the session of every other worker dies, the login password is typed over the monitor).  Run under flock /tmp/glvm.lock:
#   flock -w 1800 /tmp/glvm.lock bash deploy-pbs.sh ./pbs [com.apple.NSServicesRestrictions.plist]
# RESTRICTIONS: the Mac's /System/Library/CoreServices/com.apple.NSServicesRestrictions.plist (macdeps/system-resources.sh puts it on the cache disk of the next
# image; it is Apple's file and not in any repository), copied into /System/Library/CoreServices of the VM (a tmpfs copy: gone at the next boot).
# A reboot brings the ISO's files back: deploy again after one.
PBS=${1:?pbs binary}; RES=$2; SVC=$3      # SVC: a directory with the Mac's System/Library/Services files (Info.plist, ServicesMenu.strings: macdeps/system-resources.sh), put into the VM's /System/Library/Services
D_DIR=${D_DIR:-$(cd "$(dirname "$0")/../../../../.." && pwd)/d}
E2E_DIR=$(cd "$(dirname "$0")/.." && pwd)
PLIST=${PLIST:-$(ls "$D_DIR"/darwin/pbs/launchd/com.apple.pbs.plist ~/.pear/glass/wt-pbs-d/darwin/pbs/launchd/com.apple.pbs.plist 2>/dev/null | head -1)}
[ -f "$PLIST" ] || { echo "no com.apple.pbs.plist (PLIST=)"; exit 1; }
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
scp -q $K -P 2224 "$PBS" root@localhost:/root/pbs.new || exit 1
sed 's,/usr/libexec/pearos/pbs,/tmp/big/pbs,' "$PLIST" > /tmp/com.apple.pbs.plist.$$ && scp -q $K -P 2224 /tmp/com.apple.pbs.plist.$$ root@localhost:/root/com.apple.pbs.plist.new; rm -f /tmp/com.apple.pbs.plist.$$
[ -n "$RES" ] && { scp -q $K -P 2224 "$RES" root@localhost:/root/NSServicesRestrictions.new || exit 1; }
[ -n "$SVC" ] && { ( cd "$SVC" && find . -type f \( -name Info.plist -o -path "*/en.lproj/*" -o -path "*/English.lproj/*" -o -path "*/en_US.lproj/*" \) | tar cf - -T - ) | ssh $K -p 2224 root@localhost 'tar xf - -C /System/Library/Services && echo services files in' ; }
ssh $K -p 2224 root@localhost "RES=${RES:+1} sh -s" <<'EOT'
J=/usr/libexec/pearos/jobs
umount $J 2>/dev/null
rm -rf /root/pbs-jobs; mkdir -p /root/pbs-jobs && cp $J/*.plist /root/pbs-jobs/ && cp /root/com.apple.pbs.plist.new /root/pbs-jobs/com.apple.pbs.plist && mount -t nullfs /root/pbs-jobs $J && ls $J | wc -l
mkdir -p /tmp/big; cp /root/pbs.new /tmp/big/pbs; chmod 755 /tmp/big/pbs; md5 -q /tmp/big/pbs
[ -n "$RES" ] && { cp /root/NSServicesRestrictions.new /System/Library/CoreServices/com.apple.NSServicesRestrictions.plist; ls -la /System/Library/CoreServices/com.apple.NSServicesRestrictions.plist; }
rm -f /tmp/big/pbs.test
EOT
bash "$E2E_DIR/dbg/deploy-stack.sh"
