/* Stickies (com.apple.Stickies): notes on the desktop.  Written from what the program of macOS 26.7.2 shows and stores (menus read with the accessibility API, window geometry, colours and the
 * saved state read from its files; docs/development/DEFAULT-APPS.md): a borderless note with a coloured spine (12 pt) that has a close box, a zoom box and a collapse box, rich text in it, six
 * colours, floating and translucent notes, and the notes kept as RTFD packages with the state in `.SavedStickiesState` of the Stickies folder. */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#define SPINE 12.0
static NSString *StickiesDir(void) {
	const char *e = getenv("STICKIES_DIR");       /* tests keep their notes elsewhere */
	if (e && *e) return @(e);
	NSString *h = NSHomeDirectory();
	if ([h containsString: @"/Library/Containers/com.apple.Stickies/Data"]) return [h stringByAppendingPathComponent: @"Library/Stickies"];
	return [h stringByAppendingPathComponent: @"Library/Containers/com.apple.Stickies/Data/Library/Stickies"];
}

/* the six colours of the Color menu, in its order: spine, sticky, control, highlight (read from the saved state of the Mac's program) */
static const struct { NSString *name; int c[4][3]; } kColors[6] = {
	{ @"Yellow", { { 254, 234, 61 }, { 254, 244, 156 }, { 219, 197, 3 }, { 188, 169, 2 } } },
	{ @"Blue",   { { 137, 240, 255 }, { 173, 244, 255 }, { 36, 208, 233 }, { 2, 188, 215 } } },
	{ @"Green",  { { 131, 254, 131 }, { 178, 255, 161 }, { 81, 187, 81 }, { 72, 162, 72 } } },
	{ @"Pink",   { { 255, 178, 178 }, { 255, 199, 199 }, { 248, 127, 127 }, { 226, 117, 117 } } },
	{ @"Purple", { { 155, 182, 254 }, { 182, 202, 255 }, { 125, 155, 235 }, { 117, 145, 220 } } },
	{ @"Gray",   { { 218, 218, 218 }, { 238, 238, 238 }, { 168, 168, 168 }, { 158, 158, 158 } } },
};
static NSColor *ColorOf(int color, int part) { return [NSColor colorWithSRGBRed: kColors[color].c[part][0] / 255.0 green: kColors[color].c[part][1] / 255.0 blue: kColors[color].c[part][2] / 255.0 alpha: 1]; }
static NSDictionary *ColorDict(int color, int part) { return @{ @"Red": @(kColors[color].c[part][0] / 255.0), @"Green": @(kColors[color].c[part][1] / 255.0), @"Blue": @(kColors[color].c[part][2] / 255.0), @"Alpha": @1 }; }
static int ColorIndexFromDict(NSDictionary *d) {
	for (int i = 0; i < 6; i++) if (labs(lround([d[@"Red"] doubleValue] * 255) - kColors[i].c[1][0]) <= 1 && labs(lround([d[@"Green"] doubleValue] * 255) - kColors[i].c[1][1]) <= 1 && labs(lround([d[@"Blue"] doubleValue] * 255) - kColors[i].c[1][2]) <= 1) return i;
	return 0;
}

@class SNNote;
@interface SNNoteView : NSView
@property (weak) SNNote *note;
@end
@interface SNWindow : NSWindow
@end
@interface SNNote : NSObject <NSWindowDelegate, NSTextViewDelegate>
- (NSInteger)zindex;
@property (strong) SNWindow *window;
@property (strong) NSTextView *text;
@property (strong) NSScrollView *scroll;
@property (copy) NSString *uuid;
@property (assign) int color;
@property (nonatomic, assign) BOOL floating, translucent;
@property (assign) BOOL collapsed;
@property (assign) NSSize expandedSize;
@property (assign) double expandFrameY;
- (instancetype)initWithUUID: (NSString *)uuid color: (int)color frame: (NSRect)frame;
- (void)save;
- (void)toggleCollapse;
- (void)applyColor;
@end

static NSMutableArray<SNNote *> *gNotes;

@implementation SNWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }
@end

