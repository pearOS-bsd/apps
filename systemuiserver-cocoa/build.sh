#!/bin/sh
# sh build.sh OUTDIR     (macOS)
set -e
H="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "${1:?output directory}"
clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Werror "$H/main.m" -o "$1/SystemUIServer" -framework Cocoa -Wl,-undefined,dynamic_lookup
