#!/bin/sh
# Runs on FreeBSD (GNUstep) or any host with sqlite3 and GNUstep base; the writer is d/bsd/usernoted/WSUNStore.m.
set -e
[ -f /usr/local/GNUstep/System/Library/Makefiles/GNUstep.sh ] && . /usr/local/GNUstep/System/Library/Makefiles/GNUstep.sh
H="$(cd "$(dirname "$0")" && pwd)"; N="$H/.."; D="$N/../../d/bsd/usernoted"; [ -d "$D" ] || D="${USERNOTED_DIR:?path of d/bsd/usernoted}"
OUT="${1:-/tmp/ncstore-test}"; mkdir -p "$OUT"
clang -x objective-c -fblocks -fobjc-arc -w -I"$D" $(gnustep-config --objc-flags) "$H/store_test.m" "$N/NCStore.m" "$D/WSUNStore.m" -o "$OUT/store_test" $(gnustep-config --base-libs) -L/usr/local/lib -I/usr/local/include -lsqlite3 -ldispatch -lffi
"$OUT/store_test"
