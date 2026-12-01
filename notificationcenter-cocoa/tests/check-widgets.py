#!/usr/bin/env python3
"""Checks what NotificationCenter --selftest wrote (the files instances-N.bplist and placement.bplist) against the structure of the Mac's own
preferences (a decoded sample of com.apple.notificationcenterui, given as argv[2]; its keys are the oracle).  Usage: check-widgets.py DIR [SAMPLE.plist]"""
import plistlib, sys, os, glob

def uid(x): return isinstance(x, plistlib.UID)
def fail(m): print("FAIL:", m); sys.exit(1)

d = sys.argv[1]
sample = plistlib.load(open(sys.argv[2], "rb"))["widgets"] if len(sys.argv) > 2 else None
sinst = [plistlib.loads(i) for i in sample["instances"]] if sample else []
sarch = [plistlib.loads(i["widget"]) for i in sinst]
splace = plistlib.loads(sample["DesktopWidgetPlacementStorage"]) if sample else None

insts = [plistlib.load(open(f, "rb")) for f in sorted(glob.glob(os.path.join(d, "instances-*.bplist")))]
place = plistlib.load(open(os.path.join(d, "placement.bplist"), "rb"))
if not insts: fail("no instances written")
ids = set()
for i in insts:
    if set(i) != {"uuid", "widget"}: fail("instance keys %s" % sorted(i))
    a = plistlib.loads(i["widget"])
    if set(a) != {"$archiver", "$objects", "$top", "$version"} or a["$archiver"] != "NSKeyedArchiver" or a["$version"] != 100000: fail("archive header")
    if a["$top"] != {"root": plistlib.UID(1)}: fail("$top")
    o = a["$objects"]; root = o[1]
    if o[0] != "$null": fail("$null")
    if set(root) != {"$class", "family", "personaIdentifier", "activityIdentifier", "intent2", "kind", "extensionIdentity"}: fail("widget keys %s" % sorted(root))
    ext = o[root["extensionIdentity"].data]
    if set(ext) != {"deviceIdentifier", "containerBundleIdentifier", "extensionBundleIdentifier", "$class"}: fail("identity keys %s" % sorted(ext))
    if o[root["$class"].data]["$classname"] != "CHSWidget" or o[ext["$class"].data]["$classname"] != "CHSExtensionIdentity": fail("class names")
    if not isinstance(o[ext["extensionBundleIdentifier"].data], str) or not isinstance(o[root["kind"].data], str): fail("strings")
    if sarch and set(root) != set(sarch[0]["$objects"][1]): fail("widget keys differ from the Mac's")
    ids.add(i["uuid"])
if place["CompatibilityVersion"] != 1 or len(place["NumberedDisplays"]) < 1: fail("placement header")
placed = set()
for disp in place["NumberedDisplays"]:
    if set(disp) != {"Number", "Resolutions"}: fail("display keys")
    for res in disp["Resolutions"]:
        if set(res) != {"Size", "Groups"} or len(res["Size"]) != 2: fail("resolution keys")
        for g in res["Groups"]:
            if set(g) != {"Origin", "Items"}: fail("group keys")
            for it in g["Items"]:
                if set(it) != {"Identifier", "Column", "Row", "Size", "ZOrder"}: fail("item keys %s" % sorted(it))
                if len(it["Size"]) != 1 or list(it["Size"])[0] not in ("Small", "Medium", "Large", "ExtraLarge") or it["Size"][list(it["Size"])[0]] != {}: fail("item size %s" % it["Size"])
                if not (isinstance(it["Column"], int) and isinstance(it["Row"], int) and isinstance(it["ZOrder"], int)): fail("item types")
                placed.add(it["Identifier"])
                if sample:
                    s = splace["NumberedDisplays"][0]["Resolutions"][0]["Groups"][0]["Items"][0]
                    for k, v in s.items():
                        if type(v) != type(it[k]) and not (k == "Size"): fail("type of %s differs from the Mac's" % k)
if placed != ids: fail("instances and placed items differ: %s" % (placed ^ ids))
# sample-* (the Mac's own file read, one widget resized, written): everything but the family must be byte-identical
sw = sorted(glob.glob(os.path.join(d, "sample-instances-*.bplist")))
if sw:
    out = {plistlib.load(open(f, "rb"))["uuid"]: plistlib.loads(plistlib.load(open(f, "rb"))["widget"]) for f in sw}
    for i, a in zip(sinst, sarch):
        b = out[i["uuid"]]; ra, rb = dict(a["$objects"][1]), dict(b["$objects"][1])
        diff = [k for k in ra if ra[k] != rb[k]]
        if diff not in ([], ["family"]): fail("%s changed more than the family: %s" % (i["uuid"], diff))
        a2 = dict(a); b2 = dict(b); a2["$objects"] = [x for n, x in enumerate(a["$objects"]) if n != 1]; b2["$objects"] = [x for n, x in enumerate(b["$objects"]) if n != 1]
        if a2 != b2: fail("%s: the rest of the archive (intent, classes) differs" % i["uuid"])
        print("sample widget", i["uuid"], "kept; changed keys:", diff)
print("CHECK OK: %d instances, %d placed" % (len(insts), len(placed)))
