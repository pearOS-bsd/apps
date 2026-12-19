#!/bin/sh
# Lays out the framework headers that Apple publishes (APSL 2.0 / BSD) in the shape `#import <Framework/Header.h>` needs, from the repositories next to apps/ and the open SDK tree:
#   sh build-bsd-upstream.sh HDRDIR TREE SDK_WORK
#   IOKit/          xnu iokit/IOKit (kernel-side types: IOTypes.h, IOReturn.h, ...) with IOKitUser over it (IOKitLib.h, ps/, pwr_mgt/, hid/, hidsystem/, graphics/)  [repository IOKit/upstream]
#   DiskArbitration/ the DiskArbitration headers of apple-oss-distributions                                                                                   [repository IOKit/upstream]
#   Security/       Security's public headers (header_symlinks/Security, macOS)                                                                               [repository Security/upstream]
# Files are copied unmodified; nothing is written outside HDRDIR.
H="$1"; T="$2"; W="$3"
mkdir -p "$H/IOKit/ps" "$H/IOKit/pwr_mgt" "$H/IOKit/hid" "$H/IOKit/hidsystem" "$H/IOKit/graphics" "$H/DiskArbitration" "$H/Security"
cp_h() { for f in "$1"/*.h; do [ -f "$f" ] && cp "$f" "$2/"; done; }
[ -d "$W/xnu/iokit/IOKit" ] && { cp_h "$W/xnu/iokit/IOKit" "$H/IOKit"; cp_h "$W/xnu/iokit/IOKit/pwr_mgt" "$H/IOKit/pwr_mgt"; cp_h "$W/xnu/iokit/IOKit/hidsystem" "$H/IOKit/hidsystem"; cp_h "$W/xnu/iokit/IOKit/graphics" "$H/IOKit/graphics"; }
U="$T/IOKit/upstream/IOKitUser"
[ -d "$U" ] && { cp_h "$U" "$H/IOKit"; cp_h "$U/ps.subproj" "$H/IOKit/ps"; cp_h "$U/pwr_mgt.subproj" "$H/IOKit/pwr_mgt"; cp_h "$U/hid.subproj" "$H/IOKit/hid"; cp_h "$U/hidsystem.subproj" "$H/IOKit/hidsystem"; cp_h "$U/graphics.subproj" "$H/IOKit/graphics"; }
[ -d "$T/IOKit/upstream/DiskArbitration/DiskArbitration" ] && cp_h "$T/IOKit/upstream/DiskArbitration/DiskArbitration" "$H/DiskArbitration"
S="$T/Security/upstream/apple-Security/header_symlinks"
[ -d "$S/Security" ] && { cp_h "$S/Security" "$H/Security"; cp_h "$S/macOS/Security" "$H/Security"; }
[ -f "$W/xnu/libsyscall/mach/mach/mach_init.h" ] && { mkdir -p "$H/mach"; cp "$W/xnu/libsyscall/mach/mach/mach_init.h" "$H/mach/"; }   # IOKitLib.h includes it; the ISO build's SDK tree has no libsyscall header
[ -f "$W/xnu/osfmk/device/device_types.h" ] && { mkdir -p "$H/device"; cp "$W/xnu/osfmk/device/device_types.h" "$H/device/"; }
exit 0
