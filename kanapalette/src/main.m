/* Japanese Kana Palette (50onPaletteServer, com.apple.50onPaletteIM 1.1.0, the palette of the Japanese input method): one floating panel
 * 144 x 575 (level 19, no title, the three window buttons dimmed, it never becomes key) with the tabs hiragana / katakana / Latin, a 5-column
 * grid of 20 rows of 24 x 18 square buttons (blank cells have no button), Space / Delete / Return, Convert / Confirm (hiragana only) or the
 * "Use Half-width" (katakana) / "Use Full-width" (Latin) check box, and the four arrow buttons.  Measured on the Mac VM (macOS 26.7.2,
 * 2026-12-18; AX tree and screenshots of all three tabs).  LSUIElement: no Dock icon.
 * What the buttons do: the original posts key events to the frontmost application (its strings: pressSpaceButton:, pressBackSpaceButton:,
 * pressReturnButton:, pressConvertButton:, kTCCServicePostEvent).  Ours posts a key event holding the character (Unicode string of a
 * CGEvent), the virtual key for Space / Delete / Return / arrows.  Convert is posted as Space and Confirm as Return (the keys the Japanese
 * input method uses for them; not decompiled).  The check boxes transliterate what is typed to half-width (katakana) or full-width (Latin).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "MenuSpec.h"
#import "SafeSymbol.h"

static NSArray<NSString *> *Rows(NSInteger tab) {    /* 20 rows of 5 cells, "" = no button */
	if (tab == 0) return @[@"あいうえお", @"かきくけこ", @"さしすせそ", @"たちつてと", @"なにぬねの", @"はひふへほ", @"まみむめも", @"や ゆ よ", @"らりるれろ", @"わゐ ゑを", @"ん    ",
		@"がぎぐげご", @"ざじずぜぞ", @"だぢづでど", @"ばびぶべぼ", @"ぱぴぷぺぽ", @"ぁぃぅぇぉ", @"ゃ ゅ ょ", @"っ（）「」", @"ー、。！？"];
	if (tab == 1) return @[@"アイウエオ", @"カキクケコ", @"サシスセソ", @"タチツテト", @"ナニヌネノ", @"ハヒフヘホ", @"マミムメモ", @"ヤ ユ ヨ", @"ラリルレロ", @"ワヰ ヱヲ", @"ン ヴ  ",
		@"ガギグゲゴ", @"ザジズゼゾ", @"ダヂヅデド", @"バビブベボ", @"パピプペポ", @"ァィゥェォ", @"ャ ュ ョ", @"ッ（）「」", @"ー、。！？"];
	return @[@"ABCDE", @"FGHIJ", @"KLMNO", @"PQRST", @"UVWXY", @"Z    ", @"     ", @"abcde", @"fghij", @"klmno", @"pqrst", @"uvwxy", @"z    ", @"     ", @"01234", @"56789", @"     ",
		@"@:_~/", @"¥()'\"", @"-,.!?"];
}

@interface KeyButton : NSButton @end
@implementation KeyButton - (BOOL)acceptsFirstMouse: (NSEvent *)e { return YES; } @end

@interface Palette : NSObject @property NSPanel *panel; @property NSSegmentedControl *tabs; @property NSMutableArray<NSView *> *pages; @property NSButton *half, *full; @end

static void PostKey(CGKeyCode vk, NSString *text) {
	for (int down = 1; down >= 0; down--) {
		CGEventRef e = CGEventCreateKeyboardEvent(NULL, vk, down); if (!e) return;
		if (text.length && down) { UniChar u[8]; NSUInteger n = MIN(text.length, 8); [text getCharacters: u range: NSMakeRange(0, n)]; CGEventKeyboardSetUnicodeString(e, n, u); }
		CGEventPost(kCGHIDEventTap, e); CFRelease(e);
	}
}

@implementation Palette
- (NSString *)transform: (NSString *)s tab: (NSInteger)tab {
	NSMutableString *m = [s mutableCopy];
	if (tab == 1 && _half.state == NSControlStateValueOn) CFStringTransform((__bridge CFMutableStringRef)m, NULL, kCFStringTransformFullwidthHalfwidth, false);
	if (tab == 2 && _full.state == NSControlStateValueOn) CFStringTransform((__bridge CFMutableStringRef)m, NULL, kCFStringTransformFullwidthHalfwidth, true);
	return m;
}
- (void)pressChar: (NSButton *)b { PostKey(0, [self transform: b.title tab: _tabs.selectedSegment]); }
- (void)pressKey: (NSButton *)b { PostKey((CGKeyCode)b.tag, nil); }
- (void)changeTab: (NSSegmentedControl *)s { for (NSUInteger i = 0; i < _pages.count; i++) _pages[i].hidden = (NSInteger)i != s.selectedSegment; }
@end

static NSButton *Key(NSString *title, NSRect f, id target, SEL action, CGFloat size, BOOL bold) {
	KeyButton *b = [[KeyButton alloc] initWithFrame: f]; b.bezelStyle = NSBezelStyleSmallSquare; b.title = title; b.target = target; b.action = action;
	b.font = [NSFont systemFontOfSize: size weight: bold ? NSFontWeightBold : NSFontWeightRegular]; b.focusRingType = NSFocusRingTypeNone; return b;
}

