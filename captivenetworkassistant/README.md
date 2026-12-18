# Captive Network Assistant

**Our own window from our own data:** `layout/CNAWindowController.json` (515 x 270 content, titled + closable; a bar 40 high at the bottom with Cancel, the previous / next segmented control, the progress indicator, the lock button and the address field), built by `common/PearLayout.h`; measured on macOS 26.7.2 by walking the live view tree of the Mac's nib, no Apple nib or picture used.  The address is centred in the bar, as wide as its text, with the lock to its left (the nib's constraints, written as code).  The web view above the bar is a WKWebView.  Texts: our `Resources/en.lproj/Localizable.strings` (observed wording; Apple's loctable only with `PEAR_APPLE_RESOURCES=1`).

Dev switch `PEAR_APPLE_RESOURCES=1` loads the nib of the Mac's bundle; `PEAR_DUMP_TREE=FILE` dumps the view tree.  **Checked on the Mac VM:** our window against the Apple nib window, 515 x 270 both; every view within 1 point except the web view's top edge (ours 40 points above the bottom, the nib run 37: the nib mode places the page with the nib's unlaid-out bar height, ours uses the laid-out 40).

`Captive Network Assistant [--ssid NAME] http://portal`.  **Guessed:** the window title (JOIN_SSID / JOIN_GENERIC; the nib has none), the lock button's behaviour, and nothing starts it (configd).  Checked on the Mac VM: a local http server loads.  Not run on pearOS.
