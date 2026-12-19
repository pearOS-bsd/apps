#!/bin/sh
# Prepares the header tree and the text stubs that every application of apps/ is built against on FreeBSD (pearOS), once:  sh build-bsd-prep.sh SHAREDDIR
# It is the part that apps/controlcenter-cocoa/build-bsd.sh, preview-cocoa/build-bsd.sh and launchers/build-bsd.sh each repeat: a copy of the open Foundation / CoreGraphics headers of
# dyld/tools/sdk (SDK_WORK, ravynOS' headers, MIT) with the three Apple-compatibility patches the Finder needs, and an empty-symbol .tbd for every framework a program links
# (the symbols bind at run time to the frameworks dyld finds).  No file of Apple's is used.
set -e
OUT="${1:?shared directory}"; T="${2:-}"; W="${SDK_WORK:-/root/oss}"
[ -f "$OUT/.ready" ] && exit 0
rm -rf "$OUT/ravyn"; mkdir -p "$OUT/fw" "$OUT/lib"
cp -R "$W/sdk/ravyn" "$OUT/ravyn"
# ravynOS' CoreGraphics headers say `typedef float CGFloat`; Apple's CGFloat is a double on 64 bits (every struct the frameworks pass: CGPoint, CGRect)
grep -rl "typedef float CGFloat;" "$OUT/ravyn" | while read f; do sed -i.bak "s/typedef float CGFloat;/typedef double CGFloat;/" "$f"; rm -f "$f.bak"; done
# NSComparisonResult is an NSInteger enum on the Mac: a comparator block compiled against the int enum returns -1 as 0x00000000ffffffff and sortUsingComparator: runs backwards (dyld 078ce9d)
sed -i.bak "s/typedef enum NSComparisonResult {/typedef enum NSComparisonResult : long {/" "$OUT/ravyn/Foundation/NSObject.h"; rm -f "$OUT/ravyn/Foundation/NSObject.h.bak"
# the same headers spell `float` in the prototypes of the drawing functions: Apple's take CGFloat, and a call made with floats would pass garbage
python3 - "$OUT/ravyn/CoreGraphics" <<'PY'
import re, sys, glob
for f in glob.glob(sys.argv[1] + "/*.h"):
    s = open(f, errors="replace").read()
    t = "\n".join(l if re.search(r"typedef (float|double) CGFloat;", l) else re.sub(r"\bfloat\b", "CGFloat", l) for l in s.split("\n"))
    if t != s: open(f, "w").write(t)
PY
python3 "$(dirname "$0")/build-bsd-foundation.py" "$OUT/ravyn/Foundation"
# headers that the open tree has elsewhere than on the search path: ifaddrs.h (Libinfo, APSL 2.0, fetched by dyld/tools/sdk/fetch-sources.sh)
mkdir -p "$OUT/extra"; [ -f "$W/Libinfo/gen.subproj/ifaddrs.h" ] && cp "$W/Libinfo/gen.subproj/ifaddrs.h" "$OUT/extra/ifaddrs.h"
# libproc.h (xnu, APSL 2.0): proc_listpids, proc_pidinfo ...
[ -f "$W/xnu/libsyscall/wrappers/libproc/libproc.h" ] && cp "$W/xnu/libsyscall/wrappers/libproc/libproc.h" "$OUT/extra/libproc.h"
[ -n "$T" ] && sh "$(dirname "$0")/build-bsd-upstream.sh" "$OUT/hdr" "$T" "$W"
touch "$OUT/.ready"
