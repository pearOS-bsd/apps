"""Draws an icon of our own (a rounded square with one simple white glyph) and writes it as .icns (PNG entries). No dependency; nothing of Apple's is used."""
import math, struct, sys, zlib

def png(n, pixels):
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    raw = b"".join(b"\0" + bytes(pixels[y * n * 4:(y + 1) * n * 4]) for y in range(n))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", n, n, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")

def rrect(x, y, cx, cy, w, h, r):
    dx, dy = abs(x - cx) - w / 2 + r, abs(y - cy) - h / 2 + r
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - r <= 0

def glyph(name, x, y):
    r = math.hypot(x - .5, y - .5)
    if name == "grid":
        return any(rrect(x, y, .32 + .18 * i, .32 + .18 * j, .13, .13, .03) for i in range(3) for j in range(3))
    if name == "windows":
        return rrect(x, y, .36, .40, .26, .20, .03) or rrect(x, y, .66, .37, .22, .15, .03) or rrect(x, y, .53, .65, .36, .22, .03)
    if name == "wave":
        return r < .07 or .15 < r < .19 or .27 < r < .31
    if name == "clock":
        return .27 < r < .32 or rrect(x, y, .5, .41, .045, .19, .02) or rrect(x, y, .575, .5, .17, .045, .02)
    if name == "info":
        return math.hypot(x - .5, y - .30) < .065 or rrect(x, y, .5, .60, .11, .34, .03)
    if name == "screen":
        return (rrect(x, y, .5, .43, .56, .38, .05) and not rrect(x, y, .5, .43, .48, .30, .02)) or rrect(x, y, .5, .69, .10, .14, .01) or rrect(x, y, .5, .76, .28, .045, .02)
    if name == "globe":
        e = math.hypot((x - .5) * 2.1, y - .5)
        return .27 < r < .31 or (.27 < e < .31) or (abs(y - .5) < .018 and r < .3)
    if name == "cloud":
        return math.hypot(x - .36, y - .57) < .13 or math.hypot(x - .52, y - .47) < .19 or math.hypot(x - .68, y - .58) < .12 or rrect(x, y, .52, .63, .34, .15, .02)
    raise SystemExit("unknown glyph " + name)

def draw(n, name):
    hue = {"grid": (90, 100, 220), "windows": (60, 120, 200), "wave": (150, 80, 190), "clock": (30, 140, 110), "info": (80, 90, 105), "screen": (110, 120, 135), "globe": (30, 120, 210), "cloud": (40, 150, 230)}[name]
    out = bytearray(n * n * 4)
    ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            a = g = 0
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if rrect(x, y, .5, .5, .80, .80, .18):
                        a += 1
                        if glyph(name, x, y):
                            g += 1
            if a:
                light, mix = 1.18 - .36 * py / n, g / a
                c = [int(min(255, v * light) * (1 - mix) + 255 * mix) for v in hue]
                out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes(c + [a * 255 // (ss * ss)])
    return png(n, out)

def icns(name, path):
    body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n, name)) for t, n in ((b"icp4", 16), (b"icp5", 32), (b"ic07", 128), (b"ic08", 256))))
    open(path, "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)

if __name__ == "__main__":
    icns(sys.argv[1], sys.argv[2])
