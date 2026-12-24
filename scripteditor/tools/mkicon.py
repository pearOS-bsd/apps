"""Draws the icon of Script Editor (our own artwork: a sheet of paper with script lines and a pencil) and writes it as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def shade(x, y):
    c = (246, 246, 244)
    if .26 < x < .60 and abs(((y - .2) * 100) % 9 - 4.5) < 1.1 and .22 < y < .74: c = (150, 150, 160)
    d = x - y * 0.0
    u, v = (x - .56) * .7071 + (y - .60) * .7071, -(x - .56) * .7071 + (y - .60) * .7071
    if abs(v) < .045 and -.26 < u < .22: c = (245, 180, 60) if u > -.2 else (240, 120, 130)
    if abs(v) < .045 and .22 <= u < .30 and abs(v) < .045 * (.30 - u) / .08: c = (60, 60, 70)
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
