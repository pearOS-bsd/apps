# Contacts

Contacts (`com.apple.AddressBook`) as a program on the Mac's AppKit: card list, card view, edit form, Lists sidebar, Apple's menus.  Cards are vCard 3.0, lists are vCard groups, in `~/Library/Application Support/AddressBook/Sources/pearOS-Local/cards.vcf` (`CONTACTS_DIR` overrides the folder).  Apple's own store and the iCloud / CardDAV accounts are not used.  No sample data is shipped (`test/sample.vcf` is for tests only).

    sh build.sh OUTDIR ; sh test/shot.sh "Contacts"|PATH out.png     # macOS

Details, comparison with the original and what is not done: `docs/development/apps/contacts.md`.

CI: the build-only workflow (`.github/workflows/contacts.yml`) waits for a hosted macOS runner; the build and the runs were done on the Mac VM.
