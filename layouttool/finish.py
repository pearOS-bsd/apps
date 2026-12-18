#!/usr/bin/env python3
"""finish.py WALKDIR OUTROOT: turns the raw walks of layouttool (WALKDIR/<app>/<Nib>.json) into the layout files that are committed
(OUTROOT/<app>/layout/<File>.json).  What it does: keeps the windows and views an app uses and gives each window an id; drops the walk's bookkeeping
(paths, constraints, accessibility roles); chooses, per view, the frame after Apple's auto layout ("frame") or the designer's frame ("designedFrame": for views
that Apple's code positions or shows by state, so that auto layout leaves them unresolved); replaces each picture name by the SF Symbol that stands for it
(Apple's pictures are never copied).  Facts about a layout only.  Written for pearOS, BSD-2-Clause."""
import json, os, re, sys

PROV = ("Measured on macOS 26.7.2 by walking the live view tree of the nib of the system app on a Mac VM (layouttool walk): frames, classes, texts as shown, fonts, "
        "key equivalents.  Facts about a layout; not Apple's nib, no image of Apple (pictures are SF Symbol names chosen by us).")

SYMBOLS = {  # picture name or file -> SF Symbol that stands for it
    "BluetoothIcon.png": "wave.3.right.circle", "Bluetooth.tiff": "wave.3.right.circle", "AFPClient.icns": "externaldrive.connected.to.line.below", "NSSecurity": "lock.shield",
    "UniversalAccessPref.icns": "accessibility", "AppIcon.icns": "keyboard", "NSCaution": "exclamationmark.triangle.fill", "NSLockLockedTemplate": "lock.fill",
}

def txt(v): return v.get("text") or v.get("title") or ""
def walk(v):
    yield v
    for c in v.get("children", []): yield from walk(c)
def win_has(w, pred): return any(pred(v) for v in walk(w["contentView"]))

def sel_idx(i): return lambda w: w["id"].endswith("#%d" % i)   # only for nibs that hold one window: the order of several windows is not fixed
def osel_text(s): return lambda v: any(s in txt(x) for x in walk(v))
def osel_all(*fs): return lambda v: all(f(v) for f in fs)
def sel_text(s): return lambda w: win_has(w, lambda v: s in txt(v))
def sel_class(c): return lambda w: win_has(w, lambda v: v["class"] == c)
def sel_all(*fs): return lambda w: all(f(w) for f in fs)
def sel_title(t): return lambda w: w["title"] == t

def ad_designed(v):   # AuthDialog: state-dependent views sit at y 0..4 after layout; the designer's frames are the rows
    f, d = v["frame"], v.get("designedFrame")
    return d is not None and f[1] <= 8 and d[1] > 20
def cna_designed(v): return v["class"] == "NSTextField"   # the address: placed by the app (centred in the bar, as wide as its text)

APPS = {
    "bluetoothuiserver": {"file": "BluetoothUIServer", "windows": [
        ("JustWorksWindowController", sel_idx(0), "justworks"), ("NumericComparisonWindowController", sel_idx(0), "compare"), ("InsecureDeviceWindowController", sel_idx(0), "insecure"),
        ("PasskeyWindowController", sel_class("NSSecureTextField"), "passkey"), ("PasskeyWindowController", sel_text("type following"), "keyboard"),
        ("PasskeyWindowController", sel_all(sel_title("Pairing Request"), lambda w: not win_has(w, lambda v: "type following" in txt(v))), "pair")], "objects": []},
    "captivenetworkassistant": {"file": "CNAWindowController", "windows": [("CNAWindowController", sel_idx(0), "main")], "designed": cna_designed, "objects": []},
    "universalaccessauthwarn": {"file": "SecurityWarning", "windows": [("SecurityWarning", sel_idx(0), "main")],
        "objects": [("SecurityWarning", osel_text("LongBoldText"), "titleItem"), ("SecurityWarning", osel_text("Grant access"), "detailItem"),
                    ("SecurityWarning", osel_text("Do not show this warning"), "doNotShowItem"), ("SecurityWarning", osel_all(osel_text("Details"), lambda v: len(list(walk(v))) == 3), "detailsDisclosure")]},
    "netauthagent": {"file": "NetAuthAgent", "windows": [("AuthDialog", sel_idx(0), "auth"), ("VolumePassword", sel_idx(0), "volume")], "designed": ad_designed,
        "hide": ["Item A", "Account:"], "objects": []},
    "bluetoothsetupassistant": {"file": "BluetoothSetupAssistant", "windows": [("MainWindowController", lambda w: w["contentSize"][0] == 707, "main"), ("MainWindowController", sel_title("Passcode Options"), "passcodeOptions"), ("MainWindowController", sel_title("Passcode"), "passcode")],
        "objects": [("MainWindowController", osel_text("<status text"), "panel")]},
}

