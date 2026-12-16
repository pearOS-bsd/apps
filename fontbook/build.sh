#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Font Book.app.  VERSION/BUILD of the original go in with FB_VERSION/FB_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Font Book.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Font Book" -framework Cocoa
sed -e "s/VERSION/${FB_VERSION:-11.0}/" -e "s/BUILD/${FB_BUILD:-526.4.0.1}/" "$H/Info.plist" > "$A/Info.plist"
