#!/usr/bin/env python3
"""compare-tree.py DIR [TOL]: for every LABEL in DIR with LABEL-own.tree and LABEL-apple.tree (written by PearDumpTree of common/PearLayout.h when an app runs with
PEAR_DUMP_TREE=FILE; "apple" = the same app with PEAR_APPLE_RESOURCES=1), compares the window size and the frame of every view (window coordinates) within TOL points
(default 1).  Views are matched by class and text, then by nearest position.  Prints one line per difference.  Written for pearOS, BSD-2-Clause."""
import os, sys

def parse(path):
    win, vs = None, []
    for line in open(path, encoding="utf-8"):
        p = line.rstrip("\n").split("\t")
        if p[0] == "WINDOW": win = {"content": tuple(map(float, p[1].split(","))), "frame": tuple(map(float, p[2].split(","))), "title": p[3] if len(p) > 3 else ""}
        elif len(p) >= 4: vs.append({"cls": p[0], "f": tuple(map(float, p[1].split(","))), "hidden": p[2] == "1", "text": p[3]})
    return win, vs

def main(d, tol=1.0):
    total = 0
    for fn in sorted(os.listdir(d)):
        if not fn.endswith("-own.tree"): continue
        label = fn[:-9]; ap = os.path.join(d, label + "-apple.tree")
        if not os.path.exists(ap): print(label, ": no Apple tree"); total += 1; continue
        wo, vo = parse(os.path.join(d, fn)); wa, va = parse(ap); diffs = []
        for k in ("content", "frame"):
            if max(abs(a - b) for a, b in zip(wo[k], wa[k])) > tol: diffs.append("window %s size own %s apple %s" % (k, wo[k], wa[k]))
        if wo["title"] != wa["title"]: diffs.append("window title own %r apple %r" % (wo["title"], wa["title"]))
        used = set()
        for e in va:
            best = None
            for i, o in enumerate(vo):
                if i in used or o["cls"] != e["cls"] or o["text"] != e["text"]: continue
                dist = sum(abs(a - b) for a, b in zip(o["f"], e["f"]))
                if best is None or dist < best[0]: best = (dist, i)
            if best is None: diffs.append("missing in ours: %s %r %s" % (e["cls"], e["text"][:40], e["f"])); continue
            used.add(best[1]); o = vo[best[1]]
            if max(abs(a - b) for a, b in zip(o["f"], e["f"])) > tol: diffs.append("%s %r: own %s apple %s" % (e["cls"], e["text"][:40], o["f"], e["f"]))
            if o["hidden"] != e["hidden"]: diffs.append("%s %r: hidden own %s apple %s" % (e["cls"], e["text"][:40], o["hidden"], e["hidden"]))
        for i, o in enumerate(vo):
            if i not in used: diffs.append("extra in ours: %s %r %s" % (o["cls"], o["text"][:40], o["f"]))
        print("%s: window own %s apple %s; views apple %d own %d; %d differences" % (label, wo["content"], wa["content"], len(va), len(vo), len(diffs)))
        for x in diffs: print("   ", x)
        total += len(diffs)
    print("total differences:", total)

if __name__ == "__main__": main(sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 1.0)
