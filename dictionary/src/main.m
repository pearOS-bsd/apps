/* Dictionary (com.apple.Dictionary) as a program on the Mac's AppKit and DictionaryServices: the search field, the back / forward and text size buttons,
 * the source bar (All, Dictionary, Thesaurus, Apple, Wikipedia) and the page with the definitions.  The dictionaries are not ours: they are read at run
 * time from the system's own with DCSCopyAvailableDictionaries and DCSCopyTextDefinition, as the original does.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import <CoreServices/CoreServices.h>

extern CFSetRef DCSCopyAvailableDictionaries(void);
extern CFStringRef DCSDictionaryGetName(DCSDictionaryRef);
extern CFStringRef DCSCopyTextDefinition(DCSDictionaryRef, CFStringRef, CFRange);

@interface DCController : NSObject <NSApplicationDelegate, NSToolbarDelegate, NSSearchFieldDelegate>
@property (strong) NSWindow *window; @property (strong) NSTextView *page; @property (strong) NSSearchField *field; @property (strong) NSSegmentedControl *sources; @property (strong) NSMutableArray<NSString *> *history; @property NSInteger pos; @property CGFloat size;
@property (strong) NSToolbarItem *back, *fwd;
@end

@implementation DCController
- (instancetype)init { self = [super init]; _history = [NSMutableArray array]; _pos = -1; _size = 17; return self; }
- (NSArray *)dictionariesFor: (NSInteger)src {
	NSMutableArray *r = [NSMutableArray array]; NSSet *all = CFBridgingRelease(DCSCopyAvailableDictionaries()); NSArray *words = @[ @"", @"Oxford American", @"Thesaurus", @"Apple", @"Wikipedia" ];
	for (id d in all) { NSString *n = (__bridge NSString *)DCSDictionaryGetName((__bridge DCSDictionaryRef)d); if (src == 0 || [n rangeOfString: words[src] options: NSCaseInsensitiveSearch].location != NSNotFound) [r addObject: d]; }
	return r;
}
- (void)show: (NSString *)word record: (BOOL)rec {
	NSMutableAttributedString *out = [NSMutableAttributedString new]; NSFont *f = [NSFont fontWithName: @"Charter" size: self.size] ?: [NSFont systemFontOfSize: self.size];
	NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new]; ps.alignment = word.length ? NSTextAlignmentNatural : NSTextAlignmentCenter; ps.paragraphSpacing = 10;
	if (!word.length) { [out appendAttributedString: [[NSAttributedString alloc] initWithString: @"\n\nType a word to look up in…\n\nNew Oxford American Dictionary" attributes: @{ NSFontAttributeName: [NSFont fontWithName: @"Charter" size: 17] ?: f, NSForegroundColorAttributeName: NSColor.secondaryLabelColor, NSParagraphStyleAttributeName: ps }]]; }
	else {
		BOOL any = NO; for (id d in [self dictionariesFor: self.sources.selectedSegment]) { CFStringRef def = DCSCopyTextDefinition((__bridge DCSDictionaryRef)d, (__bridge CFStringRef)word, CFRangeMake(0, word.length)); if (!def) continue; any = YES;
			NSString *n = (__bridge NSString *)DCSDictionaryGetName((__bridge DCSDictionaryRef)d); [out appendAttributedString: [[NSAttributedString alloc] initWithString: [n stringByAppendingString: @"\n"] attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: self.size - 5 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.secondaryLabelColor, NSParagraphStyleAttributeName: ps }]];
			[out appendAttributedString: [[NSAttributedString alloc] initWithString: [(__bridge_transfer NSString *)def stringByAppendingString: @"\n\n"] attributes: @{ NSFontAttributeName: f, NSParagraphStyleAttributeName: ps }]]; }
		if (!any) [out appendAttributedString: [[NSAttributedString alloc] initWithString: [NSString stringWithFormat: @"\n\nNo definitions found for “%@”.", word] attributes: @{ NSFontAttributeName: f, NSForegroundColorAttributeName: NSColor.secondaryLabelColor, NSParagraphStyleAttributeName: ps }]];
	}
	[self.page.textStorage setAttributedString: out]; [self.page scrollRangeToVisible: NSMakeRange(0, 0)];
	if (rec && word.length) { while ((NSInteger)self.history.count > self.pos + 1) [self.history removeLastObject]; [self.history addObject: word]; self.pos = self.history.count - 1; }
	self.window.toolbar.items.firstObject.enabled = self.pos > 0; [self.window.toolbar validateVisibleItems];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(295, 124, 690, 544) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Dictionary"; w.titleVisibility = NSWindowTitleHidden; w.restorable = NO; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(420, 300); w.toolbarStyle = NSWindowToolbarStyleUnified; self.window = w; [w setFrameAutosaveName: @"Dictionary Window"]; NSRect sf = NSScreen.screens.firstObject.frame; [w setFrame: NSMakeRect(295, sf.size.height - 48 - 628, 690, 628) display: NO];
	NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 690, 544)];
	NSSegmentedControl *sg = [NSSegmentedControl segmentedControlWithLabels: @[ @"All", @"Dictionary", @"Thesaurus", @"Apple", @"Wikipedia" ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(sourceChanged:)]; sg.selectedSegment = 0; sg.segmentStyle = NSSegmentStyleSeparated; sg.frame = NSMakeRect(8, 516, 380, 24); sg.selectedSegmentBezelColor = [NSColor colorWithWhite: 0.85 alpha: 1]; sg.autoresizingMask = NSViewMinYMargin; sg.controlSize = NSControlSizeSmall; self.sources = sg; [root addSubview: sg];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, 690, 508)]; sc.hasVerticalScroller = YES; sc.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sc.borderType = NSNoBorder;
	NSTextView *t = [[NSTextView alloc] initWithFrame: sc.bounds]; t.editable = NO; t.selectable = YES; t.autoresizingMask = NSViewWidthSizable; t.textContainerInset = NSMakeSize(30, 10); t.minSize = NSMakeSize(0, 0); t.maxSize = NSMakeSize(1e7, 1e7); t.verticallyResizable = YES; t.textContainer.widthTracksTextView = YES; sc.documentView = t; self.page = t; [root addSubview: sc]; w.contentView = root;
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"DCToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb; [self show: @"" record: NO]; [w makeKeyAndOrderFront: nil]; [w makeFirstResponder: self.field];
}
/* the service "Look Up in Dictionary" (NSServices in Info.plist, NSMessage doLookupService, as the original's): the selected word is looked up in the window */
- (void)doLookupService: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSString *w = [[pb stringForType: NSPasteboardTypeString] stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet];
	if (!w.length) { if (err) *err = @"There is no text to look up."; return; }
	self.field.stringValue = w; [self show: w record: YES]; [self.window makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)sourceChanged: (id)s { [self show: self.history.count && self.pos >= 0 ? self.history[self.pos] : @"" record: NO]; }
