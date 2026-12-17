#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Chess.app.  CH_VERSION/CH_BUILD: version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Chess.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations -I"$H/src" "$H/src/main.m" "$H/src/engine.c" -o "$A/MacOS/Chess" -framework Cocoa
sed -e "s/VERSION/${CH_VERSION:-3.18}/" -e "s/BUILD/${CH_BUILD:-3.18}/" "$H/Info.plist" > "$A/Info.plist"
