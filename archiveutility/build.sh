#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Archive Utility.app.  VERSION/BUILD of the original go in with AU_VERSION/AU_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Archive Utility.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Archive Utility" -framework Cocoa
sed -e "s/VERSION/${AU_VERSION:-10.15}/" -e "s/BUILD/${AU_BUILD:-176.6.1}/" "$H/Info.plist" > "$A/Info.plist"
