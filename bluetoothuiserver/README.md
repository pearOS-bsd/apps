# BluetoothUIServer

**Our own windows from our own data.**  The six windows (justworks 497 x 159, compare 515 x 231, passkey 520 x 224, keyboard 515 x 226, pair 515 x 142, insecure 515 x 132; content sizes) are built from `layout/BluetoothUIServer.json` by `common/PearLayout.h`.  The file holds frames, classes, texts as shown, fonts, key equivalents and SF Symbol names, measured on macOS 26.7.2 by walking the live view tree of the nibs (`layouttool walk`, `layouttool/finish.py`); it is not Apple's nib and carries no Apple picture.  The app reads no Apple file at run time.

Dev switch: `PEAR_APPLE_RESOURCES=1` loads the nibs of the Mac's bundle instead (`common/SystemNib.h`) to compare; the output line says `layout=nib`, else `layout=own`.  `PEAR_DUMP_TREE=FILE` writes the window's view tree for `layouttool/compare-tree.py`.

**Checked on the Mac VM (2026-12-19):** our window against the Apple nib window, every view within 1 point: justworks, compare, passkey, keyboard, pair, insecure, 0 differences each (the device-name label is as wide as its text, or runs to the right margin; the emptied `<Loc>` label of passkey keeps 4 points, as Apple's auto layout puts it).  Guessed: nothing in the frames; the picture is an SF Symbol of ours.

`BluetoothUIServer --mode justworks|passkey|compare|keyboard|insecure|pair --device NAME [--code N]` prints `pairResponse=accept|reject;...`.  Return accepts (justworks, compare, insecure), Escape rejects (keyboard) on the Mac VM.  Not measured: which controller shows when (XPC `com.apple.bluetoothUIServer`), the SMP variants.  Nothing is paired: pearOS has no IOBluetooth / bluetoothd.  Not run on pearOS.
