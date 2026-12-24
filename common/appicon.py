"""appicon.py GLYPH OUT.icns: icons of our own for the applications of macOS we rewrite (a rounded square, one white glyph, a colour).
No dependency; nothing of Apple's is used.  Reuses png() and rrect() of launchers/tools/mkicon.py."""
import math, struct, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "launchers", "tools"))
from mkicon import png, rrect

def ring(x, y, cx, cy, r0, r1):
    return r0 < math.hypot(x - cx, y - cy) < r1

def seg(x, y, ax, ay, bx, by, w):
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - ax - t * dx, y - ay - t * dy) < w / 2

def glyph(name, x, y):
    if name == "keys":      # a key: ring head and a toothed shaft
        return ring(x, y, .36, .5, .08, .17) or rrect(x, y, .62, .5, .38, .07, .02) or rrect(x, y, .72, .56, .05, .10, .01) or rrect(x, y, .62, .56, .05, .08, .01)
    if name == "bolt":      # two overlapping rounded squares
        return rrect(x, y, .42, .42, .34, .34, .08) and not rrect(x, y, .42, .42, .22, .22, .04) or rrect(x, y, .58, .58, .34, .34, .08) and not rrect(x, y, .58, .58, .22, .22, .04)
    if name == "pad":       # game pad: body, plus and a button
        return (rrect(x, y, .5, .52, .62, .30, .14) and not (rrect(x, y, .34, .52, .16, .04, .01) or rrect(x, y, .34, .52, .04, .16, .01) or math.hypot(x - .66, y - .52) < .055))
    if name == "radar":     # concentric rings and a dot
        return ring(x, y, .5, .5, .30, .335) or ring(x, y, .5, .5, .17, .20) or math.hypot(x - .5, y - .5) < .06
    if name == "board":     # a sheet with a squiggle
        return rrect(x, y, .5, .5, .6, .52, .05) and not rrect(x, y, .5, .5, .54, .46, .03) or seg(x, y, .32, .56, .45, .42, .04) or seg(x, y, .45, .42, .55, .58, .04) or seg(x, y, .55, .58, .68, .44, .04)
    if name == "store":     # a bag
        return rrect(x, y, .5, .56, .46, .38, .05) or (ring(x, y, .5, .34, .13, .17) and y < .34)
    if name == "wheel":     # a ring of dots
        return any(math.hypot(x - .5 - .24 * math.cos(a * math.pi / 3), y - .5 - .24 * math.sin(a * math.pi / 3)) < .075 for a in range(6)) or math.hypot(x - .5, y - .5) < .07
    if name == "handset":   # a bent handset
        return seg(x, y, .33, .62, .43, .40, .09) or seg(x, y, .43, .40, .58, .34, .09) or seg(x, y, .58, .34, .70, .52, .09) or seg(x, y, .33, .62, .70, .52, .05)
    if name == "book":      # an open book
        return (rrect(x, y, .36, .5, .28, .42, .03) or rrect(x, y, .64, .5, .28, .42, .03)) and abs(x - .5) > .012
    if name == "compass":   # a ring with a diamond needle (Pafari)
        return ring(x, y, .5, .5, .31, .35) or math.hypot(x - .5, y - .5) < .035 or (abs((x - .5) + (y - .5)) < .075 and abs((x - .5) - (y - .5)) < .26 and math.hypot(x - .5, y - .5) < .27)
    if name == "display":   # a monitor on a stand
        return (rrect(x, y, .5, .44, .62, .40, .03) and not rrect(x, y, .5, .44, .54, .32, .01)) or rrect(x, y, .5, .70, .06, .08, .005) or rrect(x, y, .5, .76, .26, .03, .01)
    if name == "disc":      # an optical disc
        return ring(x, y, .5, .5, .10, .32) and not ring(x, y, .5, .5, .10, .13)
    if name == "deskview":  # a screen over a desk, a camera dot on top
        return rrect(x, y, .5, .40, .50, .32, .03) and not rrect(x, y, .5, .40, .44, .26, .01) or rrect(x, y, .5, .68, .62, .05, .01) or math.hypot(x - .5, y - .20) < .04
    if name == "voice":     # a speaker with waves
        return rrect(x, y, .36, .5, .14, .16, .01) or (abs(x - .5) + abs(y - .5) < .2 and x > .42 and x < .5 + .1) or ring(x, y, .52, .5, .22, .25) and x > .56 or ring(x, y, .52, .5, .31, .34) and x > .56
    if name == "video":     # a camera: body and lens cone
        return rrect(x, y, .42, .5, .40, .30, .06) or .66 < x < .80 and abs(y - .5) < .04 + .8 * (x - .66)
    if name == "loupe":     # a picture frame with a magnifying glass over it
        return (rrect(x, y, .42, .42, .48, .40, .03) and not rrect(x, y, .42, .42, .42, .34, .01) and math.hypot(x - .62, y - .60) > .20) or ring(x, y, .62, .60, .12, .17) or seg(x, y, .71, .69, .80, .78, .07)
    raise SystemExit("unknown glyph " + name)

HUE = {"keys": (110, 115, 125), "bolt": (200, 80, 150), "pad": (60, 70, 120), "radar": (60, 170, 90), "board": (235, 160, 40), "store": (50, 130, 230), "wheel": (120, 90, 200), "handset": (45, 190, 80), "book": (220, 120, 80), "compass": (40, 140, 235), "display": (90, 100, 120), "disc": (120, 120, 130), "deskview": (50, 110, 190), "voice": (70, 70, 80), "video": (45, 190, 80), "loupe": (50, 120, 200)}

def draw(n, name):
    hue = HUE[name]; out = bytearray(n * n * 4); ss = 3 if n <= 128 else 2
    for py in range(n):
        for px in range(n):
            a = g = 0
            for i in range(ss):
                for j in range(ss):
                    x, y = (px + (i + .5) / ss) / n, (py + (j + .5) / ss) / n
                    if rrect(x, y, .5, .5, .80, .80, .18):
                        a += 1
                        if glyph(name, x, y): g += 1
            if a:
                light, mix = 1.18 - .36 * py / n, g / a
                c = [int(min(255, v * light) * (1 - mix) + 255 * mix) for v in hue]
                out[(py * n + px) * 4:(py * n + px) * 4 + 4] = bytes(c + [a * 255 // (ss * ss)])
    return png(n, out)

body = b"".join(t + struct.pack(">I", len(d) + 8) + d for t, d in ((t, draw(n, sys.argv[1])) for t, n in ((b"ic11", 32), (b"ic12", 64), (b"ic07", 128), (b"ic08", 256))))
open(sys.argv[2], "wb").write(b"icns" + struct.pack(">I", len(body) + 8) + body)
