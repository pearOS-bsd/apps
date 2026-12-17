/* Summary Service (com.apple.SummaryService 2.0): the Services menu item "Summarize" (NSPortName SummaryService, message
 * doSummarization, send type NSStringPboardType) and the "Summary" window: a text area, Sentences / Paragraphs, a Summary Size
 * slider (1 ... 100%), Clear all and a progress bar.  Layout and menu titles measured on the Mac VM (macOS 26.7.2).
 * The summary is extractive and computed here: each sentence is scored by the frequency of its words in the whole text
 * and the best ones, in their original order, are kept.  Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "../../common/MenuSpec.h"

static const char *kMenu =
"MENU \"Summary Service\"\n"
"  \"About Summary Service\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Hide Summary Service\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=0\n"
"  null\n"
"  \"Quit Summary Service\" key=\"Q\" mods=0\n"
"MENU \"File\"\n"
"  \"Close\" key=\"W\" mods=0\n"
"  \"Close All\" key=\"W\" mods=2\n"
"  \"Save As…\" key=\"S\" mods=1\n"
"MENU \"Edit\"\n"
"  \"Copy\" key=\"C\" mods=0\n"
"  \"Select All\" key=\"A\" mods=0\n"
"MENU \"Window\"\n"
"  \"Minimize\" key=\"M\" mods=0\n"
"  \"Zoom\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Bring All to Front\" key=\"missing value\" mods=0\n";

/* ---- the summariser ---- */
static NSArray<NSString *> *Units(NSString *text, BOOL paragraphs) {
	NSMutableArray *out = [NSMutableArray array];
	NSStringEnumerationOptions o = paragraphs ? NSStringEnumerationByParagraphs : NSStringEnumerationBySentences;
	[text enumerateSubstringsInRange: NSMakeRange(0, text.length) options: o usingBlock: ^(NSString *s, NSRange r, NSRange er, BOOL *stop) {
		NSString *t = [s stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceAndNewlineCharacterSet]; if (t.length) [out addObject: t];
	}];
	return out;
}
static NSArray<NSString *> *Words(NSString *s) {
	NSMutableArray *w = [NSMutableArray array];
	[s enumerateSubstringsInRange: NSMakeRange(0, s.length) options: NSStringEnumerationByWords | NSStringEnumerationLocalized usingBlock: ^(NSString *x, NSRange r, NSRange er, BOOL *stop) { if (x.length > 2) [w addObject: x.lowercaseString]; }];
	return w;
}
/* the indexes (ascending) of the `keep` best units */
static NSArray<NSNumber *> *Pick(NSArray<NSString *> *units, NSUInteger keep) {
	NSMutableDictionary<NSString *, NSNumber *> *freq = [NSMutableDictionary dictionary];
	for (NSString *u in units) for (NSString *w in Words(u)) freq[w] = @(freq[w].intValue + 1);
	NSMutableArray<NSDictionary *> *sc = [NSMutableArray array];
	for (NSUInteger i = 0; i < units.count; i++) {
		NSArray *w = Words(units[i]); double s = 0; for (NSString *x in w) s += freq[x].doubleValue;
		s = w.count ? s / sqrt((double)w.count) : 0; if (i == 0) s *= 1.2; /* a lead sentence usually carries the subject */
		[sc addObject: @{@"i": @(i), @"s": @(s)}];
	}
	[sc sortUsingComparator: ^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [b[@"s"] compare: a[@"s"]]; }];
	NSMutableArray *idx = [NSMutableArray array]; for (NSUInteger k = 0; k < keep && k < sc.count; k++) [idx addObject: sc[k][@"i"]];
	[idx sortUsingSelector: @selector(compare:)]; return idx;
}

