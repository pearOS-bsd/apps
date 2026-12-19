/* TextEdit (com.apple.TextEdit) as a program on the Mac's AppKit: a document based text editor.  The menu bar is the one of the original (src/TEMenu.inc, read from it with the accessibility API), the window
 * is 603 x 505 with the format bar, the ruler and the text, documents are RTF, RTFD, text, HTML, Word, OpenDocument and web archives.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import "../../common/SafeSymbol.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import <objc/message.h>

/* The ruler (NSRulerView with its accessory view) loads AppKit's NSTextRulerAccessory.nib from the bundle of AppKit.  When that nib is missing (a cache disk made before macdeps brought it:
 * macdeps/framework-resources.sh, 2026-12-18) making the text view the first responder of a window with a ruler raises "Could not load nib for text ruler accessory view" and the program
 * then dies in class_createInstance (SIGBUS).  So the ruler is used only when the nib can be found, as on the Mac. */
static BOOL RulerWorks(void) {
	static BOOL ok; static dispatch_once_t once;
	dispatch_once(&once, ^{ ok = [[NSBundle bundleForClass: NSRulerView.class] pathForResource: @"NSTextRulerAccessory" ofType: @"nib"] != nil; });
	return ok;
}
#define kRulerWorks RulerWorks()
static BOOL PrefBool(NSString *k, BOOL d) { id v = [NSUserDefaults.standardUserDefaults objectForKey: k]; return v ? [v boolValue] : d; }

@interface TEDocument : NSDocument
@property (strong) NSTextStorage *storage;
@property (assign) BOOL rich;
@end
@interface TEFormatBar : NSView
@property (weak) NSTextView *text;
- (void)sync;
@end

