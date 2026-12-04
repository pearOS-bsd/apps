#!/usr/bin/env python3
"""compare.py DIR [A B] [--out DIR2]: compares the reference images A-*.png and B-*.png in DIR (default real and cocoa).

Per picture: the share of pixels that differ by more than 24 levels (grey difference), computed WITHOUT the masked regions
(things that cannot be equal: the clock and status items of the menu bar, the Dock when it is not the same Dock, a tooltip),
the mean absolute difference, the largest differing regions (flood fill on a 16 px grid), a heat map and a sheet
(A | B | difference) in OUT (default DIR/diff), and a markdown table (OUT/report.md).  The images are Apple's UI when A is
real: OUT stays on the laptop, never in a repository.  Masks: MASKS below (x0, y0, x1, y1 on 1280x800)."""
import sys, os, glob
import numpy as np
from PIL import Image, ImageDraw

MENUBAR_RIGHT = (880, 0, 1280, 30)   # status items + clock
FPSHUD = (1080, 30, 1280, 60)        # "N FPS | x ms" overlay of the test VM's window server (-F), not in the Mac pictures
DOCK = (20, 722, 1260, 800)          # the Dock (the Mac's own Dock is not pearOS' Dock)
MASKS = {
    "default": [MENUBAR_RIGHT, DOCK, FPSHUD],
    "02-window-icon.png": [MENUBAR_RIGHT, DOCK, FPSHUD, (636, 316, 946, 342)],   # tooltip of the real Finder
}
THRESH = 24; CELL = 16

def mask_for(name):
    return MASKS.get(name, MASKS["default"])

def regions(d, cell=CELL, top=6):
    h, w = d.shape; gh, gw = (h + cell - 1) // cell, (w + cell - 1) // cell
    g = np.zeros((gh, gw), int)
    for y in range(gh):
        for x in range(gw):
            g[y, x] = int(d[y*cell:(y+1)*cell, x*cell:(x+1)*cell].sum())
    seen = np.zeros_like(g, bool); out = []
    for y in range(gh):
        for x in range(gw):
            if g[y, x] == 0 or seen[y, x]: continue
            st = [(y, x)]; seen[y, x] = True; cells = []
            while st:
                cy, cx = st.pop(); cells.append((cy, cx))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < gh and 0 <= nx < gw and g[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; st.append((ny, nx))
            n = sum(g[c] for c in cells)
            x0 = min(c[1] for c in cells) * cell; x1 = (max(c[1] for c in cells) + 1) * cell
            y0 = min(c[0] for c in cells) * cell; y1 = (max(c[0] for c in cells) + 1) * cell
            out.append((n, (x0, y0, min(x1, w), min(y1, h))))
    out.sort(reverse=True); return out[:top]

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    od = None
    if "--out" in sys.argv: od = sys.argv[sys.argv.index("--out") + 1]; args = [a for a in args if a != od]
    d = args[0]; a = args[1] if len(args) > 1 else "real"; b = args[2] if len(args) > 2 else "cocoa"
    od = od or os.path.join(d, "diff"); os.makedirs(od, exist_ok=True)
    rows = []
    for fa in sorted(glob.glob(os.path.join(d, a + "-*.png"))):
        name = os.path.basename(fa)[len(a) + 1:]; fb = os.path.join(d, b + "-" + name)
        if not os.path.exists(fb): continue
        ia, ib = Image.open(fa).convert("RGB"), Image.open(fb).convert("RGB")
        if ia.size != ib.size: print(name, "size differs", ia.size, ib.size); continue
        A, B = np.asarray(ia).astype(int), np.asarray(ib).astype(int)
        raw = np.abs(A - B).max(axis=2)                       # worst channel
        grey = np.abs(np.asarray(ia.convert("L")).astype(int) - np.asarray(ib.convert("L")).astype(int))
        keep = np.ones(grey.shape, bool)
        for (x0, y0, x1, y1) in mask_for(name): keep[y0:y1, x0:x1] = False
        dm = (grey > THRESH) & keep
        pct = 100.0 * dm.sum() / keep.sum(); pct_all = 100.0 * (grey > THRESH).sum() / grey.size
        mad = raw[keep].mean()
        reg = regions(dm)
        # heat map: picture B dimmed, differing pixels red, masked area hatched blue
        heat = (B * 0.35).astype(np.uint8); heat[dm] = (255, 40, 40)
        hm = Image.fromarray(heat); dr = ImageDraw.Draw(hm)
        for (x0, y0, x1, y1) in mask_for(name): dr.rectangle((x0, y0, x1 - 1, y1 - 1), outline=(60, 120, 255))
        for n, (x0, y0, x1, y1) in reg[:3]: dr.rectangle((x0, y0, x1, y1), outline=(255, 255, 0))
        hm.save(os.path.join(od, "heat-" + name))
        sheet = Image.new("RGB", (ia.width * 3 // 2, ia.height // 2), "white")
        for i, im in enumerate((ia, ib, hm)): sheet.paste(im.resize((ia.width // 2, ia.height // 2)), (i * ia.width // 2, 0))
        sheet.save(os.path.join(od, "cmp-" + name))
        rows.append((name, pct, pct_all, mad, reg))
        print("%-34s differing pixels: %5.2f %% (masked out %5.2f %%, all %5.2f %%) mean |d| %.2f" % (name, pct, pct_all - pct if False else 0.0, pct_all, mad))
    with open(os.path.join(od, "report.md"), "w") as f:
        f.write("| picture | differing % (masked) | differing % (all) | mean abs diff | largest regions (x0,y0,x1,y1: differing px) |\n|---|---|---|---|---|\n")
        for name, pct, pct_all, mad, reg in rows:
            f.write("| %s | %.2f | %.2f | %.2f | %s |\n" % (name, pct, pct_all, mad, "; ".join("%d,%d,%d,%d: %d" % (r[0], r[1], r[2], r[3], n) for n, r in reg)))
    print("report:", os.path.join(od, "report.md"))

main()
