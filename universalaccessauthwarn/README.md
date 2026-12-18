# universalAccessAuthWarn

**Our own window from our own data:** `layout/SecurityWarning.json` (window, the two items of the text column, the button row with "Open System Settings", "Deny" and the help button, the picture and badge), built by `common/PearLayout.h`; measured on macOS 26.7.2 by walking the live view tree of the Mac's nib.  The pictures are SF Symbols of ours (`lock.shield`, `accessibility`).  The column is built by hand: bold title over the detail text 8 points apart (the nib's stack is horizontal; the app makes it a column), the window as high as the column needs (149 for a two-line title and detail).  Texts: our `Resources/en.lproj/Localizable.strings`.

Dev switch `PEAR_APPLE_RESOURCES=1` loads the nib of the Mac's bundle; `PEAR_DUMP_TREE=FILE` dumps the view tree.  **Checked on the Mac VM:** same code on both, window and every view within 1 point, 0 differences, for the accessibility (149 high) and remotedesktop (197 high) texts.

`universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME`.  The dialog was not raised by a real request on the Mac (its XPC message is unknown).  Open System Settings opens the Privacy pane.  Not run on pearOS.
