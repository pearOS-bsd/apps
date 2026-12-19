# AinuIM

Our Ainu input method (IMK application, `IMKServer` + `AINInputController`, mode `com.apple.inputmethod.AinuIM.Ainu`).  Structure measured on the Mac VM from Apple's `/System/Library/Input Methods/AinuIM.app` (connection name, controller class, mode, no engine framework).

State 2026-12-19 (honest):
* `AinuIM --convert STRING` works on the Mac VM: `isam` gives イサㇺ, `irankarapte` gives イラㇴカラㇷ゚テ, `ainu itak` gives アイヌ イタㇰ.  The table is written from the Ainu katakana orthography and is a GUESS in the vowel-harmony of final h, r and s and in "ti" / "tu"; Apple's behaviour was NOT compared (typing probes of Apple's mode through TextEdit timed out).
* Built with `sh build.sh OUT pear` (identifiers com.pear.* so it can sit next to Apple's), installed in `~/Library/Input Methods`, registered with `TISRegisterInputSource`: Text Input Sources lists both the input method and the mode, and both could be enabled.
* NOT working end to end: `TISSelectInputSource` of our mode returned -50 and no AinuIM process was started, so typing through it into a text field was never observed.  Apple's own mode could be selected after its bundle was enabled; the difference (our signature, the location, a missing key) is not found yet.
* Not run on pearOS.
