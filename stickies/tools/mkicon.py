"""Draws the icon of Stickies (our own: three overlapping notes on a light square) and writes it as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys, zlib
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

NOTES = [((0.36, 0.40), (120, 210, 120), -8), ((0.60, 0.38), (245, 150, 190), 7), ((0.48, 0.58), (250, 215, 60), 0)]

def draw(n):
    out = bytearray(n * n * 4)
    ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            acc = [0, 0, 0, 0]
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if not rrect(x, y, .5, .5, .80, .80, .18):
                        continue
                    c = (245, 246, 248)
                    shade = 1.0
                    for (cx, cy), col, rot in NOTES:
                        a = math.radians(rot); dx, dy = x - cx, y - cy
                        u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
                        if abs(u) < .17 and abs(v) < .17:
                            c = tuple(int(k * (0.93 if v < -.12 else 1)) for k in col)
                            if abs(u) < .12 and -.04 < v < .13 and (int((v + .04) * 100) % 4 == 0):
                                c = tuple(int(k * .75) for k in col)
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 1
            if acc[3]:
                k = acc[3]
                out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes([acc[0] // k, acc[1] // k, acc[2] // k, k * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
