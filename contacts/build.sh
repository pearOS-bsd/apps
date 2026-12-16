#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Contacts.app.  VERSION/BUILD of the original go in with AB_VERSION/AB_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Contacts.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Contacts" -framework Cocoa
sed -e "s/VERSION/${AB_VERSION:-14.0}/" -e "s/BUILD/${AB_BUILD:-2732.700.1}/" "$H/Info.plist" > "$A/Info.plist"
