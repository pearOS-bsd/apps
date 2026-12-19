# AinuIM

Our Ainu input method (IMK application, `IMKServer` + `AINInputController`, mode `com.apple.inputmethod.AinuIM.Ainu`).  Structure measured on the Mac VM from Apple's `/System/Library/Input Methods/AinuIM.app`.

State 2026-12-19:
* **Works end to end on the Mac VM.**  Built with `sh build.sh OUT pear` (identifiers com.pear.*, so it sits next to Apple's), installed in `~/Library/Input Methods`, enabled and selected with `test/sel2.m`, typed into TextEdit with key events sent through QMP (`test/typeloop.sh`), it produces the same text as Apple's own Ainu mode for a, ka, tu, ci, hu, sa, as, it, ah, en, ow, ay, aw, ur, ir, er, or, us, is, es, os, ik, ek, ok, isam, irankarapte, akka, ahpe and "ainu itak".  The test harness lags by one string on some pairs, only clean pairs are claimed.
* The -50 of `TISSelectInputSource` was not the plist: `TISEnableInputSource` does not enable a source that is not "from the system" (it opens System Settings instead).  The private `TISEnableInputSourceWithOptions(source, 2)` enables at once (HIToolbox decompiled; docs `INPUT-METHODS.md`).
* The menu icon is drawn by `--make-icon` at build time (our glyph).
* Not run on pearOS: the IMK client side (NSTextInputContext, `imklaunchagent`, launchd jobs) was not tested there.