@implementation TEFormatBar
- (BOOL)isFlipped { return YES; }
- (instancetype)initWithFrame: (NSRect)f text: (NSTextView *)t {
	if (!(self = [super initWithFrame: f])) return nil; self.text = t;
	NSSegmentedControl *style = [NSSegmentedControl segmentedControlWithLabels: @[ @"B", @"I", @"U", @"S" ] trackingMode: NSSegmentSwitchTrackingSelectAny target: self action: @selector(style:)]; style.frame = NSMakeRect(8, 4, 80, 24); style.tag = 1; [self addSubview: style];
	NSColorWell *well = [[NSColorWell alloc] initWithFrame: NSMakeRect(95, 5, 22, 22)]; well.color = NSColor.blackColor; well.target = self; well.action = @selector(color:); [self addSubview: well];
	NSButton *hl = [NSButton buttonWithTitle: @"" target: self action: @selector(highlight:)]; hl.frame = NSMakeRect(122, 4, 26, 24); hl.image = [NSImage pearSymbol: @"highlighter" accessibilityDescription: @"Highlight"] ?: [NSImage pearSymbol: @"paintbrush" accessibilityDescription: @"Highlight"]; hl.bezelStyle = NSBezelStyleToolbar; [self addSubview: hl];
	NSPopUpButton *fam = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(152, 4, 86, 24) pullsDown: NO]; [fam addItemsWithTitles: [NSFontManager.sharedFontManager availableFontFamilies]]; [fam selectItemWithTitle: @"Helvetica"]; fam.target = self; fam.action = @selector(family:); fam.controlSize = NSControlSizeSmall; fam.font = [NSFont systemFontOfSize: 11]; fam.tag = 2; [self addSubview: fam];
	NSPopUpButton *face = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(243, 4, 80, 24) pullsDown: NO]; [face addItemsWithTitles: @[ @"Regular", @"Bold", @"Oblique", @"Bold Oblique", @"Light" ]]; face.controlSize = NSControlSizeSmall; face.font = [NSFont systemFontOfSize: 11]; [self addSubview: face];
	NSComboBox *size = [[NSComboBox alloc] initWithFrame: NSMakeRect(328, 5, 56, 22)]; [size addItemsWithObjectValues: @[ @9, @10, @11, @12, @13, @14, @18, @24, @36, @48, @64, @72 ]]; size.integerValue = 12; size.target = self; size.action = @selector(size:); size.tag = 3; size.font = [NSFont systemFontOfSize: 11]; [self addSubview: size];
	NSSegmentedControl *al = [NSSegmentedControl segmentedControlWithImages: @[ [NSImage pearSymbol: @"text.alignleft" accessibilityDescription: @"Align left"], [NSImage pearSymbol: @"text.aligncenter" accessibilityDescription: @"Center"], [NSImage pearSymbol: @"text.alignright" accessibilityDescription: @"Align right"], [NSImage pearSymbol: @"text.justify" accessibilityDescription: @"Justify"] ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(align:)]; al.frame = NSMakeRect(392, 4, 100, 24); al.selectedSegment = 0; al.tag = 4; [self addSubview: al];
	NSPopUpButton *list = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(500, 4, 56, 24) pullsDown: YES]; [list addItemsWithTitles: @[ @"", @"None", @"Bulleted", @"Numbered" ]]; list.controlSize = NSControlSizeSmall; [self addSubview: list];
	NSPopUpButton *sp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(560, 4, 38, 24) pullsDown: NO]; [sp addItemsWithTitles: @[ @"1.0", @"1.15", @"1.5", @"2.0" ]]; sp.controlSize = NSControlSizeSmall; sp.target = self; sp.action = @selector(spacing:); sp.font = [NSFont systemFontOfSize: 11]; [self addSubview: sp];
	return self;
}
- (void)sync {}
- (void)style: (NSSegmentedControl *)s {
	NSTextView *t = self.text; NSFontManager *fm = NSFontManager.sharedFontManager; NSInteger i = s.selectedSegment; BOOL on = [s isSelectedForSegment: i];
	if (i == 0 || i == 1) { NSMenuItem *m = [NSMenuItem new]; m.tag = i == 0 ? NSBoldFontMask : NSItalicFontMask; [t.window makeFirstResponder: t]; [fm addFontTrait: m]; }
	else if (i == 2) [t underline: nil];
	else { NSRange r = t.selectedRange; [t.textStorage addAttribute: NSStrikethroughStyleAttributeName value: @(on ? NSUnderlineStyleSingle : 0) range: r]; }
}
- (void)color: (NSColorWell *)w { [self.text setTextColor: w.color range: self.text.selectedRange]; }
- (void)highlight: (id)s { [self.text.textStorage addAttribute: NSBackgroundColorAttributeName value: NSColor.yellowColor range: self.text.selectedRange]; }
- (void)family: (NSPopUpButton *)p { NSFont *f = [NSFont fontWithName: p.selectedItem.title size: 12] ?: [NSFontManager.sharedFontManager fontWithFamily: p.selectedItem.title traits: 0 weight: 5 size: 12]; if (f) [NSFontManager.sharedFontManager setSelectedFont: f isMultiple: NO]; [NSFontManager.sharedFontManager convertFont: f]; [self.text setFont: f range: self.text.selectedRange]; }
- (void)size: (NSComboBox *)c { NSRange r = self.text.selectedRange; [self.text.textStorage enumerateAttribute: NSFontAttributeName inRange: r options: 0 usingBlock: ^(NSFont *f, NSRange rr, BOOL *stop) { if (f) [self.text.textStorage addAttribute: NSFontAttributeName value: [NSFontManager.sharedFontManager convertFont: f toSize: c.integerValue] range: rr]; }]; }
- (void)align: (NSSegmentedControl *)s { SEL a[] = { @selector(alignLeft:), @selector(alignCenter:), @selector(alignRight:), @selector(alignJustified:) }; { id t = self.text; void (*f)(id, SEL, id) = (void (*)(id, SEL, id))objc_msgSend; f(t, a[s.selectedSegment], nil); } }
- (void)spacing: (NSPopUpButton *)p { NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.lineHeightMultiple = p.selectedItem.title.doubleValue; [self.text.textStorage addAttribute: NSParagraphStyleAttributeName value: ps range: [self.text.string paragraphRangeForRange: self.text.selectedRange]]; }
@end