@implementation SNNoteView
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)dirty {
	SNNote *n = self.note; if (!n) return;
	NSRect b = self.bounds;
	[ColorOf(n.color, 1) setFill]; NSRectFill(b);
	if (!n.window.isKeyWindow) return;       /* only the front note shows its spine and boxes: the others are the colour of the paper up to the top */
	NSRect spine = NSMakeRect(0, 0, b.size.width, SPINE);
	[ColorOf(n.color, 0) setFill]; NSRectFill(spine);
	/* no lit edge of our own: the window system puts a 10 % white line on the top of a window (the Mac's note shows exactly that) */
	NSColor *ctl = ColorOf(n.color, 2), *face = ColorOf(n.color, 1);
	/* close box: 8 x 8, 12 from the left */
	NSRect cb = NSMakeRect(12, 2, 8, 8);
	[ctl setFill]; NSRectFill(cb); [face setFill]; NSRectFill(NSInsetRect(cb, 1, 1));
	/* collapse box: 12 from the right, a band of shade at the top; zoom box: a triangle, 4 to its left */
	NSRect kb = NSMakeRect(b.size.width - 20, 2, 8, 8);
	[ctl setFill]; NSRectFill(kb); [face setFill]; NSRectFill(NSInsetRect(kb, 1, 1));
	[[ctl colorWithAlphaComponent: 0.5] setFill]; NSRectFillUsingOperation(NSMakeRect(kb.origin.x + 1, kb.origin.y + 1, 6, 3), NSCompositingOperationSourceOver);
	NSRect zb = NSMakeRect(b.size.width - 32, 2, 8, 8);
	/* the zoom box: a right triangle, 1 pixel lines on pixel centres, the right angle at the bottom right */
	NSBezierPath *tri = [NSBezierPath bezierPath]; tri.lineWidth = 1;
	[tri moveToPoint: NSMakePoint(NSMinX(zb) + 0.5, NSMaxY(zb) - 0.5)]; [tri lineToPoint: NSMakePoint(NSMaxX(zb) - 0.5, NSMinY(zb) + 0.5)]; [tri lineToPoint: NSMakePoint(NSMaxX(zb) - 0.5, NSMaxY(zb) - 0.5)]; [tri closePath];
	[face setFill]; [tri fill]; [ctl setStroke]; [tri stroke];
}
- (NSRect)closeBox { return NSMakeRect(8, 0, 16, SPINE); }
- (void)mouseDown: (NSEvent *)e {
	SNNote *n = self.note; NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	if (p.y > SPINE) return;
	if (p.x >= 12 && p.x < 20) { [n.window performClose: nil]; return; }                  /* close box */
	if (p.x >= self.bounds.size.width - 20 && p.x < self.bounds.size.width - 12) { [n toggleCollapse]; return; }        /* collapse box */
	if (p.x >= self.bounds.size.width - 32 && p.x < self.bounds.size.width - 24) { [n.window zoom: nil]; return; }      /* zoom box */
	if (e.clickCount == 2) { [n toggleCollapse]; return; }                                /* a double click on the spine collapses */
	[n.window makeKeyAndOrderFront: nil];
	[n.window performWindowDragWithEvent: e];
}
@end

