#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Stocks.app.  VERSION/BUILD of the original go in with APP_VERSION/APP_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Stocks.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Stocks" -framework Cocoa -framework QuartzCore
sed -e "s/VERSION/${APP_VERSION:-8.5}/" -e "s/BUILD/${APP_BUILD:-1969}/" "$H/Info.plist" > "$A/Info.plist"
