# layouttool

Dev tool (macOS only, run on the Mac VM) that produces and checks the layout files `apps/<app>/layout/*.json` and the English text tables `apps/<app>/Resources/en.lproj/*.strings`.

| command | what it does |
|---|---|
| `layouttool walk BUNDLE OUTDIR [NIB...]` | loads each nib of the bundle with a dummy File's Owner and writes `OUTDIR/<nib>.json`: the live view tree (windows: class, style mask, content size, default button; views: class, frame, texts, fonts, alignment, target/action names, key equivalents, bindings, constraints, tool tips, accessibility labels, images by name) |
| `layouttool build LAYOUT.json OUT.json` | builds every window of one of OUR layout files with `common/PearLayout.h` and writes the same kind of tree, to compare frames with the walk of the original |
| `layouttool strings BUNDLE TABLE OUT.json KEY...` | the English texts of the keys (a key ending in `*` is a prefix) of one table of a system app |
| `layouttool strings-from KEYS.txt OUT.json` | the same for many tables, keys from `keys/<app>.txt` (made by `gen-keys.py`) |

`build.sh OUTDIR` builds it.  `finish.py` turns a walk into the committed layout file (drops the walk's bookkeeping, adds the SF Symbol that replaces each picture name, keeps the facts).  `gen-keys.py` lists, per app that read a loctable, the string literals of its source as candidate keys.

Provenance of the data: measured on macOS 26.7.2 by walking the live view tree of the nib loaded on a Mac VM (facts about a layout: frames, classes, texts as shown, fonts, key equivalents).  The nibs themselves, their images and their code are not copied; pictures are SF Symbol names chosen by us.  No code is decompiled; the nib is decoded by AppKit itself.

Written for pearOS, BSD-2-Clause.
