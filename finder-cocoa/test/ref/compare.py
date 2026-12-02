#!/usr/bin/env python3
"""compare.py DIR [A B]: side-by-side sheets (A | B | difference) of the reference images A-*.png and B-*.png in DIR
(default real and cocoa) as cmp-*.png, and the share of pixels that differ by more than 24 levels."""
import sys, os, glob
from PIL import Image, ImageChops
d = sys.argv[1]; a = sys.argv[2] if len(sys.argv) > 2 else "real"; b = sys.argv[3] if len(sys.argv) > 3 else "cocoa"
for fa in sorted(glob.glob(os.path.join(d, a + "-*.png"))):
    name = os.path.basename(fa)[len(a) + 1:]; fb = os.path.join(d, b + "-" + name)
    if not os.path.exists(fb): continue
    ia, ib = Image.open(fa).convert("RGB"), Image.open(fb).convert("RGB")
    if ia.size != ib.size: print(name, "size differs", ia.size, ib.size); continue
    diff = ImageChops.difference(ia, ib).convert("L"); n = sum(1 for p in diff.getdata() if p > 24)
    sheet = Image.new("RGB", (ia.width * 3 // 2, ia.height // 2), "white")
    for i, im in enumerate((ia, ib, diff.point(lambda v: 255 if v > 24 else 0).convert("RGB"))):
        sheet.paste(im.resize((ia.width // 2, ia.height // 2)), (i * ia.width // 2, 0))
    sheet.save(os.path.join(d, "cmp-" + name))
    print("%-34s differing pixels: %5.1f %%" % (name, 100.0 * n / (ia.width * ia.height)))
