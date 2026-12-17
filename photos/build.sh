#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Photos.app.  PH_VERSION/PH_BUILD: version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Photos.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Photos" -framework Cocoa -framework ImageIO -framework UniformTypeIdentifiers -lsqlite3
sed -e "s/VERSION/${PH_VERSION:-11.0}/" -e "s/BUILD/${PH_BUILD:-860.0.177}/" "$H/Info.plist" > "$A/Info.plist"
