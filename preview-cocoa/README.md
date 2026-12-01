# Preview.app

A Mach-O AppKit program for pearOS that shows images (`NSImageView`) and PDF documents (PDFKit's `PDFView`), one titled window per file.

    sh build-bsd.sh OUTDIR      # FreeBSD, with the header tree of dyld/tools/sdk (SDK_WORK)

State (2026-12-01), on the ISO:
* an image opens in a titled window, its pixels equal to the file's (needs `com.apple.iohideventsystem` answered: `IOKit/hid-stub`);
* a PDF's pages are drawn on the processor (PDFKit's `PDFPage` into bitmaps, in a scroll view).  `PDFView` is not used: it draws through Metal, and the page stayed white;
* windows larger than about 500 x 500 points need `darwinator` with large out-of-line message data (`tests/c/oolbig.c`);
* started over ssh a program gets no activation; started by launchd the menu bar is Preview's.

Not done: sidebar and page thumbnails, zoom commands, markup, export, printing, opening through LaunchServices (Finder double click), comparison with the Mac's Preview.