@implementation SNNote
- (instancetype)initWithUUID: (NSString *)uuid color: (int)color frame: (NSRect)frame {
	if (!(self = [super init])) return nil;
	self.uuid = uuid ?: NSUUID.UUID.UUIDString; self.color = color; self.expandedSize = frame.size;
	self.window = [[SNWindow alloc] initWithContentRect: frame styleMask: NSWindowStyleMaskBorderless | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	self.window.releasedWhenClosed = NO; self.window.delegate = self; self.window.hasShadow = YES; self.window.minSize = NSMakeSize(120, 40);
	SNNoteView *v = [[SNNoteView alloc] initWithFrame: NSMakeRect(0, 0, frame.size.width, frame.size.height)]; v.note = self; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, SPINE, frame.size.width, frame.size.height - SPINE)]; self.scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.scroll.hasVerticalScroller = YES; self.scroll.autohidesScrollers = YES; self.scroll.drawsBackground = NO; self.scroll.borderType = NSNoBorder;
	NSTextView *t = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, frame.size.width, 100)];
	t.minSize = NSMakeSize(0, 0); t.maxSize = NSMakeSize(1e7, 1e7); t.verticallyResizable = YES; t.horizontallyResizable = NO; t.autoresizingMask = NSViewWidthSizable;
	t.textContainer.widthTracksTextView = YES; t.textContainerInset = NSMakeSize(6, 6); t.richText = YES; t.importsGraphics = YES; t.allowsUndo = YES; t.usesFontPanel = YES; t.usesRuler = NO;
	t.drawsBackground = NO; t.font = [NSFont fontWithName: @"Helvetica" size: 12]; t.delegate = self; t.automaticSpellingCorrectionEnabled = YES; t.continuousSpellCheckingEnabled = YES;
	self.text = t; self.scroll.documentView = t;
	[v addSubview: self.scroll]; self.window.contentView = v;
	[self applyColor];
	return self;
}
- (void)applyColor { self.text.insertionPointColor = NSColor.blackColor; self.text.selectedTextAttributes = @{ NSBackgroundColorAttributeName: ColorOf(self.color, 3) }; [self.window.contentView setNeedsDisplay: YES]; self.window.backgroundColor = ColorOf(self.color, 1); }
- (NSString *)titleFromText { NSString *s = self.text.string; NSRange r = [s rangeOfCharacterFromSet: NSCharacterSet.newlineCharacterSet]; NSString *l = r.location == NSNotFound ? s : [s substringToIndex: r.location]; return l.length ? [l stringByAppendingString: @"…"] : @"Untitled"; }
- (void)textDidChange: (NSNotification *)n { self.window.title = [self titleFromText]; [self scheduleSave]; }
- (void)scheduleSave { [NSObject cancelPreviousPerformRequestsWithTarget: self selector: @selector(save) object: nil]; [self performSelector: @selector(save) withObject: nil afterDelay: 1.0]; }
- (void)windowDidBecomeKey: (NSNotification *)n { [self.window.contentView setNeedsDisplay: YES]; }
- (void)windowDidResignKey: (NSNotification *)n { [self.window.contentView setNeedsDisplay: YES]; }
- (void)windowDidMove: (NSNotification *)n { [self scheduleSave]; }
- (void)windowDidResize: (NSNotification *)n { if (!self.collapsed) self.expandedSize = self.window.frame.size; [self scheduleSave]; }
- (BOOL)windowShouldClose: (id)w {
	[gNotes removeObject: self];       /* a closed note is gone: its package is removed */
	[[NSFileManager defaultManager] removeItemAtPath: [[StickiesDir() stringByAppendingPathComponent: self.uuid] stringByAppendingPathExtension: @"rtfd"] error: NULL];
	[(id)NSApp.delegate performSelector: @selector(saveState)];
	return YES;
}
- (void)toggleCollapse {
	NSRect f = self.window.frame;
	if (!self.collapsed) { self.expandedSize = f.size; self.expandFrameY = f.origin.y; self.collapsed = YES; self.scroll.hidden = YES; NSRect n = NSMakeRect(f.origin.x, NSMaxY(f) - SPINE, f.size.width, SPINE); self.window.minSize = NSMakeSize(120, SPINE); [self.window setFrame: n display: YES animate: YES]; }
	else { self.collapsed = NO; self.window.minSize = NSMakeSize(120, 40); NSRect n = NSMakeRect(f.origin.x, NSMaxY(f) - self.expandedSize.height, self.expandedSize.width, self.expandedSize.height); [self.window setFrame: n display: YES animate: YES]; self.scroll.hidden = NO; }
	[self scheduleSave];
}
- (void)setFloating: (BOOL)f { _floating = f; self.window.level = f ? NSFloatingWindowLevel : NSNormalWindowLevel; }
- (void)setTranslucent: (BOOL)t { _translucent = t; self.window.alphaValue = t ? 0.6 : 1.0; self.window.opaque = !t; }
- (void)save {
	NSString *dir = StickiesDir(); [[NSFileManager defaultManager] createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: NULL];
	NSFileWrapper *w = [self.text.textStorage fileWrapperFromRange: NSMakeRange(0, self.text.textStorage.length) documentAttributes: @{ NSDocumentTypeDocumentAttribute: NSRTFDTextDocumentType } error: NULL];
	NSString *p = [[dir stringByAppendingPathComponent: self.uuid] stringByAppendingPathExtension: @"rtfd"];
	[w writeToURL: [NSURL fileURLWithPath: p] options: NSFileWrapperWritingAtomic originalContentsURL: nil error: NULL];
	[(id)NSApp.delegate performSelector: @selector(saveState)];
}
- (NSInteger)zindex { NSInteger i = 0; for (NSWindow *w in NSApp.orderedWindows) { for (SNNote *n in gNotes) if (n.window == w) { if (n == self) return i; i++; break; } } return i; }       /* 0: the front note */
- (NSDictionary *)state {
	NSRect f = self.window.frame;
	return @{ @"Frame": NSStringFromRect(f), @"ExpandedSize": NSStringFromSize(self.expandedSize), @"ExpandFrameY": @(self.expandFrameY), @"Floating": @(self.floating), @"Translucent": @(self.translucent), @"SpellCheckingTypes": @9155,
		@"UUID": self.uuid, @"ZOrder": @(gNotes.count - [self zindex]),
		@"StickyColor": ColorDict(self.color, 1), @"SpineColor": ColorDict(self.color, 0), @"ControlColor": ColorDict(self.color, 2), @"HighlightColor": ColorDict(self.color, 3) };
}
- (void)loadFromState: (NSDictionary *)d {
	self.floating = [d[@"Floating"] boolValue]; self.translucent = [d[@"Translucent"] boolValue];
	if (d[@"ExpandedSize"]) self.expandedSize = NSSizeFromString(d[@"ExpandedSize"]);
	NSString *p = [[StickiesDir() stringByAppendingPathComponent: self.uuid] stringByAppendingPathExtension: @"rtfd"];
	NSAttributedString *a = [[NSAttributedString alloc] initWithPath: p documentAttributes: NULL];
	if (a) [self.text.textStorage setAttributedString: a];
	self.window.title = [self titleFromText];
}
@end

