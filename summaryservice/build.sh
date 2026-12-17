#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/Summary Service.app
set -e
H="$(cd "$(dirname "$0")" && pwd)"; A="$1/Summary Service.app/Contents"; mkdir -p "$A/MacOS" "$A/Resources"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$A/MacOS/SummaryService" -framework Cocoa -framework UniformTypeIdentifiers
cp "$H/Info.plist" "$A/Info.plist"