DROP = {"contentViewMarginsRaw", "path", "constraints", "autolayout", "axRole", "axSubrole", "buttonTypeRaw", "showsStateBy", "highlightsBy", "allowsMixedState", "highlighted", "attributedRuns", "controlSize", "designedFrame", "axIdentifier", "axHelp"}

def clean_image(val):
    """the picture of a view: its name and size, and the SF Symbol that stands for it (the one the system image is made of, as AppKit reports it, else our table)"""
    m = re.search(r"symbol = ([\w.]+)", val.get("description", ""))
    sym = SYMBOLS.get(val.get("source") or val.get("name") or "") or (m.group(1) if m else None)
    o = {k: x for k, x in val.items() if k in ("name", "source", "size")}
    if sym: o["symbol"] = sym
    return o

def clean(v, cfg):
    o = {}
    d = v.get("designedFrame")
    use = cfg.get("designed")
    f = d if (d is not None and use and use(v)) else v["frame"]
    for k, val in v.items():
        if k in DROP or k == "children": continue
        if k == "frame": val = f
        if k == "enabled" and val: continue
        if k in ("image", "alternateImage") and v.get("buttonType") in ("checkbox", "radio"): continue   # the cell's own check box / radio art
        if k == "alternateImage": continue
        if k == "image": val = clean_image(val)
        if k == "segments": val = [{kk: (clean_image(vv) if kk == "image" else vv) for kk, vv in s.items() if kk != "selected"} for s in val]
        if k == "identifier" and val.startswith("_NS:"): continue
        o[k] = val
    if txt(v) in cfg.get("hide", []): o["hidden"] = True
    if v.get("children"): o["children"] = [clean(c, cfg) for c in v["children"]]
    return o

def main(walkdir, outroot):
    for app, cfg in APPS.items():
        wins, objs = [], []
        cache = {}
        def load(nib):
            if nib not in cache: cache[nib] = json.load(open(os.path.join(walkdir, app, nib + ".json")))
            return cache[nib]
        for nib, sel, wid in cfg["windows"]:
            w = next((x for x in load(nib)["windows"] if sel(x)), None)
            if not w: print("MISSING", app, wid); continue
            o = {"id": wid, "class": w["class"], "title": w["title"], "styleMask": w["styleMask"], "contentSize": w["contentSize"], "level": w["level"], "source": nib + ".nib"}
            if w.get("defaultButton"): o["defaultButton"] = w["defaultButton"]
            if w.get("axSubrole"): o["axSubrole"] = w["axSubrole"]
            if w["minSize"] != [0, 0]: o["minSize"] = w["minSize"]
            o["contentView"] = {"frame": [0, 0] + w["contentSize"], "children": [clean(c, cfg) for c in w["contentView"].get("children", [])]}
            wins.append(o)
        for nib, i, oid in cfg["objects"]:
            ob = next((x for x in load(nib)["objects"] if i(x["view"])), None)
            if not ob: print("MISSING object", app, oid); continue
            objs.append({"id": oid, "source": nib + ".nib", "view": clean(ob["view"], cfg)})
        out = os.path.join(outroot, app, "layout"); os.makedirs(out, exist_ok=True)
        with open(os.path.join(out, cfg["file"] + ".json"), "w", encoding="utf-8") as f:
            json.dump({"provenance": PROV, "app": app, "windows": wins, "objects": objs}, f, indent=1, sort_keys=True, ensure_ascii=False); f.write("\n")
        print(app, len(wins), "windows", len(objs), "objects")

if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
