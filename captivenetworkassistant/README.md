# Captive Network Assistant

**Two layouts, same geometry.**  Dev stage: the nib CNAWindowController of the Mac's own bundle, loaded at run time (`common/SystemNib.h`).  Product / `PEAR_NO_SYSTEM_NIB=1`: our own window built from the geometry read from that nib (515 x 302; bar 37 high with Cancel, the previous / next segmented control, progress, the lock button and the address field; our texts).  Both windows measured 515 x 302 on the Mac VM.  The web view above the bar is a WKWebView in both.

`Captive Network Assistant [--ssid NAME] http://portal`.  **Guessed:** the window title (JOIN_SSID / JOIN_GENERIC; the nib has none), the lock button's behaviour, and nothing starts it (configd).  Checked on the Mac VM: http://example.com loads.  Not run on pearOS.
