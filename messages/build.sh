#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Messages.app.  VERSION/BUILD of the original go in with MS_VERSION/MS_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Messages.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Messages" -framework Cocoa -lsqlite3
sed -e "s/VERSION/${MS_VERSION:-26.0}/" -e "s/BUILD/${MS_BUILD:-1450.700.71.1.6}/" "$H/Info.plist" > "$A/Info.plist"
