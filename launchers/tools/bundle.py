"""bundle.py OUTDIR NAMES(ours|apple) COMMAND...: makes every bundle under OUTDIR/<path of the Mac>/<name>.app and runs COMMAND with SRC OUT TARGET appended to compile each program."""
import os, plistlib, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
from apps import APPS
from mkicon import icns

out, names, compile_cmd = sys.argv[1], sys.argv[2], sys.argv[3:]
for app in APPS:
    name = app["mac"] if names == "apple" else app["ours"]
    c = os.path.join(out, app["path"], name + ".app", "Contents")
    os.makedirs(c + "/MacOS", exist_ok=True)
    os.makedirs(c + "/Resources", exist_ok=True)
    # the executable keeps the Mac's name: it is what Launch Services, the Dock's tiles and process lists know
    info = dict(CFBundleIdentifier=app["id"], CFBundleName=name, CFBundleDisplayName=name, CFBundleExecutable=app["mac"], CFBundleIconFile=app.get("icon", "AppIcon"), CFBundlePackageType="APPL", CFBundleInfoDictionaryVersion="6.0",
                CFBundleShortVersionString=app["short"], CFBundleVersion=app["version"], CFBundleSupportedPlatforms=["MacOSX"], LSMinimumSystemVersion="14.0", CFBundleDevelopmentRegion="en", **app["extra"])
    if "icon" in app: info["CFBundleIconName"] = app["icon"]
    with open(c + "/Info.plist", "wb") as f:
        plistlib.dump(info, f)
    with open(c + "/PkgInfo", "w") as f:
        f.write("APPL????")
    icns(app["glyph"], c + "/Resources/" + app.get("icon", "AppIcon") + ".icns")
    subprocess.run(compile_cmd + [os.path.join(here, "..", "src", app["src"]), c + "/MacOS/" + app["mac"], app.get("target", "")], check=True)
# where the bundles of the Mac stand, and ours: the image removes the skeleton of a Mac name that ours replaces
with open(os.path.join(out, "bundles.txt"), "w") as f:
    for app in APPS:
        f.write("%s/%s.app|%s/%s.app\n" % (app["path"], app["mac"], app["path"], app["mac"] if names == "apple" else app["ours"]))
print(len(APPS), "bundles in", out)
