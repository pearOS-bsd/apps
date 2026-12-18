/* Preview (com.apple.Preview) as a program built on the Mac's AppKit and PDFKit (the BSD build of this directory, main.m, loads the
 * frameworks at run time and stays as it is).  Measured on the Mac VM (macOS 26.7.2, vGPU, 2026-12-17/18):
 * a document window (a one-page PDF: 960 x 655 at (4,34)), NSSplitViewController with the thumbnail sidebar (hidden at first), the page
 * area, title "name" with the subtitle "1 page", and a toolbar: View (sidebar menu button), Zoom (out, actual size, in), Highlight
 * (+ menu), Remove Background, Rotate, Form Filling, Markup, Inspector, Share, Search.  Menus: Preview, File, Edit, View, Go, Tools,
 * Window, Help (MenuSpecData.h, accessibility API).  Preferences read: PVPDFLastSidebarWidth, "NSToolbar Configuration CommonToolbar_v5.1".
 * Written: opening PDFs and images (an image becomes a one-page document), zoom, view modes, rotate, find, go to page, thumbnails,
 * sidebar toggle, share, print, copy, select all.  Not written (items and buttons are disabled): saving and exporting, markup and
 * annotation tools, form filling, inspector, crop, redact, signatures, tabs, import, screenshots, soft proof, permissions.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <PDFKit/PDFKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "../../../common/MenuSpec.h"
#import "../../../common/SafeSymbol.h"
#import "MenuSpecData.h"

@interface PVWin : NSObject <NSToolbarDelegate, NSWindowDelegate, NSSplitViewDelegate>
@property (strong) NSWindow *win; @property (strong) PDFView *pdf; @property (strong) PDFThumbnailView *thumbs; @property (strong) NSSplitViewController *split; @property (strong) NSSplitViewItem *side; @property (strong) NSSearchField *search;
- (instancetype)initWithURL: (NSURL *)u;
@end

static NSMutableArray<PVWin *> *gWins; static NSInteger gOpened;
__attribute__((constructor)) static void initWins(void) { gWins = [NSMutableArray array]; }
static PVWin *Front(void) { for (PVWin *w in gWins) if (w.win == NSApp.keyWindow || w.win == NSApp.mainWindow) return w; return gWins.lastObject; }

@implementation PVWin
- (instancetype)initWithURL: (NSURL *)u {
	if (!(self = [super init])) return nil;
	PDFDocument *doc = [[PDFDocument alloc] initWithURL: u];
	if (!doc) { NSImage *im = [[NSImage alloc] initWithContentsOfURL: u]; PDFPage *pg = im ? [[PDFPage alloc] initWithImage: im] : nil; if (pg) { doc = [PDFDocument new]; [doc insertPage: pg atIndex: 0]; } }
	if (!doc) return nil;
	_pdf = [PDFView new]; _pdf.document = doc; _pdf.autoScales = YES; _pdf.displayMode = kPDFDisplaySinglePageContinuous; _pdf.displayBox = kPDFDisplayBoxCropBox;
	_thumbs = [PDFThumbnailView new]; _thumbs.PDFView = _pdf; _thumbs.thumbnailSize = NSMakeSize(100, 130);
	NSViewController *sv = [NSViewController new]; sv.view = _thumbs; NSViewController *cv = [NSViewController new]; cv.view = _pdf;
	_split = [NSSplitViewController new];
	_side = [NSSplitViewItem sidebarWithViewController: sv]; _side.minimumThickness = 120; _side.maximumThickness = 300; _side.collapsed = YES;
	[_split addSplitViewItem: _side]; [_split addSplitViewItem: [NSSplitViewItem contentListWithViewController: cv]];
	_win = [NSWindow windowWithContentViewController: _split]; _win.delegate = self; _win.releasedWhenClosed = NO;
	_win.styleMask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable;
	_win.title = u.lastPathComponent; _win.subtitle = doc.pageCount == 1 ? @"1 page" : [NSString stringWithFormat: @"%lu pages", (unsigned long)doc.pageCount]; _win.representedURL = u;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"CommonToolbar_v5.1"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; _win.toolbar = tb;
	[_win setContentSize: NSMakeSize(960, 603)];
	NSRect sf = NSScreen.mainScreen.frame; [_win setFrameTopLeftPoint: NSMakePoint(4 + 22 * (gOpened % 8), NSMaxY(sf) - 34 - 22 * (gOpened % 8))]; gOpened++;
	[_win makeKeyAndOrderFront: nil];
	return self;
}
- (void)windowWillClose: (NSNotification *)n { [gWins removeObject: self]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[@"PVView", NSToolbarFlexibleSpaceItemIdentifier, @"PVZoom", NSToolbarFlexibleSpaceItemIdentifier, @"PVHighlight", @"PVRemoveBG", @"PVRotate", @"PVForm", @"PVMarkup", @"PVInspector", NSToolbarSpaceItemIdentifier, @"PVShare", @"PVSearch"]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)plain: (NSString *)i sym: (NSString *)s label: (NSString *)l act: (SEL)a on: (BOOL)en {
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: s accessibilityDescription: l]; it.label = l; it.toolTip = l; it.bordered = YES; it.target = self; it.action = a; it.enabled = en; return it;
}
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)f {
	if ([i isEqual: @"PVView"]) { NSMenuToolbarItem *it = [[NSMenuToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage pearSymbol: @"sidebar.left" accessibilityDescription: @"View"]; it.label = @"View"; it.showsIndicator = YES; NSMenu *m = [NSMenu new];
		[m addItemWithTitle: @"Hide Sidebar" action: @selector(toggleSide:) keyEquivalent: @""].target = self; [m addItemWithTitle: @"Thumbnails" action: @selector(toggleSide:) keyEquivalent: @""].target = self; it.menu = m; return it; }
	if ([i isEqual: @"PVZoom"]) { NSArray *sy = @[@"minus.magnifyingglass", @"1.magnifyingglass", @"plus.magnifyingglass"]; NSMutableArray *ims = [NSMutableArray array]; NSArray *lb = @[@"Zoom Out", @"Actual Size", @"Zoom In"]; for (NSUInteger k = 0; k < 3; k++) [ims addObject: [NSImage pearSymbol: sy[k] accessibilityDescription: lb[k]]];
		NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: ims selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: lb target: self action: @selector(zoomSeg:)]; g.label = @"Zoom"; return g; }
	if ([i isEqual: @"PVHighlight"]) return [self plain: i sym: @"highlighter" label: @"Highlight" act: NULL on: NO];
	if ([i isEqual: @"PVRemoveBG"]) return [self plain: i sym: @"wand.and.stars" label: @"Remove Background" act: NULL on: NO];
	if ([i isEqual: @"PVRotate"]) return [self plain: i sym: @"rotate.left" label: @"Rotate" act: @selector(rotateLeft:) on: YES];
	if ([i isEqual: @"PVForm"]) return [self plain: i sym: @"signature" label: @"Form Filling" act: NULL on: NO];
	if ([i isEqual: @"PVMarkup"]) return [self plain: i sym: @"pencil.tip.crop.circle" label: @"Markup" act: NULL on: NO];
	if ([i isEqual: @"PVInspector"]) return [self plain: i sym: @"info.circle" label: @"Inspector" act: NULL on: NO];
	if ([i isEqual: @"PVShare"]) { NSSharingServicePickerToolbarItem *it = [[NSSharingServicePickerToolbarItem alloc] initWithItemIdentifier: i]; it.label = @"Share"; it.delegate = (id)self; return it; }
	if ([i isEqual: @"PVSearch"]) { NSSearchToolbarItem *it = [[NSSearchToolbarItem alloc] initWithItemIdentifier: i]; it.searchField.placeholderString = @"Search"; it.searchField.target = self; it.searchField.action = @selector(find:); _search = it.searchField; return it; }
	return nil;
}
- (NSArray *)itemsForSharingServicePickerToolbarItem: (NSSharingServicePickerToolbarItem *)it { return self.win.representedURL ? @[self.win.representedURL] : @[]; }
- (void)toggleSide: (id)s { [_split toggleSidebar: s]; }
- (void)zoomSeg: (NSToolbarItemGroup *)g { NSInteger k = g.selectedIndex; if (k == 0) [_pdf zoomOut: nil]; else if (k == 1) { _pdf.autoScales = NO; _pdf.scaleFactor = 1; } else [_pdf zoomIn: nil]; }
- (void)find: (NSSearchField *)f { PDFDocument *d = _pdf.document; if (!f.stringValue.length) { _pdf.highlightedSelections = nil; return; } NSArray *r = [d findString: f.stringValue withOptions: NSCaseInsensitiveSearch]; for (PDFSelection *s in r) s.color = NSColor.yellowColor; _pdf.highlightedSelections = r; if (r.count) { [_pdf setCurrentSelection: r.firstObject]; [_pdf goToSelection: r.firstObject]; } }
- (void)rotateLeft: (id)s { PDFPage *p = _pdf.currentPage; if (p) p.rotation = (p.rotation + 270) % 360; [_pdf layoutDocumentView]; }
- (void)rotateRight: (id)s { PDFPage *p = _pdf.currentPage; if (p) p.rotation = (p.rotation + 90) % 360; [_pdf layoutDocumentView]; }
@end

@interface PVApp : NSObject <NSApplicationDelegate> @end
@implementation PVApp
- (void)openURL: (NSURL *)u { u = u.URLByResolvingSymlinksInPath; for (PVWin *x in gWins) if ([x.win.representedURL.URLByResolvingSymlinksInPath isEqual: u]) { [x.win makeKeyAndOrderFront: nil]; return; } PVWin *w = [[PVWin alloc] initWithURL: u]; if (w) { [gWins addObject: w]; [NSDocumentController.sharedDocumentController noteNewRecentDocumentURL: u]; } else NSBeep(); }
- (void)openDocument: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowsMultipleSelection = YES; p.allowedContentTypes = @[UTTypePDF, UTTypeImage]; if ([p runModal] == NSModalResponseOK) for (NSURL *u in p.URLs) [self openURL: u]; }
- (void)application: (NSApplication *)a openURLs: (NSArray<NSURL *> *)us { for (NSURL *u in us) [self openURL: u]; }
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { [self openURL: [NSURL fileURLWithPath: f]]; return YES; }
#define FW(name, expr) - (void)name: (id)s { PVWin *w = Front(); if (w) { expr; } }
FW(closeWin, [w.win performClose: nil])
FW(zoomIn, [w.pdf zoomIn: nil])
FW(zoomOut, [w.pdf zoomOut: nil])
FW(actualSize, w.pdf.autoScales = NO; w.pdf.scaleFactor = 1)
FW(zoomFit, w.pdf.autoScales = YES)
FW(contScroll, w.pdf.displayMode = kPDFDisplaySinglePageContinuous)
FW(singlePage, w.pdf.displayMode = kPDFDisplaySinglePage)
FW(twoPages, w.pdf.displayMode = kPDFDisplayTwoUpContinuous)
FW(toggleSidebar, [w.split toggleSidebar: nil])
FW(rotL, [w rotateLeft: nil])
FW(rotR, [w rotateRight: nil])
FW(doCopy, [w.pdf copy: nil])
FW(doSelectAll, [w.pdf selectAll: nil])
FW(doPrint, [w.pdf printWithInfo: NSPrintInfo.sharedPrintInfo autoRotate: YES pageScaling: kPDFPrintPageScaleToFit])
FW(nextPage, [w.pdf goToNextPage: nil])
FW(prevPage, [w.pdf goToPreviousPage: nil])
FW(doFind, [w.win makeFirstResponder: w.search])
- (void)goToPage: (id)s {
	PVWin *w = Front(); if (!w) return; NSAlert *a = [NSAlert new]; a.messageText = @"Go to Page"; a.informativeText = [NSString stringWithFormat: @"Page number (1 to %lu):", (unsigned long)w.pdf.document.pageCount];
	NSTextField *f = [NSTextField textFieldWithString: @"1"]; f.frame = NSMakeRect(0, 0, 120, 24); a.accessoryView = f; [a addButtonWithTitle: @"Go"]; [a addButtonWithTitle: @"Cancel"];
	if ([a runModal] == NSAlertFirstButtonReturn) { NSInteger n = f.integerValue; if (n >= 1 && n <= (NSInteger)w.pdf.document.pageCount) [w.pdf goToPage: [w.pdf.document pageAtIndex: n - 1]]; }
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	@try {
		NSDictionary *act = @{@"Open…": @"openDocument:", @"Close Window": @"closeWin:", @"Print…": @"doPrint:", @"Copy": @"doCopy:", @"Select All": @"doSelectAll:", @"Find…": @"doFind:", @"Hide Sidebar": @"toggleSidebar:", @"Show Sidebar": @"toggleSidebar:",
			@"Thumbnails": @"toggleSidebar:", @"Continuous Scroll": @"contScroll:", @"Single Page": @"singlePage:", @"Two Pages": @"twoPages:", @"Actual Size": @"actualSize:", @"Zoom to Fit": @"zoomFit:", @"Zoom In": @"zoomIn:", @"Zoom Out": @"zoomOut:",
			@"Rotate Left": @"rotL:", @"Rotate Right": @"rotR:", @"Go to Page…": @"goToPage:", @"Up": @"prevPage:", @"Down": @"nextPage:"};
		NSMenu *bar = MSBuild(kMenuSpec, @"Preview", act, self, @{}); NSApp.mainMenu = bar;
		for (NSMenuItem *mi in bar.itemArray) {
			if (mi == bar.itemArray.firstObject) for (NSMenuItem *x in mi.submenu.itemArray) if ([x.title isEqual: @"Services"]) { NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; x.submenu = sv; NSApp.servicesMenu = sv; }
			if ([mi.title isEqual: @"Window"]) NSApp.windowsMenu = mi.submenu; if ([mi.title isEqual: @"Help"]) NSApp.helpMenu = mi.submenu;
		}
	} @catch (NSException *e) { NSLog(@"Preview: menu bar not built: %@", e); }
	[NSApp activateIgnoringOtherApps: YES];
	[self performSelector: @selector(afterLaunch) withObject: nil afterDelay: 0.8];
}
/* files named on the command line (LaunchServices passes them to application:openFile: instead); with none open at all, the Open panel */
- (void)afterLaunch {
	NSArray *args = NSProcessInfo.processInfo.arguments; for (NSUInteger k = 1; k < args.count; k++) if ([args[k] hasPrefix: @"/"]) [self openURL: [NSURL fileURLWithPath: args[k]]];
	if (!gWins.count) [self openDocument: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { if (!i.action) return NO; return Front() != nil || i.action == @selector(openDocument:) || i.action == @selector(terminate:) || i.action == @selector(hide:) || i.action == @selector(hideOtherApplications:) || i.action == @selector(unhideAllApplications:) || i.action == @selector(orderFrontStandardAboutPanel:); }
@end

int main(void) {
	@autoreleasepool { NSApplication *app = [NSApplication sharedApplication]; PVApp *d = [PVApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular; [app run]; }
	return 0;
}
