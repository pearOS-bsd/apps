#!/bin/sh
# Builds the launcher applications ON FreeBSD (pearOS): sh build-bsd.sh OUTDIR [ours|apple]    SDK_WORK as for the other apps (dyld/tools/sdk)
set -e
H="$(cd "$(dirname "$0")" && pwd)"; OUT="${1:?output directory}"; W="${SDK_WORK:-/root/oss}"
export BSD_WORK="$OUT/.work"; mkdir -p "$BSD_WORK/fw"
[ -d "$BSD_WORK/ravyn" ] || { cp -R "$W/sdk/ravyn" "$BSD_WORK/ravyn"; grep -rl "typedef float CGFloat;" "$BSD_WORK/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done; }
for n in Foundation CoreFoundation ApplicationServices CoreServices AppKit; do V=A; [ $n = Foundation ] && V=C; [ $n = AppKit ] && V=C; mkdir -p "$BSD_WORK/fw/$n.framework"; printf -- "--- !tapi-tbd\ntbd-version:     4\ntargets:         [ x86_64-macos ]\ninstall-name:    '/System/Library/Frameworks/$n.framework/Versions/$V/$n'\ncurrent-version: 1\nexports:\n  - targets:         [ x86_64-macos ]\n    symbols:         []\n...\n" > "$BSD_WORK/fw/$n.framework/$n.tbd"; done
python3 "$H/tools/bundle.py" "$OUT" "${2:-ours}" sh "$H/tools/cc-bsd.sh"
rm -rf "$BSD_WORK"
