/* Script Editor (com.apple.ScriptEditor2) as a program on the Mac's AppKit and OSAKit: a document based editor for scripts
 * (AppleScript and the other OSA languages), with the record / stop / run / compile toolbar, the language and element bar, the script pane and
 * the Description / Result / Log pane.  Written for pearOS (docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#import <OSAKit/OSAKit.h>

@interface SEDocument : NSDocument <NSTextViewDelegate, NSToolbarDelegate>
@property (strong) NSTextView *source, *result, *descr, *log; @property (strong) OSAScript *script; @property (copy) NSString *language; @property (copy) NSString *pending;
@property (strong) NSPopUpButton *langPopup; @property (strong) NSTabView *tabs; @property (strong) NSSplitView *split; @property (assign) BOOL running; @property (strong) NSToolbarItem *runItem, *stopItem;
@end

static NSTextView *MakeText(NSRect f, BOOL editable, NSScrollView **sv) {
	NSScrollView *s = [[NSScrollView alloc] initWithFrame: f]; s.hasVerticalScroller = YES; s.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; s.borderType = NSNoBorder;
	NSTextView *t = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, f.size.width, f.size.height)]; t.autoresizingMask = NSViewWidthSizable; t.minSize = NSMakeSize(0, 0); t.maxSize = NSMakeSize(1e7, 1e7); t.verticallyResizable = YES; t.textContainer.widthTracksTextView = YES;
	t.editable = editable; t.richText = NO; t.font = [NSFont fontWithName: @"Menlo" size: 11] ?: [NSFont userFixedPitchFontOfSize: 11]; t.automaticQuoteSubstitutionEnabled = NO; t.automaticDashSubstitutionEnabled = NO; t.automaticTextReplacementEnabled = NO; t.allowsUndo = editable; t.textContainerInset = NSMakeSize(4, 4); s.documentView = t; *sv = s; return t;
}

@implementation SEDocument
+ (BOOL)autosavesInPlace { return YES; }
+ (NSArray<NSString *> *)readableTypes { return @[ @"com.apple.applescript.script", @"com.apple.applescript.text", @"com.apple.applescript.script-bundle", @"public.plain-text" ]; }
+ (NSArray<NSString *> *)writableTypes { return @[ @"com.apple.applescript.script", @"com.apple.applescript.text", @"com.apple.applescript.script-bundle" ]; }
- (instancetype)init { if ((self = [super init])) { _language = @"AppleScript"; } return self; }
- (BOOL)readFromURL: (NSURL *)url ofType: (NSString *)t error: (NSError **)e {
	NSDictionary *err = nil; OSAScript *s = [[OSAScript alloc] initWithContentsOfURL: url error: &err];
	if (s) { self.script = s; self.pending = s.source; self.language = s.language.name ?: @"AppleScript"; return YES; }
	NSString *txt = [NSString stringWithContentsOfURL: url encoding: NSUTF8StringEncoding error: e]; if (!txt) return NO; self.pending = txt; return YES;
}
- (BOOL)writeToURL: (NSURL *)url ofType: (NSString *)t error: (NSError **)e {
	NSString *src = self.source.string ?: self.pending ?: @"";
	if ([t isEqualToString: @"com.apple.applescript.text"]) return [src writeToURL: url atomically: YES encoding: NSUTF8StringEncoding error: e];
	OSAScript *s = [[OSAScript alloc] initWithSource: src language: [OSALanguage languageForName: self.language] ?: [OSALanguage defaultLanguage]]; NSDictionary *err = nil; [s compileAndReturnError: &err];
	NSString *type = [t isEqualToString: @"com.apple.applescript.script-bundle"] ? @"scptd" : @"scpt"; { NSDictionary *we = nil; BOOL ok = [s writeToURL: url ofType: type error: &we]; if (!ok && e) *e = [NSError errorWithDomain: @"OSAScriptErrorDomain" code: 1 userInfo: @{ NSLocalizedDescriptionKey: we[OSAScriptErrorMessageKey] ?: @"Could not save the script" }]; return ok; }
}
- (void)makeWindowControllers {
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(20, 33, 700, 682) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO]; w.releasedWhenClosed = NO; w.minSize = NSMakeSize(300, 250); w.toolbarStyle = NSWindowToolbarStyleUnified; w.tabbingMode = NSWindowTabbingModeAutomatic;
	NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 700, 650)];
	NSView *bar = [[NSView alloc] initWithFrame: NSMakeRect(0, 626, 700, 24)]; bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
	NSPopUpButton *lp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(2, 2, 80, 20) pullsDown: NO]; lp.bordered = NO; lp.font = [NSFont systemFontOfSize: 11]; lp.controlSize = NSControlSizeSmall; for (NSString *n in [OSALanguage availableLanguages].count ? [[OSALanguage availableLanguages] valueForKey: @"name"] : @[ @"AppleScript", @"JavaScript" ]) [lp addItemWithTitle: n]; [lp selectItemWithTitle: self.language]; lp.target = self; lp.action = @selector(languageChanged:); self.langPopup = lp; [bar addSubview: lp];
	NSPopUpButton *el = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(95, 2, 140, 20) pullsDown: NO]; el.bordered = NO; el.font = [NSFont systemFontOfSize: 11]; [el addItemWithTitle: @"<No selected element>"]; [bar addSubview: el];
	[root addSubview: bar];
	NSSplitView *sp = [[NSSplitView alloc] initWithFrame: NSMakeRect(0, 0, 700, 626)]; sp.vertical = NO; sp.dividerStyle = NSSplitViewDividerStyleThin; sp.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; self.split = sp;
	NSScrollView *s1; self.source = MakeText(NSMakeRect(0, 0, 700, 380), YES, &s1); self.source.delegate = self; self.source.string = self.pending ?: @""; [sp addSubview: s1];
	NSTabView *tv = [[NSTabView alloc] initWithFrame: NSMakeRect(0, 0, 700, 240)]; tv.tabViewType = NSNoTabsNoBorder; NSScrollView *s2, *s3, *s4;
	self.descr = MakeText(NSMakeRect(0, 0, 700, 200), YES, &s2); self.result = MakeText(NSMakeRect(0, 0, 700, 200), NO, &s3); self.log = MakeText(NSMakeRect(0, 0, 700, 200), NO, &s4);
	NSArray *names = @[ @"Description", @"Result", @"Log" ]; NSArray *views = @[ s2, s3, s4 ]; for (int i = 0; i < 3; i++) { NSTabViewItem *ti = [[NSTabViewItem alloc] initWithIdentifier: names[i]]; ti.label = names[i]; ti.view = views[i]; [tv addTabViewItem: ti]; }
	self.tabs = tv; NSView *low = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 700, 246)]; low.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	NSTextField *dl = [NSTextField labelWithString: @"Description"]; dl.font = [NSFont boldSystemFontOfSize: 11]; dl.frame = NSMakeRect(6, 218, 200, 16); dl.autoresizingMask = NSViewMinYMargin; dl.identifier = @"pane-title"; [low addSubview: dl]; tv.frame = NSMakeRect(0, 26, 700, 190); tv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [low addSubview: tv];
	NSSegmentedControl *seg = [NSSegmentedControl segmentedControlWithImages: @[ [NSImage imageWithSystemSymbolName: @"info.circle" accessibilityDescription: @"Description"], [NSImage imageWithSystemSymbolName: @"return" accessibilityDescription: @"Result"], [NSImage imageWithSystemSymbolName: @"list.bullet" accessibilityDescription: @"Log"] ] trackingMode: NSSegmentSwitchTrackingSelectOne target: self action: @selector(paneChanged:)]; seg.selectedSegment = 0; seg.frame = NSMakeRect(4, 2, 78, 22); seg.controlSize = NSControlSizeSmall; seg.segmentStyle = NSSegmentStyleSmallSquare; [low addSubview: seg];
	[sp addSubview: low]; [root addSubview: sp]; w.contentView = root; [w layoutIfNeeded]; [sp setPosition: 378 ofDividerAtIndex: 0];
	NSToolbar *tb = [[NSToolbar alloc] initWithIdentifier: @"SEToolbar"]; tb.delegate = self; tb.displayMode = NSToolbarDisplayModeIconOnly; w.toolbar = tb;
	NSWindowController *wc = [[NSWindowController alloc] initWithWindow: w]; [self addWindowController: wc]; [w makeFirstResponder: self.source];
}
- (OSALanguage *)lang { return [OSALanguage languageForName: self.language] ?: [OSALanguage defaultLanguage]; }
- (void)languageChanged: (NSPopUpButton *)p { self.language = p.selectedItem.title; [self updateChangeCount: NSChangeDone]; }
- (void)showPane: (NSInteger)i { [self.tabs selectTabViewItemAtIndex: i]; for (NSView *v in self.tabs.superview.subviews) { if ([v.identifier isEqual: @"pane-title"]) [(NSTextField *)v setStringValue: @[ @"Description", @"Result", @"Log" ][i]]; if ([v isKindOfClass: NSSegmentedControl.class]) [(NSSegmentedControl *)v setSelectedSegment: i]; } }
- (void)paneChanged: (NSSegmentedControl *)s { [self showPane: s.selectedSegment]; }
- (void)textDidChange: (NSNotification *)n { self.script = nil; }
- (BOOL)build: (NSString *)src {
	OSAScript *s = [[OSAScript alloc] initWithSource: src language: [self lang]]; NSDictionary *err = nil;
	if (![s compileAndReturnError: &err]) { [self showPane: 1]; self.result.string = err[OSAScriptErrorMessageKey] ?: @"Compile error"; NSRange r = [err[OSAScriptErrorRangeKey] rangeValue]; if (r.length && NSMaxRange(r) <= src.length) { [self.source setSelectedRange: r]; [self.source scrollRangeToVisible: r]; } return NO; }
	self.script = s; return YES;
}
- (void)compile: (id)s { [self build: self.source.string]; }
- (void)run: (id)s {
	if (self.running) return; if (![self build: self.source.string]) return; self.running = YES; OSAScript *sc = self.script; NSString *lg = self.log.string;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSDictionary *err = nil; NSAttributedString *r = nil; [sc executeAndReturnDisplayValue: &r error: &err];
		dispatch_async(dispatch_get_main_queue(), ^{
			self.running = NO; NSString *out = err ? err[OSAScriptErrorMessageKey] : r.string ?: @""; self.result.string = out; [self showPane: 1];
			self.log.string = [lg stringByAppendingFormat: @"%@%@\n", lg.length ? @"" : @"", err ? [@"Error: " stringByAppendingString: out] : [@"Result: " stringByAppendingString: out]];
		});
	});
}
- (void)stop: (id)s { self.running = NO; }
- (void)record: (id)s { NSBeep(); }
- (void)toggleResults: (id)s { BOOL c = [self.split isSubviewCollapsed: self.split.subviews[1]]; [self.split setPosition: c ? 378 : self.split.bounds.size.height ofDividerAtIndex: 0]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarDefaultItemIdentifiers: (NSToolbar *)t { return @[ NSToolbarFlexibleSpaceItemIdentifier, @"ctl", NSToolbarSpaceItemIdentifier, @"pane" ]; }
- (NSArray<NSToolbarItemIdentifier> *)toolbarAllowedItemIdentifiers: (NSToolbar *)t { return [self toolbarDefaultItemIdentifiers: t]; }
- (NSToolbarItem *)toolbar: (NSToolbar *)t itemForItemIdentifier: (NSToolbarItemIdentifier)i willBeInsertedIntoToolbar: (BOOL)b {
	if ([i isEqual: @"ctl"]) { NSToolbarItemGroup *g = [NSToolbarItemGroup groupWithItemIdentifier: i images: @[ [NSImage imageWithSystemSymbolName: @"circle.fill" accessibilityDescription: @"Record"], [NSImage imageWithSystemSymbolName: @"stop.fill" accessibilityDescription: @"Stop"], [NSImage imageWithSystemSymbolName: @"play.fill" accessibilityDescription: @"Run"], [NSImage imageWithSystemSymbolName: @"hammer" accessibilityDescription: @"Compile"] ] selectionMode: NSToolbarItemGroupSelectionModeMomentary labels: @[ @"Record", @"Stop", @"Run", @"Compile" ] target: self action: @selector(group:)]; return g; }
	NSToolbarItem *it = [[NSToolbarItem alloc] initWithItemIdentifier: i]; it.image = [NSImage imageWithSystemSymbolName: @"rectangle.bottomthird.inset.filled" accessibilityDescription: @"Show or hide results"]; it.target = self; it.action = @selector(toggleResults:); it.label = @"Results"; return it;
}
- (void)group: (NSToolbarItemGroup *)g { switch (g.selectedIndex) { case 0: [self record: g]; break; case 1: [self stop: g]; break; case 2: [self run: g]; break; default: [self compile: g]; } }
@end

@interface SEApp : NSObject <NSApplicationDelegate> @end
@implementation SEApp @end

static NSMenuItem *Add(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags f) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k]; i.keyEquivalentModifierMask = f ?: NSEventModifierFlagCommand; return i; }
static NSMenu *Top(NSMenu *bar, NSString *t) { NSMenu *m = [[NSMenu alloc] initWithTitle: t]; [bar addItemWithTitle: t action: nil keyEquivalent: @""].submenu = m; return m; }
int main(void) {
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; SEApp *d = [SEApp new]; app.delegate = d; app.activationPolicy = NSApplicationActivationPolicyRegular;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSMenu *a = Top(bar, @"Script Editor");
		Add(a, @"About Script Editor", @selector(orderFrontStandardAboutPanel:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Settings…", nil, @",", 0); [a addItem: NSMenuItem.separatorItem];
		NSMenu *sv = [[NSMenu alloc] initWithTitle: @"Services"]; [a addItemWithTitle: @"Services" action: nil keyEquivalent: @""].submenu = sv; app.servicesMenu = sv; [a addItem: NSMenuItem.separatorItem];
		Add(a, @"Hide Script Editor", @selector(hide:), @"h", 0); Add(a, @"Hide Others", @selector(hideOtherApplications:), @"h", NSEventModifierFlagCommand | NSEventModifierFlagOption); Add(a, @"Show All", @selector(unhideAllApplications:), @"", 0); [a addItem: NSMenuItem.separatorItem]; Add(a, @"Quit Script Editor", @selector(terminate:), @"q", 0);
		NSMenu *f = Top(bar, @"File"); Add(f, @"New", @selector(newDocument:), @"n", 0); Add(f, @"Open…", @selector(openDocument:), @"o", 0); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Close", @selector(performClose:), @"w", 0); Add(f, @"Save…", @selector(saveDocument:), @"s", 0); Add(f, @"Save As…", @selector(saveDocumentAs:), @"s", NSEventModifierFlagCommand | NSEventModifierFlagShift); [f addItem: NSMenuItem.separatorItem]; Add(f, @"Page Setup…", @selector(runPageLayout:), @"p", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(f, @"Print…", @selector(printDocument:), @"p", 0);
		NSMenu *e = Top(bar, @"Edit"); Add(e, @"Undo", @selector(undo:), @"z", 0); Add(e, @"Redo", @selector(redo:), @"z", NSEventModifierFlagCommand | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem]; Add(e, @"Cut", @selector(cut:), @"x", 0); Add(e, @"Copy", @selector(copy:), @"c", 0); Add(e, @"Paste", @selector(paste:), @"v", 0); Add(e, @"Delete", @selector(delete:), @"", 0); Add(e, @"Select All", @selector(selectAll:), @"a", 0); [e addItem: NSMenuItem.separatorItem];
		NSMenu *fm = [[NSMenu alloc] initWithTitle: @"Find"]; [e addItemWithTitle: @"Find" action: nil keyEquivalent: @""].submenu = fm; for (NSArray *r in @[ @[ @"Find…", @1, @"f" ], @[ @"Find Next", @2, @"g" ], @[ @"Find Previous", @3, @"G" ] ]) { NSMenuItem *i = [fm addItemWithTitle: r[0] action: @selector(performTextFinderAction:) keyEquivalent: [r[2] lowercaseString]]; i.tag = [r[1] intValue] == 1 ? 1 : [r[1] intValue] == 2 ? 2 : 3; if ([r[2] isEqual: @"G"]) i.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift; }
		NSMenu *sm = Top(bar, @"Script"); Add(sm, @"Record", @selector(record:), @"r", NSEventModifierFlagCommand | NSEventModifierFlagShift); Add(sm, @"Run", @selector(run:), @"r", 0); Add(sm, @"Stop", @selector(stop:), @".", 0); Add(sm, @"Compile", @selector(compile:), @"k", 0);
		NSMenu *v = Top(bar, @"View"); Add(v, @"Show Result", @selector(toggleResults:), @"2", 0); Add(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", NSEventModifierFlagCommand | NSEventModifierFlagControl);
		NSMenu *fo = Top(bar, @"Font"); Add(fo, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", 0); Add(fo, @"Bigger", @selector(modifyFont:), @"+", 0).tag = NSSizeUpFontAction; Add(fo, @"Smaller", @selector(modifyFont:), @"-", 0).tag = NSSizeDownFontAction;
		NSMenu *fr = Top(bar, @"Format"); Add(fr, @"Make Plain Text", @selector(changeToPlainText:), @"", 0);
		NSMenu *w = Top(bar, @"Window"); Add(w, @"Minimize", @selector(performMiniaturize:), @"m", 0); Add(w, @"Zoom", @selector(performZoom:), @"", 0); [w addItem: NSMenuItem.separatorItem]; Add(w, @"Bring All to Front", @selector(arrangeInFront:), @"", 0); app.windowsMenu = w;
		NSMenu *h = Top(bar, @"Help"); Add(h, @"Script Editor Help", @selector(showHelp:), @"?", 0); app.helpMenu = h;
		[app run];
	}
	return 0;
}