@interface AppDelegate : NSObject <NSApplicationDelegate> @property Palette *p; @end
@implementation AppDelegate
- (void)applicationDidFinishLaunching: (NSNotification *)n { @try { [self launch]; } @catch (NSException *e) { NSLog(@"launch failed: %@ %@", e, e.callStackSymbols); } }
- (void)launch {
	Palette *p = [Palette new]; _p = p; CGFloat sh = NSScreen.screens.firstObject.frame.size.height;
	NSPanel *w = [[NSPanel alloc] initWithContentRect: NSMakeRect(17, sh - 91 - 575, 144, 575) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskUtilityWindow | NSWindowStyleMaskNonactivatingPanel backing: NSBackingStoreBuffered defer: NO];
	w.releasedWhenClosed = NO; w.level = 19; w.floatingPanel = YES; w.becomesKeyOnlyIfNeeded = YES; w.hidesOnDeactivate = NO; w.title = @""; p.panel = w;
	CGFloat dy = w.frame.size.height - w.contentView.frame.size.height; [w setFrame: NSMakeRect(17, sh - 91 - 575, 144, 575) display: NO];
	NSView *cv = w.contentView; CGFloat H = cv.frame.size.height;
	#define TOP(t, h) (H - ((t) - dy) - (h))
	NSBox *pane = [[NSBox alloc] initWithFrame: NSMakeRect(0, 0, 144, H - (56 - dy))]; pane.boxType = NSBoxCustom; pane.borderWidth = 0; pane.fillColor = [NSColor colorWithWhite: 0.97 alpha: 1]; pane.contentViewMargins = NSZeroSize; [cv addSubview: pane];
	NSSegmentedControl *tabs = [NSSegmentedControl segmentedControlWithLabels: @[@"あ", @"ア", @"A"] trackingMode: NSSegmentSwitchTrackingSelectOne target: p action: @selector(changeTab:)];
	[tabs setWidth: 31 forSegment: 0]; [tabs setWidth: 31 forSegment: 1]; [tabs setWidth: 28 forSegment: 2]; tabs.selectedSegment = 0; tabs.frame = NSMakeRect(27, TOP(33, 20), 90, 20); [cv addSubview: tabs]; p.tabs = tabs;
	p.pages = [NSMutableArray array];
	for (NSInteger t = 0; t < 3; t++) {
		NSView *pg = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 144, H)]; pg.hidden = t != 0; [cv addSubview: pg]; [p.pages addObject: pg];
		NSArray *rows = Rows(t);
		for (NSInteger r = 0; r < 20; r++) for (NSInteger c = 0; c < 5; c++) {
			NSString *s = [rows[r] length] > (NSUInteger)c ? [rows[r] substringWithRange: NSMakeRange(c, 1)] : @" "; if ([s isEqual: @" "]) continue;
			[pg addSubview: Key(s, NSMakeRect(7 + 27 * c, TOP(60 + 21 * r, 18), 22, 18), p, @selector(pressChar:), 12, YES)];
		}
		NSArray *sp = @[@[@"Space", @6, @49], @[@"Delete", @52, @51], @[@"Return", @98, @36]];
		for (NSArray *x in sp) { NSButton *b = Key(x[0], NSMakeRect([x[1] doubleValue] + 1, TOP(483, 18), 38, 18), p, @selector(pressKey:), 10, YES); b.tag = [x[2] intValue]; [pg addSubview: b]; }
		if (t == 0) {
			NSButton *cv1 = Key(@"Convert", NSMakeRect(6, TOP(510, 20), 45, 20), p, @selector(pressKey:), 10, YES); cv1.tag = 49; [pg addSubview: cv1];
			NSButton *cf = Key(@"Confirm", NSMakeRect(93, TOP(510, 20), 45, 20), p, @selector(pressKey:), 10, YES); cf.tag = 36; [pg addSubview: cf];
		} else {
			NSBox *line = [[NSBox alloc] initWithFrame: NSMakeRect(0, TOP(505, 1), 144, 1)]; line.boxType = NSBoxSeparator; [pg addSubview: line];
			NSButton *ck = [NSButton checkboxWithTitle: t == 1 ? @"Use Half-width" : @"Use Full-width" target: nil action: nil]; ck.font = [NSFont systemFontOfSize: 12 weight: NSFontWeightBold]; ck.frame = NSMakeRect(14, TOP(510, 18), 124, 18);
			[pg addSubview: ck]; if (t == 1) p.half = ck; else p.full = ck;
		}
		NSArray *ar = @[@[@"↑", @50, @535, @126], @[@"↓", @50, @554, @125], @[@"←", @5, @554, @123], @[@"→", @95, @554, @124]];
		for (NSArray *x in ar) { NSButton *b = Key(x[0], NSMakeRect([x[1] doubleValue] + 1, TOP([x[2] doubleValue], 17), 42, 17), p, @selector(pressKey:), 10, NO); b.tag = [x[3] intValue]; [pg addSubview: b]; }
	}
	[w orderFrontRegardless];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		AppDelegate *d = [AppDelegate new]; app.delegate = d; [app run];
	}
	return 0;
}
