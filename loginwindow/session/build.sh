#!/bin/sh
# Builds on a Mac (Mach-O, the frameworks of macOS; pearOS runs the same files with dyld):  sh loginwindow/session/build.sh OUTDIR
#   OUTDIR/loginwindow-session   the agent
#   OUTDIR/lwsession-test.dylib  the handlers as a library, power actions only logged (to load into Apple's loginwindow)
#   OUTDIR/sysevent              sends one event of the Apple menu to the system process
set -e
OUT="${1:?output directory}"; D="$(cd "$(dirname "$0")" && pwd)"; mkdir -p "$OUT"
CF="-fobjc-arc -O1 -Wall -Wno-deprecated-declarations -Wno-four-char-constants ${ARCHS:--arch x86_64} -mmacosx-version-min=14.0"
FW="-framework AppKit -framework Carbon -framework IOKit -framework CoreServices"
clang $CF "$D/main.m" "$D/SessionEvents.m" "$D/ForceQuitPanel.m" "$D/HotKey.c" $FW -o "$OUT/loginwindow-session"
clang $CF -dynamiclib -DLW_LIBRARY -DLW_DRYRUN "$D/main.m" "$D/SessionEvents.m" "$D/ForceQuitPanel.m" $FW -o "$OUT/lwsession-test.dylib"
clang ${ARCHS:--arch x86_64} -mmacosx-version-min=14.0 -Wall -Wno-four-char-constants "$D/sysevent.c" "$D/SystemEvent.c" -framework CoreServices -o "$OUT/sysevent"
codesign -f -s - "$OUT/loginwindow-session" "$OUT/lwsession-test.dylib" "$OUT/sysevent" 2>/dev/null
ls -l "$OUT"
