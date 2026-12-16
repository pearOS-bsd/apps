# Ticket Viewer

Ticket Viewer (`com.apple.Ticket-Viewer`, 4.1 / 45.100.2) as a program on the Mac's AppKit: the list of Kerberos identities and the toolbar (Add Identity, Remove Identity, Set as Default, Change Password) with the labels and symbols of the original.  Identities are read with `klist -A`; Add Identity asks for principal and password and runs `kinit`; Remove runs `kdestroy -c`; Set as Default runs `kswitch -c`.

    sh build.sh OUTDIR ; sh test/shot.sh "Ticket Viewer"|PATH out.png     # macOS

Compared with the original on the Mac VM (2026-12-16): same window position and size, same toolbar (labels, glyphs, enabled state with an empty list), same menu bar titles (Ticket Viewer, Ticket, Edit, Window, Help), same empty striped list.  Not done: ticket details (the original shows the identity's tickets and their expiry in the list when it has them: not compared, no KDC to test with), Change Password sheet (only a message), renewing, the Ticket menu's own items beyond the four, Help book.

CI: the build-only workflow (`.github/workflows/ticketviewer.yml`) waits for a hosted macOS runner; the build and the comparison were done on the Mac VM.
