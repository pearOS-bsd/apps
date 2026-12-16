# Digital Color Meter

Our `/System/Applications/Utilities/Digital Color Meter.app` (`com.apple.DigitalColorMeter`): the magnifier of the pixels under the pointer, the colour of the middle of them in one of eight colour spaces, and the three values in decimal, hexadecimal, percentage or float form.

* Window 409 x 217 (title bar 32); controls placed until the accessibility API of this program reports the numbers of the original's (`test/` and `docs`: `pop up button` 247 x 22, the slider 78 x 20 with a 10 x 18 knob, the R / G / B labels 15 x 18 and so on): the same tree except the unlabeled groups.
* View menu: Lock Position, Lock X, Lock Y, Magnification 1x 2x 4x 8x, Display Values, Update Continuously, Show Mouse Location; Color menu: Copy Color as Text (tab separated values, as the original), Copy Color as Image; Window and Help as any application.  `test/menu-reference.txt` is the original's menu tree.
* Settings in the ByHost preferences `com.apple.DigitalColorMeter2` (`colorSpace` = the pop up's index, `displayMode` 0 decimal / 1 hexadecimal / 2 percentage / 3 float, `showMouseLocation`, `updateContinuously`); the window frame in `com.apple.DigitalColorMeter` (`NSWindow Frame Digital Color Meter Window`).  The magnification and the aperture are not kept.
* Values: native values follow the format menu; every other space is shown as floats with three decimals (as the original); `L*a*b*` shows L*, a*, b*.

    sh build.sh OUTDIR       # macOS;  sh test/shot.sh "Digital Color Meter" a.png  /  sh test/shot.sh PATH.app o.png   compare

Compared with the original on the Mac VM (macOS 26.7.2, 2026-12-15), the pointer at 900,150 and default settings: the window area (440 x 240 points) differs in 1.2 % of the pixels before the slider was set to the small size (the knob, the swatch edge and text anti-aliasing); the accessibility tree of the window is equal in position and size for every control that has a label.  Not compared: the menu tree (the item list is the original's, enabled states not read), Lock X / Lock Y, the other colour spaces' numbers, Copy Color as Image, full screen, the About panel, the Help book.
On a Mac the first start of an ad hoc built copy asks for screen recording.
On pearOS (the Mac-built binary on the FreeBSD VM, 2026-12-15, lab stack): the process starts and then stops in `NSWindow initWithContentRect:` for a titled window (nothing is drawn; Stickies, which is borderless, draws): not found yet.  No FreeBSD build (needs AppKit declarations).
