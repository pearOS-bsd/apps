#!/usr/bin/env python3
"""gen-strings.py STRDIR APPSROOT: writes, per app, Resources/en.lproj/<Table>.strings (OUR English text table, from the wording observed on the Mac VM by
`layouttool strings-from`) for the keys that the app's source uses.  The apps read these first (common/SystemBundle.h PearBundleString); Apple's loctable is read
only with PEAR_APPLE_RESOURCES=1.  Written for pearOS, BSD-2-Clause."""
import json, os, sys

DIRS = {"weather-menu": "weather/menu"}   # key file name -> app directory when it differs

def esc(s): return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")

def main(strdir, root):
    total = 0
    for fn in sorted(os.listdir(strdir)):
        if not fn.endswith(".json") or fn == "log.json": continue
        app = fn[:-5]; d = json.load(open(os.path.join(strdir, fn)))
        out = os.path.join(root, DIRS.get(app, app), "Resources", "en.lproj")
        for t in d["tables"]:
            if not t["strings"]: continue
            os.makedirs(out, exist_ok=True)
            with open(os.path.join(out, t["table"] + ".strings"), "w", encoding="utf-8") as f:
                f.write("/* %s: English texts of the keys this app uses, as shown by macOS 26.7.2 (observed wording).  pearOS, BSD-2-Clause. */\n" % app)
                for k in sorted(t["strings"]): f.write('"%s" = "%s";\n' % (esc(k), esc(t["strings"][k])))
            total += len(t["strings"]); print(app, t["table"], len(t["strings"]))
    print("keys", total)

if __name__ == "__main__": main(sys.argv[1], sys.argv[2])