@interface SSApp : NSObject <NSApplicationDelegate, NSWindowDelegate>
@property (strong) NSWindow *win; @property (strong) NSTextView *tv; @property (strong) NSButton *sent, *para, *clear;
@property (strong) NSSlider *slider; @property (strong) NSProgressIndicator *bar; @property (copy) NSString *source;
@end
@implementation SSApp
- (void)build {
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(15, 230, 490, 398) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"Summary"; _win.releasedWhenClosed = NO; _win.delegate = self; _win.minSize = NSMakeSize(400, 300); NSView *c = _win.contentView;
	NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 110, 490, 288)]; sv.hasVerticalScroller = YES; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; sv.borderType = NSNoBorder;
	_tv = [[NSTextView alloc] initWithFrame: NSMakeRect(0, 0, 475, 288)]; _tv.editable = NO; _tv.selectable = YES; _tv.font = [NSFont systemFontOfSize: 13]; _tv.textContainerInset = NSMakeSize(6, 6);
	_tv.autoresizingMask = NSViewWidthSizable; sv.documentView = _tv; [c addSubview: sv];
	NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(0, 109, 490, 1)]; line.boxType = NSBoxSeparator; line.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [c addSubview: line];
	_sent = [NSButton radioButtonWithTitle: @"Sentences" target: self action: @selector(unitChanged:)]; _sent.frame = NSMakeRect(20, 78, 110, 18); _sent.state = NSControlStateValueOn;
	_para = [NSButton radioButtonWithTitle: @"Paragraphs" target: self action: @selector(unitChanged:)]; _para.frame = NSMakeRect(20, 60, 110, 18);
	for (NSButton *b in @[_sent, _para]) { b.controlSize = NSControlSizeSmall; b.font = [NSFont systemFontOfSize: 10]; b.autoresizingMask = NSViewMaxYMargin; [c addSubview: b]; }
	_slider = [NSSlider sliderWithValue: 50 minValue: 0 maxValue: 100 target: self action: @selector(sizeChanged:)]; _slider.frame = NSMakeRect(165, 74, 305, 24); _slider.numberOfTickMarks = 21; _slider.controlSize = NSControlSizeSmall;
	_slider.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [c addSubview: _slider];
	NSArray *lab = @[@[@"1", @165, @(NSTextAlignmentLeft)], @[@"Summary Size", @165, @(NSTextAlignmentCenter)], @[@"100%", @165, @(NSTextAlignmentRight)]];
	for (NSArray *l in lab) { NSTextField *t = [NSTextField labelWithString: l[0]]; t.font = [NSFont systemFontOfSize: 10]; t.alignment = [l[2] integerValue]; t.frame = NSMakeRect(165, 56, 305, 14); t.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [c addSubview: t]; }
	_clear = [NSButton buttonWithTitle: @"Clear all" target: self action: @selector(clearAll:)]; _clear.frame = NSMakeRect(20, 14, 80, 22); _clear.controlSize = NSControlSizeSmall; _clear.font = [NSFont systemFontOfSize: 11]; _clear.autoresizingMask = NSViewMaxYMargin; [c addSubview: _clear];
	_bar = [[NSProgressIndicator alloc] initWithFrame: NSMakeRect(165, 18, 305, 8)]; _bar.indeterminate = NO; _bar.minValue = 0; _bar.maxValue = 100; _bar.doubleValue = 0; _bar.style = NSProgressIndicatorStyleBar; _bar.controlSize = NSControlSizeSmall; _bar.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [c addSubview: _bar];
	[self refresh];
}
- (void)refresh {
	BOOL has = _source.length > 0; _sent.enabled = has; _para.enabled = has; _slider.enabled = has; _clear.enabled = has;
	if (!has) { _tv.string = @""; _bar.doubleValue = 0; return; }
	BOOL p = _para.state == NSControlStateValueOn; NSArray *u = Units(_source, p); if (!u.count) { _tv.string = @""; return; }
	NSUInteger keep = (NSUInteger)MAX(1.0, ceil(u.count * _slider.doubleValue / 100.0)); NSArray *idx = Pick(u, keep);
	NSMutableArray *parts = [NSMutableArray array]; for (NSNumber *i in idx) [parts addObject: u[i.unsignedIntegerValue]];
	_tv.string = [parts componentsJoinedByString: p ? @"\n\n" : @" "]; _tv.font = [NSFont systemFontOfSize: 13]; _bar.doubleValue = 100.0 * parts.count / u.count;
}
- (void)unitChanged: (NSButton *)b { _sent.state = (b == _sent); _para.state = (b == _para); [self refresh]; }
- (void)sizeChanged: (id)s { [self refresh]; }
- (void)clearAll: (id)s { _source = nil; [self refresh]; }
- (void)setText: (NSString *)t { _source = t; [self refresh]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES]; }
/* the Service entry point: doSummarization */
- (void)doSummarization: (NSPasteboard *)pb userData: (NSString *)ud error: (NSString **)err {
	NSString *t = [pb stringForType: NSPasteboardTypeString]; if (!t.length) { if (err) *err = @"No text to summarize."; return; } [self setText: t];
}
- (void)saveDocumentAs: (id)s {
	NSSavePanel *p = [NSSavePanel savePanel]; p.allowedContentTypes = @[[UTType typeWithIdentifier: @"public.plain-text"]]; p.nameFieldStringValue = @"Summary.txt";
	if ([p runModal] == NSModalResponseOK) [_tv.string writeToURL: p.URL atomically: YES encoding: NSUTF8StringEncoding error: nil];
}
- (void)closeAll: (id)s { [NSApp.windows makeObjectsPerformSelector: @selector(performClose:) withObject: nil]; }
- (BOOL)validateMenuItem: (NSMenuItem *)m { if (m.action == @selector(saveDocumentAs:)) return _source.length > 0; return YES; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSMenu *bar = MSBuild(kMenu, @"Summary Service", @{ @"Save As…": @"saveDocumentAs:", @"Close All": @"closeAll:" }, self, nil); NSApp.mainMenu = bar;
	NSApp.servicesProvider = self; NSUpdateDynamicServices();
	/* the original shows the window empty when it is opened by hand */
	[self build]; [_win setFrameTopLeftPoint: NSMakePoint(15, NSScreen.screens[0].frame.size.height - 230)]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	NSString *a = nil; NSArray *args = NSProcessInfo.processInfo.arguments; NSUInteger i = [args indexOfObject: @"--text-file"]; if (i != NSNotFound && i + 1 < args.count) a = [NSString stringWithContentsOfFile: args[i + 1] encoding: NSUTF8StringEncoding error: nil];
	if (a) [self setText: a];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		for (int i = 1; i < argc; i++) if (!strcmp(argv[i], "--selftest")) {
			NSString *t = @"Cats sleep a lot. Cats like warm places and cats like boxes. The weather was cold today. Dogs bark loudly. Cats purr when happy.";
			NSArray *u = Units(t, NO); NSArray *p = Pick(u, 2); printf("sentences=%lu picked=%s\n", (unsigned long)u.count, [[p componentsJoinedByString: @","] UTF8String]); return u.count == 5 && p.count == 2 ? 0 : 1;
		}
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular; SSApp *d = [SSApp new]; app.delegate = d; [app run];
	}
	return 0;
}