@implementation TEDocument
+ (BOOL)autosavesInPlace { return YES; }
+ (BOOL)canConcurrentlyReadDocumentsOfType: (NSString *)t { return YES; }
- (instancetype)init { if ((self = [super init])) { self.rich = PrefBool(@"RichText", YES); self.storage = [[NSTextStorage alloc] init]; [self.storage setAttributedString: [[NSAttributedString alloc] initWithString: @"" attributes: @{ NSFontAttributeName: self.rich ? [NSFont fontWithName: @"Helvetica" size: 12] : [NSFont userFixedPitchFontOfSize: 11] ?: [NSFont systemFontOfSize: 12] }]]; } return self; }
+ (NSArray<NSString *> *)readableTypes { return @[ @"public.rtf", @"com.apple.rtfd", @"public.html", @"com.apple.webarchive", @"org.oasis-open.opendocument.text", @"org.openxmlformats.wordprocessingml.document", @"com.microsoft.word.wordml", @"com.microsoft.word.doc", @"public.plain-text", @"public.text" ]; }
+ (NSArray<NSString *> *)writableTypes { return @[ @"public.rtf", @"com.apple.rtfd", @"public.html", @"com.apple.webarchive", @"org.oasis-open.opendocument.text", @"org.openxmlformats.wordprocessingml.document", @"com.microsoft.word.wordml", @"com.microsoft.word.doc", @"public.plain-text" ]; }
static NSAttributedStringDocumentType DocType(NSString *uti) {
	NSDictionary *m = @{ @"public.rtf": NSRTFTextDocumentType, @"com.apple.rtfd": NSRTFDTextDocumentType, @"public.html": NSHTMLTextDocumentType, @"com.apple.webarchive": NSWebArchiveTextDocumentType, @"org.oasis-open.opendocument.text": NSOpenDocumentTextDocumentType, @"org.openxmlformats.wordprocessingml.document": NSOfficeOpenXMLTextDocumentType, @"com.microsoft.word.wordml": NSWordMLTextDocumentType, @"com.microsoft.word.doc": NSDocFormatTextDocumentType };
	return m[uti] ?: NSPlainTextDocumentType;
}
- (BOOL)readFromFileWrapper: (NSFileWrapper *)w ofType: (NSString *)type error: (NSError **)e {
	NSAttributedString *a; NSDictionary *attrs = nil;
	if ([type isEqualToString: @"com.apple.rtfd"]) a = [[NSAttributedString alloc] initWithRTFDFileWrapper: w documentAttributes: &attrs];
	else a = [[NSAttributedString alloc] initWithData: w.regularFileContents options: @{ NSDocumentTypeDocumentAttribute: DocType(type) } documentAttributes: &attrs error: e];
	if (!a) return NO;
	self.rich = ![DocType(type) isEqualToString: NSPlainTextDocumentType]; [self.storage setAttributedString: a]; return YES;
}
- (NSFileWrapper *)fileWrapperOfType: (NSString *)type error: (NSError **)e {
	NSAttributedStringDocumentType dt = DocType(type); NSRange all = NSMakeRange(0, self.storage.length);
	if ([dt isEqualToString: NSRTFDTextDocumentType]) return [self.storage RTFDFileWrapperFromRange: all documentAttributes: @{ NSDocumentTypeDocumentAttribute: dt }];
	if ([dt isEqualToString: NSPlainTextDocumentType]) return [[NSFileWrapper alloc] initRegularFileWithContents: [self.storage.string dataUsingEncoding: NSUTF8StringEncoding]];
	NSData *d = [self.storage dataFromRange: all documentAttributes: @{ NSDocumentTypeDocumentAttribute: dt } error: e]; return d ? [[NSFileWrapper alloc] initRegularFileWithContents: d] : nil;
}
- (NSString *)fileNameExtensionForType: (NSString *)t saveOperation: (NSSaveOperationType)o { return [UTType typeWithIdentifier: t].preferredFilenameExtension; }
- (void)makeWindowControllers {
	CGFloat cw = 603, ch = 505; NSRect f = NSMakeRect(118, 238, cw, ch);
	NSWindow *w = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	NSScrollView *sv = nil; NSTextView *t = nil;
	@try {
	w.minSize = NSMakeSize(300, 160); w.tabbingMode = NSWindowTabbingModeAutomatic; w.releasedWhenClosed = NO;
	sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 603, 400)]; sv.hasVerticalScroller = YES; sv.hasHorizontalScroller = YES; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.borderType = NSNoBorder;
	NSLayoutManager *lm = [NSLayoutManager new]; [self.storage addLayoutManager: lm];
	NSTextContainer *tc = [[NSTextContainer alloc] initWithSize: NSMakeSize(1e7, 1e7)]; tc.widthTracksTextView = NO; [lm addTextContainer: tc];
	t = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 603, 400) textContainer: tc]; t.minSize = NSMakeSize(0, 0); t.maxSize = NSMakeSize(1e7, 1e7); t.verticallyResizable = YES; t.horizontallyResizable = YES; t.autoresizingMask = NSViewWidthSizable;
	t.richText = self.rich; t.importsGraphics = self.rich; t.allowsUndo = YES; t.usesFindBar = YES; t.incrementalSearchingEnabled = YES; t.usesRuler = self.rich && kRulerWorks; t.usesFontPanel = YES; t.automaticSpellingCorrectionEnabled = PrefBool(@"CorrectSpellingAutomatically", YES);
	t.allowsDocumentBackgroundColorChange = YES; t.continuousSpellCheckingEnabled = PrefBool(@"CheckSpellingAsYouType", YES); t.grammarCheckingEnabled = PrefBool(@"CheckGrammarWithSpelling", NO);
	sv.documentView = t;
	/* the ruler loads AppKit's NSTextRulerAccessory.nib; where that nib is missing AppKit raises NSGenericException "Could not load nib for text ruler accessory view" and, uncaught, nothing after this line runs: no window controller, no window.  A document window without a ruler is better than none. */
	@try { if (kRulerWorks) { sv.hasHorizontalRuler = YES; sv.rulersVisible = self.rich && PrefBool(@"ShowRuler", YES); } } @catch (NSException *e) { NSLog(@"TextEdit: no ruler (%@)", e.reason); sv.rulersVisible = NO; }
	w.contentView = sv;
	if (self.rich) { NSTitlebarAccessoryViewController *acc = [NSTitlebarAccessoryViewController new]; acc.layoutAttribute = NSLayoutAttributeBottom; TEFormatBar *bar = [[TEFormatBar alloc] initWithFrame: NSMakeRect(0, 0, 603, 32) text: t]; acc.view = bar; [w addTitlebarAccessoryViewController: acc]; }
	@try { if (sv.horizontalRulerView) sv.horizontalRulerView.accessoryView = nil; } @catch (NSException *e) { NSLog(@"TextEdit: ruler accessory (%@)", e.reason); }       /* the format bar above is the original's: no stock ruler accessory */
	static NSPoint cascade; static int count;
	[w setFrame: NSMakeRect(118 + 29 * (count % 12), 238 - 29 * (count % 12), cw, ch) display: NO]; count++; (void)cascade;       /* the frame is the whole window: title bar, format bar, ruler and text */
	} @catch (NSException *e) { NSLog(@"TextEdit: the window is made without part of its views (%@)", e.reason); }
	NSWindowController *wc = [[NSWindowController alloc] initWithWindow: w]; [self addWindowController: wc];
	@try { [w makeFirstResponder: t]; } @catch (NSException *e) { NSLog(@"TextEdit: first responder (%@)", e.reason); }
	dispatch_async(dispatch_get_main_queue(), ^{ @try { sv.horizontalRulerView.reservedThicknessForAccessoryView = 0; sv.horizontalRulerView.accessoryView = nil; } @catch (NSException *e) {} });
}
@end

