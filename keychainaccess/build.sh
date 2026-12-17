#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Keychain Access.app.  KA_VERSION / KA_BUILD: the version of the original.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Keychain Access.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Keychain Access" -framework Cocoa -framework Security
sed -e "s/VERSION/${KA_VERSION:-1.0}/" -e "s/BUILD/${KA_BUILD:-1}/" "$H/Info.plist" > "$A/Info.plist"
