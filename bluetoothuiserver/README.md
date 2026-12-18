# BluetoothUIServer

**Layout measured** (loaded from the nibs of the Mac's own bundle at run time through `common/SystemNib.h`; window sizes equal the nib's on the Mac VM: 497 x 191, 515 x 263, 520 x 256, 515 x 258, 515 x 164).  Without the bundle a plain NSAlert is used and the output says `layout=fallback`.

`BluetoothUIServer --mode justworks|passkey|compare|keyboard|insecure --device NAME [--code N]` prints `pairResponse=accept|reject;...`.  Checked on the Mac VM with key presses: Return accepts (justworks, compare, insecure), Escape rejects (keyboard); the passkey window's Connect is not the default button in the nib, so Return does not press it, as on the original.

Not measured: which controller shows when (the XPC requests of `com.apple.bluetoothUIServer`), the SMP variants, failure windows.  Nothing is paired: pearOS has no IOBluetooth / bluetoothd.  `BluetoothSetupAssistant` is not written (its nibs MainWindowController, AutoPairWindowController, a 450 x 352 "Passcode Options" panel and a 707 x 477 "Bluetooth Setup Assistant" window are known).  Not run on pearOS.
