#!/bin/sh
# finder-switch.sh: which Finder runs on the Mac VM.
#   sh finder-switch.sh ours     the Cocoa Finder (~/fc/Finder.app, built by fcmac.sh) runs as THE Finder: Apple's launchd job
#                                com.apple.Finder is booted out and a job with the same label and bundle id com.apple.finder
#                                (KeepAlive) starts our binary; the Dock's Finder tile, Launch Services and Apple Events reach it by that identity
#   sh finder-switch.sh real     back to Apple's Finder (our job removed, Apple's job bootstrapped and kicked)
#   sh finder-switch.sh status
# Nothing under /System is touched (the volume is a sealed snapshot): Finder.app there stays as it is; a copy is kept in ~/Finder.original.app.
# `ours` also (a) signs ~/fc/Finder.app ad hoc with the real Finder's entitlements (AMFI is relaxed on the VM), (b) writes the TCC rows that
# let com.apple.finder read Desktop / Documents / Downloads and drive the accessibility API (csreq NULL: a rebuilt binary is accepted).
M() { ssh -p ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=15 alex@localhost "$@"; }
case "$1" in
ours) M 'set -e
[ -d ~/Finder.original.app ] || cp -R /System/Library/CoreServices/Finder.app ~/Finder.original.app
[ -s ~/finder-ents.plist ] || codesign -d --entitlements :- /System/Library/CoreServices/Finder.app/Contents/MacOS/Finder > ~/finder-ents.plist 2>/dev/null || true
if [ -s ~/finder-ents.plist ]; then codesign --force -s - --entitlements ~/finder-ents.plist ~/fc/Finder.app 2>&1 | tail -1; else codesign --force -s - ~/fc/Finder.app; fi
for S in kTCCServiceSystemPolicyDesktopFolder kTCCServiceSystemPolicyDocumentsFolder kTCCServiceSystemPolicyDownloadsFolder kTCCServiceSystemPolicyAllFiles kTCCServiceSystemPolicyRemovableVolumes kTCCServiceSystemPolicyNetworkVolumes kTCCServiceAccessibility kTCCServiceListenEvent kTCCServicePostEvent kTCCServiceScreenCapture; do
  echo pear | sudo -S -p "" sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "insert or ignore into access (service,client,client_type,auth_value,auth_reason,auth_version,flags) values (\"$S\",\"com.apple.finder\",0,2,4,1,0); update access set csreq=NULL, auth_value=2 where client=\"com.apple.finder\" and service=\"$S\";" 2>/dev/null || true
done
echo pear | sudo -S -p "" killall tccd 2>/dev/null || true
cat > /tmp/com.apple.Finder.ours.plist <<EOF2
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>Label</key><string>com.apple.Finder</string><key>Program</key><string>/Users/alex/fc/Finder.app/Contents/MacOS/Finder</string>
<key>CFBundleIdentifier</key><string>com.apple.finder</string><key>POSIXSpawnType</key><string>App</string>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/><key>ThrottleInterval</key><integer>2</integer>
<key>StandardErrorPath</key><string>/tmp/finder-cocoa.err</string><key>StandardOutPath</key><string>/tmp/finder-cocoa.out</string></dict></plist>
EOF2
launchctl bootout gui/501/com.apple.Finder 2>/dev/null || true; sleep 2; launchctl bootstrap gui/501 /tmp/com.apple.Finder.ours.plist 2>&1 | head -1; sleep 6
launchctl print gui/501/com.apple.Finder 2>&1 | grep -E "path =|program =|state =|pid ="; pgrep -lf "fc/Finder.app" | head -2';;
real) M 'launchctl bootout gui/501/com.apple.Finder 2>/dev/null || true; sleep 2; launchctl bootstrap gui/501 /System/Library/LaunchAgents/com.apple.Finder.plist 2>&1 | head -1; launchctl kickstart gui/501/com.apple.Finder 2>&1 | head -1; sleep 6
launchctl print gui/501/com.apple.Finder 2>&1 | grep -E "path =|program =|state =|pid ="';;
status) M 'launchctl print gui/501/com.apple.Finder 2>&1 | grep -E "path =|program =|state =|pid ="; ps -axo pid,etime,command | grep -E "Finder.app" | grep -v grep | cut -c1-120';;
*) echo "usage: sh finder-switch.sh ours|real|status"; exit 2;;
esac
