#!/bin/bash
# deploy-all.sh [ART]: put every glass/all artefact onto a freshly booted GPU VM, the way macdeps and iso ship them, in ONE restart of the stack (repeatable: running it twice gives the same state).
# Run on the laptop under flock /tmp/glvm.lock (the session of every other worker dies):   flock -w 1800 /tmp/glvm.lock bash deploy-all.sh ~/.pear/glass/merger4/bin
#
# ART (a directory built from glass/all on the build VM, see docs/development/FINDER-PIXEL-DIFF.md 'Integration, fourth wave'):
#   Finder NotificationCenter Spotlight          apps/{finder,notificationcenter,spotlight}-cocoa build-bsd.sh (Finder with FC_SDK=26.0, no in-process tiling: the agent is the tiling server)
#   Dock (optional)                              apps/dock-cocoa build-bsd.sh output (full screen and minimize services); without it the image's Dock stays
#   WindowManager.app/                           apps/windowmanager-cocoa build-bsd.sh output (job com.apple.WindowManager.tiling, launchd/ of that directory)
#   WindowServer wsbridge                        WindowServer `gmake full`, d/darwin/wsbridge
#   pbs                                          d/darwin/pbs build.sh (job com.apple.pbs, d/darwin/pbs/launchd)
#   dyld CoreGlyphs.car darwinator.ko            dyld (DYLD_VERSIONMAP_EXTRA=1 tools/sdk/build-dyld.sh), glyphs repository, darwinator module
# RES (default ART/../res): the files macdeps takes from the owner's Mac (never in a repository): DL.Assets.car (DesignLibrary.framework), Services.loctable (AppKit), QLUI.Assets.car (QuickLookUI),
#   com.apple.NSServicesRestrictions.plist, svc/ (/System/Library/Services: Info.plist and ServicesMenu.strings of the bundles)
# The image is read-only: programs are nullfs-mounted over the image's files (sources in /root, a 12 GB tmpfs; /tmp of the guest is 20 MB: nothing big goes there), the framework resources go into the
# writable /System/Library copy (macdeps puts them on the cache disk of an image; here the VM has the older cache disk).  A reboot brings the ISO back: run this again after one.
ART=${1:-$HOME/.pear/glass/merger4/bin}; RES=${RES:-$ART/../res}
E2E_DIR=$(cd "$(dirname "$0")/.." && pwd)
K="-i $HOME/fbsd-vm/id_ed25519 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=10"
D=${E2E_VMDIR:-$HOME/.pear/dyldvm}
G() { ssh $K -p 2224 root@localhost "$@"; }
for f in Finder NotificationCenter Spotlight WindowServer wsbridge pbs dyld CoreGlyphs.car darwinator.ko WindowManager.app/Contents/MacOS/WindowManager; do [ -f "$ART/$f" ] || { echo "missing $ART/$f"; exit 1; }; done
for f in DL.Assets.car Services.loctable QLUI.Assets.car com.apple.NSServicesRestrictions.plist svc; do [ -e "$RES/$f" ] || { echo "missing $RES/$f"; exit 1; }; done
JOBS=${JOBS:-$(cd "$(dirname "$0")/../../../.." && pwd)}      # apps checkout (the launchd job of the tiling agent)
TILING=$JOBS/windowmanager-cocoa/launchd/com.apple.WindowManager.tiling.plist
PBSJOB=${PBSJOB:-$(ls "$JOBS/../d/darwin/pbs/launchd/com.apple.pbs.plist" "$HOME/.pear/glass/wt-merger4-d/darwin/pbs/launchd/com.apple.pbs.plist" "$HOME/pearOS/d/darwin/pbs/launchd/com.apple.pbs.plist" 2>/dev/null | head -1)}      # d/darwin/pbs/launchd
[ -f "$TILING" ] && [ -f "$PBSJOB" ] || { echo "no job plists ($TILING, $PBSJOB)"; exit 1; }
echo "guest /tmp before: $(G 'df -k /tmp | tail -1')"
G 'rm -rf /root/mg4; mkdir -p /root/mg4/res /root/mg4/WindowManager.app/Contents/MacOS'
for f in Finder NotificationCenter Spotlight WindowServer wsbridge pbs dyld CoreGlyphs.car darwinator.ko; do scp -q $K -P 2224 "$ART/$f" root@localhost:/root/mg4/$f || exit 1; done
# bisecting: FINDER_BIN / WS_BIN replace the artefact of that name; NO_WM=1 leaves the tiling agent's job out (the Finder's in-process tiling is then the only one)
[ -n "$FINDER_BIN" ] && scp -q $K -P 2224 "$FINDER_BIN" root@localhost:/root/mg4/Finder
[ -n "$WS_BIN" ] && scp -q $K -P 2224 "$WS_BIN" root@localhost:/root/mg4/WindowServer
[ -f "$ART/Dock" ] && scp -q $K -P 2224 "$ART/Dock" root@localhost:/root/mg4/Dock
scp -q $K -P 2224 "$ART/WindowManager.app/Contents/MacOS/WindowManager" root@localhost:/root/mg4/WindowManager.app/Contents/MacOS/WindowManager
scp -q $K -P 2224 "$ART/WindowManager.app/Contents/Info.plist" root@localhost:/root/mg4/WindowManager.app/Contents/Info.plist
for f in DL.Assets.car Services.loctable QLUI.Assets.car com.apple.NSServicesRestrictions.plist; do scp -q $K -P 2224 "$RES/$f" root@localhost:/root/mg4/res/$f || exit 1; done
( cd "$RES/svc" && tar cf - . ) | G 'mkdir -p /root/mg4/res/svc && tar xf - -C /root/mg4/res/svc'
sed 's,/usr/libexec/pearos/pbs,/tmp/big/pbs,' "$PBSJOB" | G 'cat > /root/mg4/com.apple.pbs.plist'
sed 's,/usr/libexec/pearos/WindowManager.app/,/tmp/big/WindowManager.app/,' "$TILING" | G 'cat > /root/mg4/com.apple.WindowManager.tiling.plist'
G "NO_WM=$NO_WM sh -s" <<'EOT'
M=/root/mg4
/usr/libexec/pearos/boot/macdesktop onestop >/dev/null 2>&1; /usr/libexec/pearos/boot/wsbsd_macstack onestop >/dev/null 2>&1
pkill -9 -f 'boot/macdesktop' 2>/dev/null; pkill -9 -f 'boot/wsbsd_macstack' 2>/dev/null
for r in 1 2 3; do for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ /usr/sbin/notifyd WindowServer /tmp/wm-stub /root/wmtest/ /root/mg; do pkill -9 -f "$p" 2>/dev/null; done; sleep 2; done
# leftovers of other deployments: every nullfs mount whose source is a file under /root (Dock, WindowManager, Finder ... of hand-deployed tests) goes; the image's own files are back under them
mount | awk '$1 ~ /^\/root\// { print $3 }' | sort -r | while read -r m; do umount -f "$m" 2>/dev/null && echo "unmounted $m"; done
# a clean /tmp: the leftovers of earlier sessions (test binaries, dumps, logs)
rm -rf /tmp/layerdump-*.txt /tmp/Finder.cocoa /tmp/Finder.* /tmp/dyld.* /tmp/*.Assets.car /tmp/crash-prev-finder /tmp/lv-prev-finder /tmp/gaps.prevsrc /tmp/parity.prevsrc /tmp/imgprobe.txt /tmp/kinds.txt /tmp/finder-nav.txt /tmp/finder-frame /tmp/finder-oslog 2>/dev/null
: > /tmp/SystemUIServer.log; : > /tmp/Terminal.log
# 1. the darwinator module of glass/all (the ISO has the older one): unload by id (the stack is down), load, the two switches the ISO's rc sets
if [ ! -f $M/../mg4.ko.md5 ] || [ "$(cat $M/../mg4.ko.md5)" != "$(md5 -q $M/darwinator.ko)" ]; then
	KID() { kldstat | awk '/darwinator/ { print $1 }'; }
	for r in 1 2 3 4 5; do kldunload -i $(KID) 2>&1 && break; sleep 3; for p in /sbin/launchd /usr/libexec/ /System/ /tmp/big/ WindowServer; do pkill -9 -f "$p" 2>/dev/null; done; done
	kldload $M/darwinator.ko 2>&1; sysctl kern.darwinator.dyld=1 kern.darwinator.two_volumes=2 >/dev/null
	md5 -q $M/darwinator.ko > $M/../mg4.ko.md5
fi
kldstat | grep darwinator
# 2. dyld with the extended version map (the glass path): a new file, not a write into the mapped one
rm -f /usr/lib/dyld; cp $M/dyld /usr/lib/dyld; chmod 755 /usr/lib/dyld; md5 -q /usr/lib/dyld
# 3. framework resources of the owner's Mac (macdeps/framework-resources.sh): DesignLibrary Assets.car (both resource directories), AppKit Services.loctable, QuickLookUI Assets.car (the three copies)
DL=/System/Library/PrivateFrameworks/DesignLibrary.framework; for d in $DL/Versions/A/Resources $DL/Resources; do mkdir -p $d; cp $M/res/DL.Assets.car $d/Assets.car; chmod 644 $d/Assets.car; done
A=/System/Library/Frameworks/AppKit.framework; for d in Versions/C/Resources Resources Versions/Current/Resources; do [ -d $A/$d ] && cp $M/res/Services.loctable $A/$d/Services.loctable; done
QL=/System/Library/Frameworks/QuickLookUI.framework; QQ=/System/Library/Frameworks/Quartz.framework/Versions/A/Frameworks/QuickLookUI.framework
for d in $QL/Resources $QL/Versions/A/Resources $QQ/Resources $QQ/Versions/A/Resources; do [ -d $d ] && cp $M/res/QLUI.Assets.car $d/Assets.car && chmod 644 $d/Assets.car; done
md5 -q $M/res/DL.Assets.car $DL/Resources/Assets.car $DL/Versions/A/Resources/Assets.car $M/res/QLUI.Assets.car $QL/Resources/Assets.car $A/Versions/C/Resources/Services.loctable
# 4. the Services menu: pbs (the job joins the jobs of the image: a nullfs copy of the jobs directory with the two jobs more; the programs sit in /tmp/big, a tmpfs the user can read) and its data
#    (macdeps/system-resources.sh: NSServicesRestrictions and the service bundles' Info.plist / ServicesMenu.strings)
mkdir -p /tmp/big; cp $M/pbs /tmp/big/pbs; chmod 755 /tmp/big/pbs
rm -rf /tmp/big/WindowManager.app; cp -R $M/WindowManager.app /tmp/big/WindowManager.app; chmod 755 /tmp/big/WindowManager.app/Contents/MacOS/WindowManager
cp $M/res/com.apple.NSServicesRestrictions.plist /System/Library/CoreServices/com.apple.NSServicesRestrictions.plist
mkdir -p /System/Library/Services; ( cd $M/res/svc && tar cf - . ) | tar xf - -C /System/Library/Services
J=/usr/libexec/pearos/jobs; while mount | grep -q " on $J "; do umount -f $J 2>/dev/null || break; done
rm -rf /root/jobs4; mkdir -p /root/jobs4 && cp $J/*.plist /root/jobs4/ && cp $M/com.apple.pbs.plist /root/jobs4/ && { [ -n "$NO_WM" ] || cp $M/com.apple.WindowManager.tiling.plist /root/jobs4/; } && mount -t nullfs /root/jobs4 $J && ls $J | wc -l
# 5. window server and its Mach front, the programs of the Cocoa side, the glyph catalogue
W=/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer
rm -f $W; cp $M/WindowServer $W; chmod 755 $W; md5 -q $W
mnt() { # mnt SRC DST: nullfs over an image file, replacing an earlier mount
	while mount | grep -q " on $2 "; do umount -f $2 2>/dev/null || break; done
	chmod 755 $1; mount -t nullfs $1 $2 && echo "$(md5 -q $2) $2"; }
mnt $M/wsbridge /usr/libexec/pearos/wsbridge
mnt $M/Finder /System/Library/CoreServices/Finder.app/Contents/MacOS/Finder
[ -f $M/Dock ] && mnt $M/Dock /System/Library/CoreServices/Dock.app/Contents/MacOS/Dock
mnt $M/NotificationCenter /usr/libexec/pearos/NotificationCenter.app/Contents/MacOS/NotificationCenter
mnt $M/Spotlight /usr/libexec/pearos/Spotlight.app/Contents/MacOS/Spotlight
mnt $M/CoreGlyphs.car /usr/share/pearos/glyphs/CoreGlyphs.car; chmod 644 $M/CoreGlyphs.car
touch /tmp/ca-defer
# 6. keep the guest's 20 MB /tmp small: a cleaner removes layer dumps older than 3 minutes and cuts logs above 1 MB (inode kept)
cat > /root/mg4/cleaner.sh <<'EOC'
while :; do
	find /tmp -maxdepth 1 -name 'layerdump-*.txt' -mmin +3 -delete 2>/dev/null
	for f in /tmp/*.log /tmp/Finder.log; do [ -f "$f" ] && [ "$(stat -f %z "$f")" -gt 1000000 ] && { tail -c 200000 "$f" > /root/mg4/cut.tmp; cat /root/mg4/cut.tmp > "$f"; }; done
	sleep 20
done
EOC
pkill -f /root/mg4/cleaner.sh 2>/dev/null; (nohup sh /root/mg4/cleaner.sh >/dev/null 2>&1 &)
(/usr/libexec/pearos/boot/wsbsd_macstack onestart; /usr/libexec/pearos/boot/macdesktop onestart) >/root/deploy-all.log 2>&1 &
EOT
sleep 75
for k in p e a r ret; do python3 -I "$E2E_DIR/mon.py" "$D/monitor.sock" "sendkey $k"; done
up=0; for i in $(seq 1 60); do sleep 5; G 'pgrep -x Finder >/dev/null && pgrep -x Dock >/dev/null' 2>/dev/null && { up=1; echo "session up after $((i * 5)) s"; break; }; done
[ $up = 1 ] || { echo "no Finder and Dock after the login"; exit 1; }
sleep 30
G 'mount | grep nullfs | grep -v "^/tmp/big" | cut -c1-150; pgrep -lx Finder Dock pbs WindowManager NotificationCenter Spotlight; df -k /tmp | tail -1; md5 -q /usr/lib/dyld /System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/Resources/WindowServer'
