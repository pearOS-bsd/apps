#!/bin/sh
# cc-mac.sh SRC OUT TARGET: one launcher, on macOS
exec clang -arch "${ARCH:-$(uname -m)}" -mmacosx-version-min=14.0 -fobjc-arc -Wall -Werror -DTARGET="\"$3\"" "$1" -o "$2" -framework Cocoa -framework ApplicationServices -framework CoreServices
