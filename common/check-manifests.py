"""check-manifests.py [APPS_DIR]: every application that has a build.sh for a Mac also has a bsd.manifest (the FreeBSD build, common/build-bsd-generic.sh), and the two say the same:
the bundle name, the executable, the sources, the frameworks and the libraries.  Exit status 1 when one differs or one is missing, so that a new application cannot be written without its FreeBSD
build.  Applications with their own build-bsd.sh, or that are built another way (GNUstep, many bundles, Swift), are listed in OTHER and need neither."""
import os, re, shlex, sys

OTHER = {
    "launchers": "own build-bsd.sh", "screencapture": "own build-bsd.sh", "systemuiserver-cocoa": "own build-bsd.sh",
    "chess": "Swift, ibtool and the Metal compiler: no FreeBSD build yet", "inputmethods": "nine bundles from one container program (containers.txt)",
    "layouttool": "a development tool, not an application", "loginwindow": "GNUstep build", "textedit": "GNUstep build", "topbar": "GNUstep build",
}
root = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
bad = 0
for d in sorted(os.listdir(root)):
    p = os.path.join(root, d)
    b = os.path.join(p, "build.sh")
    if not os.path.isfile(b) or d in OTHER or os.path.isfile(os.path.join(p, "build-bsd.sh")):
        continue
    m = os.path.join(p, "bsd.manifest")
    if not os.path.isfile(m):
        print("%s: build.sh but no bsd.manifest (copy one from an application of the same kind)" % d); bad += 1; continue
    man = {}
    for line in open(m):
        mm = re.match(r'^([A-Z_0-9]+)="?([^"]*)"?\s*$', line.strip())
        if mm: man[mm.group(1)] = mm.group(2)
    t = open(b).read().replace("\\\n", " ")
    nm = re.search(r'A="\$1/([^"]+?)\.app/Contents"', t)
    cl = [l for l in t.split("\n") if re.match(r"\s*clang ", l) and '-o "$A/MacOS/' in l]
    if not nm or not cl:
        print("%s: build.sh has a shape that the check does not know" % d); bad += 1; continue
    toks = shlex.split(cl[0])
    exe = re.search(r'-o "\$A/MacOS/([^"]+)"', cl[0]).group(1)
    srcs = [x.replace("$H/", "") for x in toks if x.endswith((".m", ".c", ".mm"))]
    fws = [toks[i + 1] for i, x in enumerate(toks) if x == "-framework"]
    libs = [x[2:] for x in toks if x.startswith("-l") and x != "-licucore"] + (["icucore"] if "-licucore" in toks else [])
    for key, want in (("NAME", nm.group(1)), ("EXE", exe), ("SRC", " ".join(srcs)), ("FRAMEWORKS", " ".join(fws)), ("LIBS", " ".join(libs))):
        if man.get(key, "") != want:
            print("%s: %s is '%s' in bsd.manifest and '%s' in build.sh" % (d, key, man.get(key, ""), want)); bad += 1
    for s in man.get("SRC", "").split():
        if "*" not in s and not os.path.isfile(os.path.join(p, s)):
            print("%s: source %s does not exist" % (d, s)); bad += 1
print("check-manifests: %d problem(s)" % bad)
sys.exit(1 if bad else 0)
