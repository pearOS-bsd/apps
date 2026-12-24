"""Icon of PearScript Utility (our own drawing) as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def glyph(x, y):
    r = math.hypot(x - .5, y - .5)
    return rrect(x,y,.5,.5,.5,.5,.06) and not rrect(x,y,.5,.5,.4,.4,.02)

def draw(n):
    out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            a = g = 0
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if rrect(x, y, .5, .5, .80, .80, .18):
                        a += 1; g += bool(glyph(x, y))
            if a:
                light, mix = 1.18 - .36 * py / n, g / a
                c = [int(min(255, v * light) * (1 - mix) + 255 * mix) for v in (200, 90, 70)]
                out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes(c + [a * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
