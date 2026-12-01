# Preview.app

A Mach-O AppKit program for pearOS that shows images (`NSImageView`) and PDF documents (PDFKit's `PDFView`), one titled window per file.

    sh build-bsd.sh OUTDIR      # FreeBSD, with the header tree of dyld/tools/sdk (SDK_WORK)

State (2026-12-01), tried on the ISO:
* an image opens in a titled window, its pixels equal to the file's (needs `com.apple.iohideventsystem` answered: `IOKit/hid-stub`);
* a PDF opens a window of the page's size, **the page stays white**; it needs the Metal helper, `QuartzCore`'s `default.metallib` on the cache disk and `setSubmissionQueue:` / `setCompletionQueue:` in the Metal driver, and without the helper the program dies;
* PDFKit's text recognition is switched off (it ends in an illegal instruction in `TextRecognition`).

Seen on the way, not Preview's: the window buttons have red and blue exchanged; the Finder draws the thumbnail of an image upside down; the menu bar stays the Finder's while Preview is in front.

Not done: sidebar and page thumbnails, zoom commands, markup, export, printing, opening through LaunchServices (Finder double click), comparison with the Mac's Preview.