- (void)controlTextDidEndEditing: (NSNotification *)n { if ([n.userInfo[@"NSTextMovement"] integerValue] == NSReturnTextMovement) [self show: self.field.stringValue record: YES]; }
- (void)goBack: (id)s { if (self.pos > 0) { self.pos--; [self show: self.history[self.pos] record: NO]; self.field.stringValue = self.history[self.pos]; } }
- (void)goForward: (id)s { if (self.pos + 1 < (NSInteger)self.history.count) { self.pos++; [self show: self.history[self.pos] record: NO]; self.field.stringValue = self.history[self.pos]; } }
- (void)smaller: (id)s { self.size = MAX(9, self.size - 2); [self sourceChanged: nil]; }
- (void)bigger: (id)s { self.size = MIN(48, self.size + 2); [self sourceChanged: nil]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ @"nav", @"title", NSToolbarFlexibleSpaceItemIdentifier, @"size", @"search" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	if ([i isEqual: @"nav"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ [NSImage imageWithSystemSymbolName: @"chevron.left" accessibilityDescription: @"Back"], [NSImage imageWithSystemSymbolName: @"chevron.right" accessibilityDescription: @"Forward"] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Back", @"Forward" ] target: self action: @selector(nav:)]; return g; }
	if ([i isEqual: @"size"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i titles: @[ @"A", @"A" ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Smaller", @"Bigger" ] target: self action: @selector(sizeGroup:)]; return g; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i];
	if ([i isEqual: @"title"]) { NSTextField *l = [NSTextField labelWithString: @"Dictionary"]; l.font = [NSFont systemFontOfSize: 13 weight: NSFontWeightBold]; it.view = l; }
	else { NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(0, 0, 230, 28)]; sf.placeholderString = @"Search"; sf.delegate = self; [sf.widthAnchor constraintEqualToConstant: 230].active = YES; self.field = sf; it.view = sf; it.label = @"Search"; }
	return it;
}
- (void)nav: (NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self goBack: g]; else [self goForward: g]; }
- (void)sizeGroup: (NSToolbarItemGroup *)g { if (g.selectedIndex == 0) [self smaller: g]; else [self bigger: g]; }
@end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; DCController *c = [DCController new]; app.delegate = c; app.servicesProvider = c; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Dictionary");
		Add(a, @"About Dictionary", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Dictionary", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Dictionary", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"Close", @selector(performClose:), @"w", 0); Add(f, @"Print…", @selector(print:), @"p", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0);
		NSMenu *g = Top(bar, @"Go"); [Add(g, @"Back", @selector(goBack:), @"[", 0) setTarget: c]; [Add(g, @"Forward", @selector(goForward:), @"]", 0) setTarget: c];
		NSMenu *s = Top(bar, @"Search"); Add(s, @"Search", nil, @"f", 0);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Dictionary Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