@interface SNAppDelegate : NSObject <NSApplicationDelegate, NSMenuItemValidation>
- (void)saveState;
@end

static SNNote *Front(void) { for (SNNote *n in gNotes) if (n.window == NSApp.keyWindow) return n; return gNotes.lastObject; }

@implementation SNAppDelegate
- (void)saveState {
	NSMutableArray *a = [NSMutableArray array];
	for (SNNote *n in [gNotes sortedArrayUsingComparator: ^NSComparisonResult(SNNote *x, SNNote *y) { return [@(y.zindex) compare: @(x.zindex)]; }]) [a addObject: n.state];       /* back to front, as the Mac's file */
	NSString *dir = StickiesDir(); [[NSFileManager defaultManager] createDirectoryAtPath: dir withIntermediateDirectories: YES attributes: nil error: NULL];
	[a writeToFile: [dir stringByAppendingPathComponent: @".SavedStickiesState"] atomically: YES];
}
- (SNNote *)newNoteWithColor: (int)color {
	CGFloat n = gNotes.count; NSRect scr = NSScreen.mainScreen.visibleFrame;
	NSRect f = NSMakeRect(69 + 24 * fmod(n, 8), NSMaxY(scr) - 53 - 200 - 24 * fmod(n, 8), 300, 200);
	SNNote *note = [[SNNote alloc] initWithUUID: nil color: color frame: f];
	[gNotes addObject: note]; [note.window makeKeyAndOrderFront: nil]; [note.window makeFirstResponder: note.text]; note.window.title = @"Untitled"; [note save];
	return note;
}
- (void)newNote: (id)s { [self newNoteWithColor: Front() ? Front().color : 0]; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	gNotes = [NSMutableArray array];
	NSArray *st = [NSArray arrayWithContentsOfFile: [StickiesDir() stringByAppendingPathComponent: @".SavedStickiesState"]];
	for (NSDictionary *d in [st sortedArrayUsingComparator: ^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [a[@"ZOrder"] compare: b[@"ZOrder"]]; }]) {
		SNNote *note = [[SNNote alloc] initWithUUID: d[@"UUID"] color: ColorIndexFromDict(d[@"StickyColor"]) frame: NSRectFromString(d[@"Frame"])];
		[note loadFromState: d]; [gNotes addObject: note]; [note.window orderFront: nil];
	}
	if (!gNotes.count) { SNNote *a = [self newNoteWithColor: 0]; a.text.string = @"Make a note of it!"; a.window.title = @"Make a note of it!…"; [a save]; }
	[gNotes.lastObject.window makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (void)applicationWillTerminate: (NSNotification *)n { for (SNNote *x in gNotes) [x save]; [self saveState]; }
- (BOOL)applicationShouldHandleReopen: (NSApplication *)a hasVisibleWindows: (BOOL)f { if (!f) [self newNote: nil]; return YES; }
- (void)setColor: (NSMenuItem *)i { SNNote *n = Front(); n.color = (int)i.tag; [n applyColor]; [n scheduleSave]; }
- (void)collapse: (id)s { [Front() toggleCollapse]; }
- (void)collapseAll: (id)s { for (SNNote *n in [gNotes copy]) if (!n.collapsed) [n toggleCollapse]; }
- (void)closeAll: (id)s { for (SNNote *n in [gNotes copy]) [n.window performClose: nil]; }
- (void)minimizeAll: (id)s { for (SNNote *n in gNotes) [n.window miniaturize: nil]; }
- (void)zoomAll: (id)s { for (SNNote *n in gNotes) [n.window zoom: nil]; }
- (void)floatOnTop: (id)s { SNNote *n = Front(); n.floating = !n.floating; [n scheduleSave]; }
- (void)translucent: (id)s { SNNote *n = Front(); n.translucent = !n.translucent; [n scheduleSave]; }
- (void)bringAllToFront: (id)s { for (SNNote *n in gNotes) [n.window orderFront: nil]; }
- (void)strikethrough: (id)s { NSTextView *t = Front().text; NSRange r = t.selectedRange; if (!r.length) return; BOOL on = [[t.textStorage attribute: NSStrikethroughStyleAttributeName atIndex: r.location effectiveRange: NULL] intValue] == 0; [t.textStorage addAttribute: NSStrikethroughStyleAttributeName value: @(on ? NSUnderlineStyleSingle : 0) range: r]; }
- (void)outline: (id)s { NSTextView *t = Front().text; NSRange r = t.selectedRange; if (!r.length) return; BOOL on = [[t.textStorage attribute: NSStrokeWidthAttributeName atIndex: r.location effectiveRange: NULL] floatValue] == 0; [t.textStorage addAttribute: NSStrokeWidthAttributeName value: @(on ? 3.0 : 0.0) range: r]; }
- (void)importText: (id)s { NSOpenPanel *p = [NSOpenPanel openPanel]; p.allowedContentTypes = @[ [UTType typeWithIdentifier: @"public.text"], [UTType typeWithIdentifier: @"public.rtf"], [UTType typeWithIdentifier: @"com.apple.rtfd"] ]; if ([p runModal] != NSModalResponseOK) return; SNNote *n = [self newNoteWithColor: 0]; NSAttributedString *a = [[NSAttributedString alloc] initWithURL: p.URL options: @{} documentAttributes: nil error: nil]; if (a) { [n.text.textStorage setAttributedString: a]; [n textDidChange: nil]; } }
- (void)exportText: (id)s { SNNote *n = Front(); if (!n) return; NSSavePanel *p = [NSSavePanel savePanel]; p.nameFieldStringValue = [n.window.title stringByReplacingOccurrencesOfString: @"…" withString: @""]; p.allowedContentTypes = @[ [UTType typeWithIdentifier: @"public.rtf"] ]; if ([p runModal] != NSModalResponseOK) return; NSData *d = [n.text.textStorage RTFFromRange: NSMakeRange(0, n.text.textStorage.length) documentAttributes: @{ NSDocumentTypeDocumentAttribute: NSRTFTextDocumentType }]; [d writeToURL: p.URL atomically: YES]; }
- (void)print: (id)s { [Front().text print: s]; }
- (void)help: (id)s { [NSApp showHelp: s]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	SEL a = i.action;
	if (a == @selector(setColor:)) { i.state = Front() && Front().color == i.tag ? NSControlStateValueOn : NSControlStateValueOff; return Front() != nil; }
	if (a == @selector(floatOnTop:)) { i.state = Front().floating ? NSControlStateValueOn : NSControlStateValueOff; return Front() != nil; }
	if (a == @selector(translucent:)) { i.state = Front().translucent ? NSControlStateValueOn : NSControlStateValueOff; return Front() != nil; }
	if (a == @selector(collapse:)) { i.title = Front().collapsed ? @"Expand" : @"Collapse"; return Front() != nil; }
	if (a == @selector(exportText:) || a == @selector(print:) || a == @selector(strikethrough:) || a == @selector(outline:)) return Front() != nil;
	return YES;
}
@end

/* ---- the menus (titles, order, shortcuts as read from the Mac's program) ---- */
static NSMenuItem *Item(NSMenu *m, NSString *title, SEL a, NSString *key, NSEventModifierFlags mods) {
	NSMenuItem *i = [m addItemWithTitle: title action: a keyEquivalent: key ?: @""]; i.keyEquivalentModifierMask = mods; return i;
}
static NSMenu *Sub(NSMenu *m, NSString *title) { NSMenuItem *i = [m addItemWithTitle: title action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: title]; i.submenu = s; return s; }
static NSMenuItem *Tag(NSMenuItem *i, NSInteger t) { i.tag = t; return i; }
#define CMD NSEventModifierFlagCommand
#define SHIFT NSEventModifierFlagShift
#define OPT NSEventModifierFlagOption
#define CTRL NSEventModifierFlagControl

static void BuildMenus(SNAppDelegate *d) {
	NSMenu *bar = [[NSMenu alloc] init]; NSApp.mainMenu = bar;
	NSMenu *app = Sub(bar, @"Stickies");
	Item(app, @"About Stickies", @selector(orderFrontStandardAboutPanel:), nil, 0);
	[app addItem: NSMenuItem.separatorItem];
	NSMenu *svc = Sub(app, @"Services"); NSApp.servicesMenu = svc;
	[app addItem: NSMenuItem.separatorItem];
	Item(app, @"Hide Stickies", @selector(hide:), @"h", CMD); Item(app, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT); Item(app, @"Show All", @selector(unhideAllApplications:), nil, 0);
	[app addItem: NSMenuItem.separatorItem];
	Item(app, @"Quit Stickies", @selector(terminate:), @"q", CMD);
	NSMenu *file = Sub(bar, @"File");
	Item(file, @"New Note", @selector(newNote:), @"n", CMD);
	[file addItem: NSMenuItem.separatorItem];
	Item(file, @"Close", @selector(performClose:), @"w", CMD); Item(file, @"Close All", @selector(closeAll:), @"w", CMD | OPT).alternate = YES;
	[file addItem: NSMenuItem.separatorItem];
	Item(file, @"Import Text…", @selector(importText:), nil, 0); Item(file, @"Export Text…", @selector(exportText:), nil, 0);
	[file addItem: NSMenuItem.separatorItem];
	Item(file, @"Export All to Notes…", @selector(exportAllToNotes:), nil, 0);
	[file addItem: NSMenuItem.separatorItem];
	Item(file, @"Print…", @selector(print:), @"p", CMD);
	NSMenu *edit = Sub(bar, @"Edit");
	Item(edit, @"Undo", @selector(undo:), @"z", CMD); Item(edit, @"Redo", @selector(redo:), @"z", CMD | SHIFT);
	[edit addItem: NSMenuItem.separatorItem];
	Item(edit, @"Cut", @selector(cut:), @"x", CMD); Item(edit, @"Copy", @selector(copy:), @"c", CMD); Item(edit, @"Paste", @selector(paste:), @"v", CMD);
	Item(edit, @"Paste and Match Style", @selector(pasteAsPlainText:), @"v", CMD | OPT | SHIFT); Item(edit, @"Delete", @selector(delete:), nil, 0); Item(edit, @"Select All", @selector(selectAll:), @"a", CMD);
	[edit addItem: NSMenuItem.separatorItem];
	Item(edit, @"Add Link...", @selector(orderFrontLinkPanel:), @"k", CMD);
	[edit addItem: NSMenuItem.separatorItem];
	NSMenu *find = Sub(edit, @"Find");
	Tag(Item(find, @"Find…", @selector(performFindPanelAction:), @"f", CMD), 1); Tag(Item(find, @"Find Next", @selector(performFindPanelAction:), @"g", CMD), 2); Tag(Item(find, @"Find Previous", @selector(performFindPanelAction:), @"g", CMD | SHIFT), 3);
	Tag(Item(find, @"Use Selection for Find", @selector(performFindPanelAction:), @"e", CMD), 7); Item(find, @"Jump to Selection", @selector(centerSelectionInVisibleArea:), @"j", CMD);
	NSMenu *sp = Sub(edit, @"Spelling and Grammar");
	Item(sp, @"Show Spelling and Grammar", @selector(showGuessPanel:), @":", CMD); Item(sp, @"Check Document Now", @selector(checkSpelling:), @";", CMD); [sp addItem: NSMenuItem.separatorItem];
	Item(sp, @"Check Spelling While Typing", @selector(toggleContinuousSpellChecking:), nil, 0); Item(sp, @"Check Grammar With Spelling", @selector(toggleGrammarChecking:), nil, 0); Item(sp, @"Correct Spelling Automatically", @selector(toggleAutomaticSpellingCorrection:), nil, 0);
	NSMenu *su = Sub(edit, @"Substitutions");
	Item(su, @"Show Substitutions", @selector(orderFrontSubstitutionsPanel:), nil, 0); [su addItem: NSMenuItem.separatorItem];
	Item(su, @"Smart Copy/Paste", @selector(toggleSmartInsertDelete:), nil, 0); Item(su, @"Smart Quotes", @selector(toggleAutomaticQuoteSubstitution:), nil, 0); Item(su, @"Smart Dashes", @selector(toggleAutomaticDashSubstitution:), nil, 0);
	Item(su, @"Smart Links", @selector(toggleAutomaticLinkDetection:), nil, 0); Item(su, @"Data Detectors", @selector(toggleAutomaticDataDetection:), nil, 0); Item(su, @"Text Replacement", @selector(toggleAutomaticTextReplacement:), nil, 0);
	NSMenu *tr = Sub(edit, @"Transformations");
	Item(tr, @"Make Upper Case", @selector(uppercaseWord:), nil, 0); Item(tr, @"Make Lower Case", @selector(lowercaseWord:), nil, 0); Item(tr, @"Capitalize", @selector(capitalizeWord:), nil, 0);
	NSMenu *spk = Sub(edit, @"Speech"); Item(spk, @"Start Speaking", @selector(startSpeaking:), nil, 0); Item(spk, @"Stop Speaking", @selector(stopSpeaking:), nil, 0);
	NSMenu *font = Sub(bar, @"Font");
	Item(font, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", CMD);
	Tag(Item(font, @"Bold", @selector(addFontTrait:), @"b", CMD), 2); Tag(Item(font, @"Italic", @selector(addFontTrait:), @"i", CMD), 1); Item(font, @"Underline", @selector(underline:), @"u", CMD);
	Item(font, @"Strikethrough", @selector(strikethrough:), nil, 0); Item(font, @"Outline", @selector(outline:), nil, 0);
	[font addItem: NSMenuItem.separatorItem];
	Tag(Item(font, @"Bigger", @selector(modifyFont:), @"+", CMD), 3); Tag(Item(font, @"Smaller", @selector(modifyFont:), @"-", CMD), 4);
	[font addItem: NSMenuItem.separatorItem];
	NSMenu *k = Sub(font, @"Kern"); Item(k, @"Use Default", @selector(useStandardKerning:), nil, 0); Item(k, @"Use None", @selector(turnOffKerning:), nil, 0); Item(k, @"Tighten", @selector(tightenKerning:), nil, 0); Item(k, @"Loosen", @selector(loosenKerning:), nil, 0);
	NSMenu *l = Sub(font, @"Ligature"); Item(l, @"Use Default", @selector(useStandardLigatures:), nil, 0); Item(l, @"Use None", @selector(turnOffLigatures:), nil, 0); Item(l, @"Use All", @selector(useAllLigatures:), nil, 0);
	NSMenu *b = Sub(font, @"Baseline"); Item(b, @"Use Default", @selector(unscript:), nil, 0); Item(b, @"Superscript", @selector(superscript:), nil, 0); Item(b, @"Subscript", @selector(subscript:), nil, 0); Item(b, @"Raise", @selector(raiseBaseline:), nil, 0); Item(b, @"Lower", @selector(lowerBaseline:), nil, 0);
	[font addItem: NSMenuItem.separatorItem];
	Item(font, @"Show Colors", @selector(orderFrontColorPanel:), @"c", CMD | SHIFT);
	[font addItem: NSMenuItem.separatorItem];
	Item(font, @"Copy Style", @selector(copyFont:), @"c", CMD | OPT); Item(font, @"Paste Style", @selector(pasteFont:), @"v", CMD | OPT);
	NSMenu *col = Sub(bar, @"Color");
	for (int i = 0; i < 6; i++) Tag(Item(col, kColors[i].name, @selector(setColor:), [NSString stringWithFormat: @"%d", i + 1], CMD), i);
	NSMenu *win = Sub(bar, @"Window"); NSApp.windowsMenu = win;
	Item(win, @"Collapse", @selector(collapse:), @"m", CMD); Item(win, @"Collapse All", @selector(collapseAll:), @"m", CMD | OPT).alternate = YES;
	Item(win, @"Minimize", @selector(performMiniaturize:), nil, 0); Item(win, @"Minimize All", @selector(minimizeAll:), nil, 0).alternate = YES;
	Item(win, @"Zoom", @selector(performZoom:), @"m", CMD | SHIFT); Item(win, @"Zoom All", @selector(zoomAll:), @"m", CMD | OPT | SHIFT).alternate = YES;
	[win addItem: NSMenuItem.separatorItem];
	Item(win, @"Float on Top", @selector(floatOnTop:), @"f", CMD | OPT); Item(win, @"Translucent", @selector(translucent:), @"t", CMD | OPT); Item(win, @"Use as Default", @selector(useAsDefault:), nil, 0);
	[win addItem: NSMenuItem.separatorItem];
	NSMenu *ab = Sub(win, @"Arrange By"); Item(ab, @"Color", @selector(arrangeBy:), nil, 0); Item(ab, @"Content", @selector(arrangeBy:), nil, 0); Item(ab, @"Date", @selector(arrangeBy:), nil, 0); Item(ab, @"Location on Screen", @selector(arrangeBy:), nil, 0);
	[ab addItem: NSMenuItem.separatorItem]; Item(ab, @"When Arranging", nil, nil, 0).enabled = NO; Item(ab, @"Collapse All", @selector(arrangeBy:), nil, 0).state = NSControlStateValueOn; Item(ab, @"Expand All", @selector(arrangeBy:), nil, 0); Item(ab, @"Don’t Collapse or Expand", @selector(arrangeBy:), nil, 0);
	Item(win, @"Bring All to Front", @selector(bringAllToFront:), nil, 0); Item(win, @"Arrange in Front", @selector(arrangeInFront:), nil, 0);
	[win addItem: NSMenuItem.separatorItem];
	NSMenu *help = Sub(bar, @"Help"); NSApp.helpMenu = help; Item(help, @"Stickies Help", @selector(help:), @"?", CMD);
	for (NSMenuItem *i in bar.itemArray) for (NSMenuItem *j in i.submenu.itemArray) if (j.action && [d respondsToSelector: j.action]) j.target = d;
}

int main(int argc, const char **argv) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; SNAppDelegate *d = [SNAppDelegate new]; app.delegate = d;
		[app setActivationPolicy: NSApplicationActivationPolicyRegular];
		BuildMenus(d);
		[app run];
	}
	return 0;
}
