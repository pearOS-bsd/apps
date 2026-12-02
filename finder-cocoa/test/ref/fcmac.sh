#!/bin/sh
# fcmac.sh: build the Cocoa Finder on the Mac VM with the real SDK and make the bundle ~/fc/Finder.app there.
#   sh fcmac.sh          copy the sources (apps/finder-cocoa, DockIcons, CCSymbols), compile, bundle, ad-hoc sign
# The bundle carries CFBundleIdentifier com.apple.finder (Info.plist of the repo); nothing of Apple's is copied.
APPS=$(cd "$(dirname "$0")/../../.." && pwd)
M() { ssh -p ${MAC_SSH_PORT:-2229} -i ${MAC_KEY:-$HOME/fbsd-vm/id_ed25519} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR alex@localhost "$@"; }
cd "$APPS" && tar cf - --exclude='finder-cocoa/test' finder-cocoa dock-cocoa/DockIcons.h dock-cocoa/DockIcons.m controlcenter-cocoa/CCSymbols.h controlcenter-cocoa/CCSymbols.m | M 'rm -rf ~/fc/src && mkdir -p ~/fc/src && cd ~/fc/src && tar xf -'
M 'set -e; cd ~/fc/src/finder-cocoa; rm -rf ~/fc/Finder.app; mkdir -p ~/fc/Finder.app/Contents/MacOS ~/fc/Finder.app/Contents/Resources
clang -fobjc-arc -O1 -g -Wno-deprecated-declarations -o ~/fc/Finder.app/Contents/MacOS/Finder *.m ../dock-cocoa/DockIcons.m ../controlcenter-cocoa/CCSymbols.m -framework Cocoa -framework ImageIO -framework QuartzCore -framework UniformTypeIdentifiers 2>&1 | grep -E "error|warning: unused" | head -20
cp Info.plist ~/fc/Finder.app/Contents/Info.plist
codesign --force --sign - ~/fc/Finder.app 2>&1 | tail -1
ls -la ~/fc/Finder.app/Contents/MacOS/Finder'
