#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Notes.app.  VERSION/BUILD of the original go in with NOTES_VERSION/NOTES_BUILD.
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Notes.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/Notes" -framework Cocoa -framework UniformTypeIdentifiers -lsqlite3
sed -e "s/VERSION/${NOTES_VERSION:-4.13}/" -e "s/BUILD/${NOTES_BUILD:-3146.141.6}/" "$H/Info.plist" > "$A/Info.plist"
