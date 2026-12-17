# Mail

Mail (`com.apple.mail`) as a program on the Mac's AppKit: viewer window (sidebar, message list, message pane), compose window, Apple's menus, and the original's no-account state (Inbox (Read Only) with the Add Account sheet).  Messages are `.emlx` files in `~/Library/Mail/V10/pearOS-Local/<Mailbox>.mbox/Messages` (`MAIL_DIR` overrides the folder).  No IMAP / SMTP: messages come from Import Mailboxes (mbox) or opened `.eml` / `.emlx`; Send cannot deliver and offers to save a draft.  No sample data is shipped (`test/sample/` is for tests only).

    sh build.sh OUTDIR ; sh test/shot.sh "Mail"|PATH out.png     # macOS

Details, comparison with the original and what is not done: `docs/development/apps/mail.md`.

CI: the build-only workflow (`.github/workflows/mail.yml`) waits for a hosted macOS runner; the build and the runs were done on the Mac VM.
