"""The icon of Calculator (our own: a dark calculator with an orange key) as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect
def draw(n):
    out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            acc = [0, 0, 0, 0]
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if not rrect(x, y, .5, .5, .80, .80, .18): continue
                    c = (52, 54, 58)
                    if rrect(x, y, .5, .30, .52, .14, .03): c = (225, 228, 230)
                    for r in range(4):
                        for k in range(3):
                            if rrect(x, y, .30 + .2 * k, .50 + .12 * r, .15, .09, .04): c = (255, 150, 0) if k == 2 else (110, 112, 116)
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 1
            if acc[3]: k = acc[3]; out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes([acc[0] // k, acc[1] // k, acc[2] // k, k * 255 // (ss * ss)])
    return png(n, out)
body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
