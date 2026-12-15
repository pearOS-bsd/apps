#!/bin/sh
# sh build.sh OUTDIR     (macOS)  -> OUTDIR/screencapture
set -e
H="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "${1:?output directory}"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Werror "$H/src/screencapture.m" "$H/src/select.m" -o "$1/screencapture" -framework Cocoa -framework ImageIO
