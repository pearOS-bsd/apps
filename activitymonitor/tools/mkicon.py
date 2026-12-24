"""Draws the icon of Activity Monitor (our own artwork: a dark square with a green pulse line) and writes it as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def shade(x, y):
    c = (24, 30, 28)
    if abs(x - .5) > .3 or abs(y - .5) > .3: return c
    if abs((y - .5) * 5 % .12) < .004: c = (44, 56, 50)
    pts = [(.2, .55), (.34, .55), (.40, .35), (.47, .7), (.53, .42), (.58, .55), (.8, .55)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        t = max(0, min(1, ((x - x0) * (x1 - x0) + (y - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2)))
        if math.hypot(x - (x0 + t * (x1 - x0)), y - (y0 + t * (y1 - y0))) < .022: c = (80, 230, 130)
    return c

def draw(n):
    out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            acc = [0, 0, 0, 0]
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if not rrect(x, y, .5, .5, .80, .80, .18): continue
                    c = shade(x, y)
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 1
            if acc[3]:
                k = acc[3]; out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes([acc[0] // k, acc[1] // k, acc[2] // k, k * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
