# NetAuthAgent

**Error alert measured** on the Mac VM (`open smb://127.0.0.1/nothere`: 260 x 282 at (510, 135); ours opens at the same frame); **credential windows layout measured from the bundle's nibs** (AuthDialog 430 x 286, VolumePassword 420 x 140, loaded at run time through `common/SystemNib.h`).  `NetAuthAgent --error CONNECTION_FAILED --info NO_SERVER --server NAME`, `--auth smb|afp|webdav|ftp --server NAME [--user NAME]`, `--volume NAME`; the answer is printed as `authResponse=connect|cancel;user=..;password=..;remember=..`.  Checked on the Mac VM: typing a password and Return gave `authResponse=connect;user=alex;password=secret`.

Not measured: when each dialog shows (XPC `com.apple.netauth.*`), the progress panel, share picker, change-password window.  There is no mount (pearOS has no NetFS).  Not run on pearOS.
