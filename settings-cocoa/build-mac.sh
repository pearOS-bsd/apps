#!/bin/sh
# Builds System Settings.app on a Mac (real AppKit).  usage: sh build-mac.sh OUTDIR
# The pane registry is LaunchServices/settings (SPRegistry): LS_SETTINGS=/path/to/LaunchServices/settings (default ../../LaunchServices/settings).
set -e
OUT="${1:?output directory}"; H="$(cd "$(dirname "$0")" && pwd)"; R="${LS_SETTINGS:-$H/../../LaunchServices/settings}"
mkdir -p "$OUT/System Settings.app/Contents/MacOS"
clang -fobjc-arc -O1 -Wall -Wno-deprecated-declarations -I"$R" -o "$OUT/System Settings.app/Contents/MacOS/System Settings" "$H/main.m" "$H/SSUI.m" "$H/SSPanes.m" "$H/../dock-cocoa/DockIcons.m" "$R/SPRegistry.m" -framework Cocoa -framework CoreAudio
cp "$H/Info.plist" "$OUT/System Settings.app/Contents/Info.plist"
mkdir -p "$OUT/System Settings.app/Contents/Resources"; cp "$H"/assets/*.png "$OUT/System Settings.app/Contents/Resources/"
