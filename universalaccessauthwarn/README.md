# universalAccessAuthWarn

**Two layouts, same geometry.**  Dev stage: the nib SecurityWarning of the Mac's own bundle, loaded at run time (`common/SystemNib.h`; window 461 x 181 + text growth, the buttons "Open System Settings" and "Deny" and a help button).  Product / `PEAR_NO_SYSTEM_NIB=1`: our own window with the nib's frames (content 461 x 149; image, title and detail labels in the 340-point column, the three buttons); the texts come from the system loctable when present, else the English ones written here.  Measured on the Mac VM: nib 461 x 184 (3 points of wrapped text), own 461 x 181.

`universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME`.  The dialog was not raised by a real request on the Mac (its XPC message is unknown).  Open System Settings opens the Privacy pane.  Not run on pearOS.
