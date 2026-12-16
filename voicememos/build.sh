#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Voice Memos.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Voice Memos.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Voice Memos" -framework Cocoa -framework AVFoundation -lsqlite3
sed -e "s/VERSION/${APP_VERSION:-3.0}/" -e "s/BUILD/${APP_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
