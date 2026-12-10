#!/usr/bin/env python3
"""imgtool.py: small image checks for the Finder end-to-end tests.

  ocr IMG [X Y W H]            text found in the region (tesseract, region scaled 3x)
  diff A B [X Y W H]           fraction (0..1) of pixels that differ; the VM's FPS overlay (top right) is ignored
  blue IMG [X Y W H]           number of selection-blue pixels (the label pill of a selected icon, a selected row)
  count IMG R G B TOL [X Y W H]  number of pixels within TOL of the colour
  bbox IMG R G B TOL [X Y W H]   bounding box "x0 y0 x1 y1" of those pixels, or "none"
  mean IMG X Y W H             mean "R G B" of the region
  ink IMG X Y W H              "light" or "dark": the colour of the text in the region (menu bar: white or black text over the picture), by whichever extreme lies farther from the median
  inkamp IMG X Y W H           how far the ink lies from the background: the larger of (99.5th percentile - median) and (median - 0.5th percentile) of the luma, 0..255, and its side as "light" or "dark" ("62 light"): a Dark toolbar glyph or Get Info label that came out black on the dark glass is "dark" with a small amplitude
  lum IMG X Y W H              mean luma (0..255) of the region
  pocket WX WY IMG...          fade of the scroll pocket under the toolbar (Mac: pocket-mac.txt): per row y of the window (4 row steps, 0..96) the largest deviation of the luma from the row's median in the strip x 380..520
                               over all the pictures (a sweep of scroll positions), divided by the same at rows 100..130 (macOS 26.7.2 Finder icon view)
  pocketcmp REFFILE CURVE TOL  number of rows of a curve (as printed by pocket) that are more than TOL away from the reference file's
  pocketmax|pocketmin CURVE Y0 Y1  largest / smallest value of the curve in the rows
  grey OUT V [W H]             writes a uniform grey picture (the menu bar scenes set it as the desktop picture)
"""
import subprocess, sys, tempfile, os
import numpy as np
from PIL import Image

def load(p): return np.asarray(Image.open(p).convert("RGB")).astype(int)
def region(a, r):
    if r: x, y, w, h = r; return a[y:y + h, x:x + w], (x, y)
    return a, (0, 0)
def ints(l): return [int(v) for v in l]

def ocr(path, r=None):
    im = Image.open(path).convert("RGB")
    if r: x, y, w, h = r; im = im.crop((x, y, x + w, y + h))
    im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
    f = tempfile.NamedTemporaryFile(suffix=".png", delete=False); f.close(); im.save(f.name)
    out = subprocess.run(["tesseract", f.name, "stdout", "--psm", "6"], capture_output=True, text=True).stdout
    os.unlink(f.name); return " ".join(out.split())

def diff(pa, pb, r=None):
    a, b = load(pa), load(pb)
    a, b = a.copy(), b.copy()
    for m in (a, b): m[28:60, 1060:1280] = 0          # FPS overlay
    a, _ = region(a, r); b, _ = region(b, r)
    return float((np.abs(a - b).max(axis=2) > 24).mean())

def mask_color(a, rgb, tol): return (np.abs(a - np.array(rgb)).max(axis=2) <= tol)

def blue(path, r=None):
    a, _ = region(load(path), r)
    return int(((a[..., 2] > 195) & (a[..., 0] < 45) & (a[..., 1] > 70) & (a[..., 1] < 130)).sum())

def main(v):
    c = v[0]
    if c == "ocr": print(ocr(v[1], ints(v[2:6]) if len(v) > 2 else None))
    elif c == "diff": print("%.4f" % diff(v[1], v[2], ints(v[3:7]) if len(v) > 3 else None))
    elif c == "blue": print(blue(v[1], ints(v[2:6]) if len(v) > 2 else None))
    elif c in ("count", "bbox"):
        a, (ox, oy) = region(load(v[1]), ints(v[6:10]) if len(v) > 6 else None)
        m = mask_color(a, ints(v[2:5]), int(v[5]))
        ig = os.environ.get("IT_IGNORE")      # "X Y W H": pixels of that screen rectangle do not count (the window of another application: Preview's red close button is not a Finder window's)
        if ig:
            yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]]
            for rect in ig.split(";"):        # several rectangles: "X Y W H;X Y W H"
                x, y, w, h = [int(t) for t in rect.split()]; m = m & ~((xx + ox >= x) & (xx + ox < x + w) & (yy + oy >= y) & (yy + oy < y + h))
        if c == "count": print(int(m.sum()))
        else:
            ys, xs = np.nonzero(m)
            print("none" if not len(xs) else "%d %d %d %d" % (xs.min() + ox, ys.min() + oy, xs.max() + ox, ys.max() + oy))
    elif c == "mean":
        a, _ = region(load(v[1]), ints(v[2:6])); print(*[int(t) for t in a.reshape(-1, 3).mean(axis=0)])
    elif c == "ink":
        a, _ = region(load(v[1]), ints(v[2:6])); l = a.mean(axis=2).ravel(); med = np.median(l)
        print("light" if np.percentile(l, 99.5) - med > med - np.percentile(l, 0.5) else "dark")
    elif c == "inkamp":
        a, _ = region(load(v[1]), ints(v[2:6])); l = a.mean(axis=2).ravel(); med = np.median(l); up, dn = np.percentile(l, 99.5) - med, med - np.percentile(l, 0.5)
        print("%d %s" % (max(up, dn), "light" if up > dn else "dark"))
    elif c == "lum":
        a, _ = region(load(v[1]), ints(v[2:6])); print("%.1f" % a.mean(axis=2).mean())
    elif c == "pocket":
        wx, wy = int(v[1]), int(v[2]); dev = np.zeros(140)
        for pth in v[3:]:
            a = np.asarray(Image.open(pth).convert("L")).astype(float)[wy:wy + 140, wx + 380:wx + 520]
            dev = np.maximum(dev, np.abs(a - np.median(a, axis=1, keepdims=True)).max(axis=1))
        ref = dev[100:130].max(); c_ = dev / ref if ref > 0 else dev
        print(" ".join("%d:%.2f" % (y, c_[y]) for y in range(0, 100, 4)))
    elif c in ("pocketcmp", "pocketmax", "pocketmin"):      # curves as printed by "pocket": "y:v y:v ..."
        def cv(t): return {int(a.split(":")[0]): float(a.split(":")[1]) for a in t.split()}
        if c == "pocketcmp":
            ref = cv(open(v[1]).read()); cur = cv(v[2]); tol = float(v[3]); print(sum(1 for y in ref if abs(ref[y] - cur.get(y, 0)) > tol))
        else:
            cur = cv(v[1]); sel = [x for y, x in cur.items() if int(v[2]) <= y <= int(v[3])]; print("%.2f" % (max(sel) if c == "pocketmax" else min(sel)))
    elif c == "grey":
        w, h = (int(v[3]), int(v[4])) if len(v) > 4 else (1280, 800); Image.new("RGB", (w, h), (int(v[2]),) * 3).save(v[1])
    else: raise SystemExit("unknown " + c)

if __name__ == "__main__": main(sys.argv[1:])
