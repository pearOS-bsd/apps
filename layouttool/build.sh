#!/bin/sh
# sh build.sh OUTDIR   (macOS) -> OUTDIR/layouttool
set -e
H="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$1"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wno-deprecated-declarations "$H/src/main.m" -o "$1/layouttool" -framework Cocoa
