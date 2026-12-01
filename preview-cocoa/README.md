# Preview.app

A Mach-O AppKit program for pearOS that shows images (`NSImageView`) and PDF documents (PDFKit's `PDFView`), one titled window per file.

    sh build-bsd.sh OUTDIR      # FreeBSD, with the header tree of dyld/tools/sdk (SDK_WORK)

State (2026-12-01): builds on FreeBSD; not run yet.

Not done: sidebar and page thumbnails, zoom commands, markup, export, printing, opening through LaunchServices (Finder double click), comparison with the Mac's Preview.
