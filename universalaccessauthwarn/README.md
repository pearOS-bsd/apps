# universalAccessAuthWarn

**Layout and buttons measured from the bundle** (the nib SecurityWarning of the Mac's own bundle, loaded at run time through `common/SystemNib.h`: window 461 x 181, the buttons "Open System Settings" and "Deny" and a help button; the earlier guess of the button texts was right).  The title and detail texts come from the bundle's loctable.  Without the bundle a plain NSAlert with the same texts is shown (layout NOT the original's).

`universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME`.  The dialog was not raised by a real request on the Mac (its XPC message is unknown); our window grows by the extra text lines (3 points here).  Open System Settings opens the Privacy pane.  Checked on the Mac VM: the window shows (461 x 184).  Not run on pearOS.