@interface TEApp : NSObject <NSApplicationDelegate, NSMenuItemValidation>
@end
@implementation TEApp
- (void)showSettings: (id)s {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 430, 200) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"New Document"; w.releasedWhenClosed = NO;
	NSButton *rich = [NSButton radioButtonWithTitle: @"Rich text" target: self action: @selector(setRich:)], *plain = [NSButton radioButtonWithTitle: @"Plain text" target: self action: @selector(setRich:)];
	rich.frame = NSMakeRect(40, 140, 150, 20); plain.frame = NSMakeRect(40, 115, 150, 20); rich.tag = 1; plain.tag = 0; if (PrefBool(@"RichText", YES)) rich.state = NSControlStateValueOn; else plain.state = NSControlStateValueOn; [w.contentView addSubview: rich]; [w.contentView addSubview: plain];
	[w center]; [w makeKeyAndOrderFront: nil]; objc_setAssociatedObject(self, "settings", w, OBJC_ASSOCIATION_RETAIN);
}
- (void)setRich: (NSButton *)b { [NSUserDefaults.standardUserDefaults setBool: b.tag == 1 forKey: @"RichText"]; }
/* The services of Info.plist (NSServices, as the original's: "New TextEdit Window Containing Selection" = openSelection, "Open Selected File in TextEdit" = openFile).  NSApp.servicesProvider is this object; the
 * handlers have the signature of Apple's service API: -name:userData:error:. */
