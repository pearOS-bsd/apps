#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/QuickTime Player.app.  QT_VERSION/QT_BUILD: version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/QuickTime Player.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/QuickTime Player" -framework Cocoa -framework AVFoundation -framework AVKit -framework CoreMedia -framework UniformTypeIdentifiers
sed -e "s/VERSION/${QT_VERSION:-10.5}/" -e "s/BUILD/${QT_BUILD:-1252.3}/" "$H/Info.plist" > "$A/Info.plist"
