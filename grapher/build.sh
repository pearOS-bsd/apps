#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Grapher.app.  The version of the original goes in with GR_VERSION.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Grapher.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Grapher" -framework Cocoa
sed -e "s/VERSION/${GR_VERSION:-2.8}/g" "$H/Info.plist" > "$A/Info.plist"
