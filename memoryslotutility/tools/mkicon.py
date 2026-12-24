"""Icon of Memory Slot Utility (our own: a memory module in its slot) as .icns.  No dependency; nothing of Apple's is used."""
import struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def glyph(x, y):
    if rrect(x, y, .5, .45, .56, .20, .02) and not any(rrect(x, y, .30 + .2 * i, .45, .10, .10, .01) for i in range(3)): return True
    return any(rrect(x, y, .26 + .12 * i, .62, .04, .06, .005) for i in range(5)) or rrect(x, y, .5, .72, .60, .05, .01)

def draw(n):
    out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            a = g = 0
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if rrect(x, y, .5, .5, .80, .80, .18):
                        a += 1; g += glyph(x, y)
            if a:
                light, mix = 1.18 - .36 * py / n, g / a
                c = [int(min(255, v * light) * (1 - mix) + 255 * mix) for v in (60, 140, 90)]
                out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes(c + [a * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
