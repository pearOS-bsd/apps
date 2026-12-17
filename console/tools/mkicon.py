"""Draws the icon of Console (our own artwork: a dark square with lines of log text and a cursor) and writes it as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def shade(x, y):
    c = (34, 38, 46)
    for k, (w, col) in enumerate([(.45, (120, 200, 255)), (.55, (200, 205, 215)), (.35, (255, 190, 90)), (.5, (200, 205, 215)), (.28, (120, 230, 150))]):
        yy = .26 + k * .11
        if abs(y - yy) < .03 and .22 < x < .22 + w: c = col
    if abs(y - .81) < .03 and .22 < x < .30: c = (255, 255, 255)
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

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"icp4", 16), (b"icp5", 32), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
