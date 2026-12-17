#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/System Information.app.  SI_VERSION / SI_BUILD: the version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/System Information.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/System Information" -framework Cocoa
sed -e "s/VERSION/${SI_VERSION:-1.0}/" -e "s/BUILD/${SI_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
