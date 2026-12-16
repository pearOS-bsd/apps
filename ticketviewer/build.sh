#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Ticket Viewer.app.  VERSION/BUILD of the original go in with TV_VERSION/TV_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Ticket Viewer.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Ticket Viewer" -framework Cocoa
sed -e "s/VERSION/${TV_VERSION:-4.1}/" -e "s/BUILD/${TV_BUILD:-45.100.2}/" "$H/Info.plist" > "$A/Info.plist"
