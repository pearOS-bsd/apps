# Preview (Mac build)

`sh build.sh OUTDIR` on macOS -> `Preview.app` (com.apple.Preview 11.0, 1113.5.3), AppKit + PDFKit, standard NSSplitViewController thumbnail sidebar.
The BSD build of the same directory (`../main.m`, `../build-bsd.sh`) is separate and unchanged.
Measured on the original (Mac VM): document window, toolbar (View menu button, Zoom group, Highlight, Remove Background, Rotate, Form Filling, Markup, Inspector, Share, Search), title with "N page(s)" subtitle, all menus (Preview, File, Edit, View, Go, Tools, Window, Help).
Written: open PDF and images, zoom, view modes, rotate, find, go to page, thumbnails, share, print, copy, select all.  Not written (disabled): save/export, markup and annotation tools, form filling, inspector, crop, redact, signatures, tabs, import, screenshots, soft proof.  Document types: PDF and images only (the original lists 48).
Docs: `docs/development/apps/preview.md`.
