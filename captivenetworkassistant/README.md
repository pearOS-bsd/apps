# Captive Network Assistant

**Layout measured from the bundle** (the nib CNAWindowController of the Mac's own bundle, loaded at run time through `common/SystemNib.h`): window 515 x 302, a bar 37 high at the bottom with Cancel, the previous / next segmented control, a progress indicator, the lock button and the address field.  The web view above the bar is not in the nib; it is a WKWebView here.  Without the bundle a window with only Cancel is drawn (layout NOT the original's).

`Captive Network Assistant [--ssid NAME] http://portal`.  **Guessed:** the window title (JOIN_SSID / JOIN_GENERIC; the nib has none), the lock button's behaviour, and nothing starts it (configd).  Checked on the Mac VM: http://example.com loads in the 515 x 302 window.  Not run on pearOS.
