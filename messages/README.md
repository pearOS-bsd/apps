# Messages

Messages (`com.apple.MobileSMS`) as a program on the Mac's AppKit: starts with the original's not-signed-in window (Sign in to iMessage with your Apple Account); Cancel shows the conversation window (list with search, bubbles, New Message, Apple's menus).  Conversations are in a SQLite database with the table and column names of Apple's `chat.db`, at `~/Library/Messages/pearOS-Local/chat.db` (`MESSAGES_DIR` overrides the folder).  The iMessage / SMS service is out of scope: Sign In says so and sent messages are stored as "Not Delivered".  No sample data is shipped (`test/seed.sh` is for tests only).

    sh build.sh OUTDIR ; sh test/shot.sh "Messages"|PATH out.png     # macOS (links libsqlite3)

Details, comparison with the original and what is not done: `docs/development/apps/messages.md`.

CI: the build-only workflow (`.github/workflows/messages.yml`) waits for a hosted macOS runner; the build and the runs were done on the Mac VM.
