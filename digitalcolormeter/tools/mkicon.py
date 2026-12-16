"""The icon of Digital Color Meter (our own: a loupe over a colour wheel) as .icns.  No dependency; nothing of Apple's is used."""
import math, struct, sys
sys.path.insert(0, __file__.rsplit("/", 2)[0] + "/../launchers/tools")
from mkicon import png, rrect

def hsv(h, s, v):
    i = int(h * 6) % 6; f = h * 6 - int(h * 6); p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    return [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i]

def draw(n):
    out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            acc = [0, 0, 0, 0]
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if not rrect(x, y, .5, .5, .80, .80, .18): continue
                    c = (245, 246, 248); dx, dy = x - .45, y - .45; r = math.hypot(dx, dy)
                    if r < .26:
                        h = (math.atan2(dy, dx) / (2 * math.pi)) % 1; c = tuple(int(255 * k) for k in hsv(h, min(1, r / .26 + .15), 1))
                    if .26 <= r < .30: c = (70, 75, 85)
                    lx, ly = x - .62, y - .62
                    if abs((lx - ly) / 1.414) < .03 and -.02 < (lx + ly) / 1.414 < .2: c = (70, 75, 85)
                    acc[0] += c[0]; acc[1] += c[1]; acc[2] += c[2]; acc[3] += 1
            if acc[3]: k = acc[3]; out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes([acc[0] // k, acc[1] // k, acc[2] // k, k * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n)) for t, n in ((b"icp4", 16), (b"icp5", 32), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[1], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