- (NSAttributedString *)selectionOf: (NSPasteboard *)pb {
	NSData *d = [pb dataForType: @"com.apple.flat-rtfd"] ?: [pb dataForType: NSPasteboardTypeRTFD];
	if (d) { NSAttributedString *a = [[NSAttributedString alloc] initWithData: d options: @{ NSDocumentTypeDocumentAttribute: NSRTFDTextDocumentType } documentAttributes: nil error: nil]; if (a) return a; }
	if ((d = [pb dataForType: NSPasteboardTypeRTF])) { NSAttributedString *a = [[NSAttributedString alloc] initWithData: d options: @{ NSDocumentTypeDocumentAttribute: NSRTFTextDocumentType } documentAttributes: nil error: nil]; if (a) return a; }
	NSString *s = [pb stringForType: NSPasteboardTypeString];
	return s.length ? [[NSAttributedString alloc] initWithString: s attributes: @{ NSFontAttributeName: [NSFont fontWithName: @"Helvetica" size: 12] }] : nil;
}
- (void)openSelection: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSAttributedString *a = [self selectionOf: pb];
	if (!a) { if (err) *err = @"TextEdit could not read the selection."; return; }
	NSError *e = nil; TEDocument *doc = [NSDocumentController.sharedDocumentController openUntitledDocumentAndDisplay: YES error: &e];
	if (!doc) { if (err) *err = e.localizedDescription ?: @"TextEdit could not make a document."; return; }
	[doc.storage setAttributedString: a]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)openFile: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSString *p = [[pb stringForType: NSPasteboardTypeString] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if ([p hasPrefix: @"file://"]) p = [NSURL URLWithString: p].path;
	p = p.stringByExpandingTildeInPath;
	if (!p.length || ![NSFileManager.defaultManager fileExistsAtPath: p]) { if (err) *err = @"The selection is not the path of a file."; return; }
	[NSDocumentController.sharedDocumentController openDocumentWithContentsOfURL: [NSURL fileURLWithPath: p] display: YES completionHandler: ^(NSDocument *document, BOOL was, NSError *error) { if (!document) NSLog(@"TextEdit: Open Selected File: %@", error.localizedDescription); [NSApp activateIgnoringOtherApps: YES]; }];
}
- (BOOL)applicationShouldOpenUntitledFile: (NSApplication *)a { return YES; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { return YES; }
@end

static const struct { int depth; NSString *title, *key; unsigned mask; int enabled; const char *sel; int tag; } kMenu[] = {
#include "TEMenu.inc"
};
int main(void) {
	@autoreleasepool {
		[NSUserDefaults.standardUserDefaults registerDefaults: @{ @"NSFullScreenMenuItemEverywhere": @YES }];
		NSApplication *app = [NSApplication sharedApplication]; TEApp *d = [TEApp new]; app.delegate = d; app.servicesProvider = d;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMutableArray<NSMenu *> *stack = [NSMutableArray array]; NSMenu *cur = nil; NSMenuItem *last = nil;
		for (size_t n = 0; n < sizeof kMenu / sizeof kMenu[0]; n++) {
			int dep = kMenu[n].depth; NSString *t = kMenu[n].title;
			if (dep < 0) { cur = [[NSMenu alloc] initWithTitle: t]; NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; i.submenu = cur; stack = [NSMutableArray arrayWithObject: cur]; last = i; continue; }
			while ((int)stack.count > dep + 1) [stack removeLastObject];
			if (dep >= (int)stack.count) { NSMenu *sub = [[NSMenu alloc] initWithTitle: last.title]; last.submenu = sub; [stack addObject: sub]; }
			cur = stack[dep]; if ([t isEqualToString: @"-"]) { [cur addItem: NSMenuItem.separatorItem]; last = nil; continue; }
			SEL a = kMenu[n].sel[0] ? NSSelectorFromString(@(kMenu[n].sel)) : NULL;
			NSMenuItem *i = [cur addItemWithTitle: t action: a keyEquivalent: kMenu[n].key]; unsigned m = kMenu[n].mask; NSEventModifierFlags f = 0;
			if (m & 0x100000) f |= NSEventModifierFlagCommand; if (m & 0x20000) f |= NSEventModifierFlagShift; if (m & 0x80000) f |= NSEventModifierFlagOption; if (m & 0x40000) f |= NSEventModifierFlagControl; i.keyEquivalentModifierMask = f;
			if (kMenu[n].tag) i.tag = kMenu[n].tag;
			if (a && [d respondsToSelector: a]) i.target = d;
			last = i;
		}
		for (NSMenuItem *i in bar.itemArray) { if ([i.title isEqualToString: @"TextEdit"]) {} if ([i.title isEqualToString: @"Window"]) app.windowsMenu = i.submenu; if ([i.title isEqualToString: @"Help"]) app.helpMenu = i.submenu; }
		for (NSMenuItem *i in bar.itemArray.firstObject.submenu.itemArray) if ([i.title isEqualToString: @"Services"]) app.servicesMenu = i.submenu;
		[app run];
	}
	return 0;
}
