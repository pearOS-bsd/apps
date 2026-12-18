# Captive Network Assistant

`Captive Network Assistant [--ssid NAME] http://portal` loads the portal page in a WKWebView window titled "Join <NAME>" (texts from the system app's loctable).  The Mac's window layout was NOT measured (it cannot be raised without a portal from configd); the layout is a guess.  Checked on the Mac VM: http://example.com loads (AX tree shows the page).  Not done: certificate alerts, form warning, auto-fill, and the configd side that starts it.  Not run on pearOS.
