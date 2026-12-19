"""compare-macho.py MAC_BUILT FREEBSD_BUILT: compares one application as built on a Mac (Apple's SDK) with the same sources built on FreeBSD (common/build-bsd-generic.sh, the hand-written
declarations of SDK/include-macho).  Both are x86_64 Mach-O files.  What it compares, from the __TEXT,__objc_methname / __objc_methtype / __objc_classname sections and the undefined symbols:
  * the selectors the program names (a declaration that was missing or misspelled makes the FreeBSD build name another selector or none),
  * the type encodings of the program's own methods (they come from the declarations of the superclass and protocols: a wrong argument type shows here),
  * the C functions and constants the program imports (a wrong prototype changes nothing here, a missing one is a link or compile error).
Not compared: the instruction streams (the SDKs differ), so a wrong argument type in a call to a framework method is NOT found by this; only a run of the program, or otool -tV of the two call sites, shows it."""
import struct, sys

def sections(path):
    d = open(path, "rb").read()
    magic, cpu, sub, ft, ncmds, size, flags, res = struct.unpack_from("<IiiIIIII", d, 0)
    assert magic == 0xFEEDFACF, "not a thin x86_64 Mach-O: " + path
    off = 32; secs = {}; syms = []
    for _ in range(ncmds):
        cmd, cs = struct.unpack_from("<II", d, off)
        if cmd == 0x19:
            nsects = struct.unpack_from("<I", d, off + 64)[0]
            for i in range(nsects):
                o = off + 72 + i * 80
                sn = d[o:o + 16].rstrip(b"\0").decode(); sg = d[o + 16:o + 32].rstrip(b"\0").decode()
                addr, sz, foff = struct.unpack_from("<QQI", d, o + 32)
                secs[sg + "," + sn] = d[foff:foff + sz]
        elif cmd == 0x2:
            symoff, nsyms, stroff, strsize = struct.unpack_from("<IIII", d, off + 8)
            for i in range(nsyms):
                n_strx, n_type, n_sect, n_desc, n_value = struct.unpack_from("<IBBHQ", d, symoff + i * 16)
                if (n_type & 0x0e) == 0 and (n_type & 0x01):
                    e = d.index(b"\0", stroff + n_strx); syms.append(d[stroff + n_strx:e].decode())
        off += cs
    return secs, set(syms)

def strs(b):
    return set(x.decode("utf8", "replace") for x in b.split(b"\0") if x)

a, sa = sections(sys.argv[1]); b, sb = sections(sys.argv[2])
bad = 0
for name in ("__TEXT,__objc_methname", "__TEXT,__objc_methtype", "__TEXT,__objc_classname"):
    x, y = strs(a.get(name, b"")), strs(b.get(name, b""))
    for k, side, other in (("only on the Mac", x - y, "FreeBSD"), ("only on FreeBSD", y - x, "Mac")):
        if side:
            bad += len(side)
            print("%s %s (%d): %s" % (name, k, len(side), " ".join(sorted(side))[:600]))
print("undefined symbols only on the Mac:", " ".join(sorted(sa - sb))[:400])
print("undefined symbols only on FreeBSD:", " ".join(sorted(sb - sa))[:400])
print("differences in names / encodings: %d" % bad)
sys.exit(1 if bad else 0)
