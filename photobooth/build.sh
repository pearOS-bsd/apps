#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Photo Booth.app.  PB_VERSION/PB_BUILD: version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Photo Booth.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Photo Booth" -framework Cocoa -framework AVFoundation -framework CoreImage -framework CoreMedia -framework ImageIO
sed -e "s/VERSION/${PB_VERSION:-13.1}/" -e "s/BUILD/${PB_BUILD:-1177}/" "$H/Info.plist" > "$A/Info.plist"
