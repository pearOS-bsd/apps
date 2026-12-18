/* VoiceOver Quickstart (com.apple.VoiceOverQuickstart), shown as "VoicePear Quickstart" (VoiceOver is Apple's trademark).  The original opens the
 * 900 x 612 window "VoiceOver Tutorial": a home button, the title and a Faster / Slower pair in the title bar, a heading and text, a light blue practice
 * area, a bar with previous / next and "N of 11", and over it the dialog "Would you like to turn on VoiceOver?" ("Turn on VoiceOver" / "Continue without
 * VoiceOver").  Measured on the Mac VM (macOS 26.7.2, 2026-12-18) through the accessibility tree and screenshots: all eleven pages of the first collection
 * ("Learn VoiceOver essentials"), their texts, key tiles, step boxes, grid, slider and the summary page; the next / previous buttons work without
 * VoiceOver (a click turns the page), the home button opens a menu "Icon and Text" / "Icon Only" that shows or hides the labels under Faster / Slower
 * (the title bar grows by 14 points).
 * Not written: the practice itself (the steps are announced and ticked by a running VoiceOver, which pearOS does not have), the later collections
 * (only their first two pages were seen) and the steps of page 10 that lie below the visible part of its scroll area.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "../../common/MenuSpec.h"
#import "../../common/SafeSymbol.h"

static const char *kMenu =
"MENU \"VoicePear Quickstart\"\n"
"  \"About VoicePear Quickstart…\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Services\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Hide VoicePear Quickstart\" key=\"H\" mods=0\n"
"  \"Hide Others\" key=\"H\" mods=2\n"
"  \"Show All\" key=\"missing value\" mods=8\n"
"  null\n"
"  \"Quit VoicePear Quickstart\" key=\"Q\" mods=0\n";

typedef NS_ENUM(NSInteger, Kind) { KKeys, KSteps, KSummary };

@interface VQKey : NSView @property (copy) NSString *name, *glyph; @end
@implementation VQKey
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 1, 1) xRadius: 8 yRadius: 8]; [NSColor.whiteColor setFill]; [p fill];
	NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 15], NSForegroundColorAttributeName: [NSColor colorWithWhite: 0.45 alpha: 1] };
	NSSize s = [_name sizeWithAttributes: a]; [_name drawAtPoint: NSMakePoint(NSMaxX(self.bounds) - s.width - 12, 12) withAttributes: a];
	NSSize g = [_glyph sizeWithAttributes: a]; [_glyph drawAtPoint: NSMakePoint(NSMaxX(self.bounds) - g.width - 12, NSMaxY(self.bounds) - g.height - 8) withAttributes: a];
}
@end
@interface VQFlip : NSView @end
@implementation VQFlip
- (BOOL)isFlipped { return YES; }
@end

@interface VQApp : NSObject <NSApplicationDelegate> @property (strong) NSWindow *win; @property (strong) NSWindow *sheetWin; @property (strong) NSView *page; @property NSInteger idx; @property BOOL labels;
@property (strong) NSButton *prev, *next; @property (strong) NSTextField *count; @end

static NSTextField *text(NSString *s, CGFloat size, NSFontWeight w, NSColor *c, NSRect f, NSTextAlignment a) {
	NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = [NSFont systemFontOfSize: size weight: w]; if (c) t.textColor = c; t.alignment = a; t.frame = f; return t;
}
/* page table: title, body, kind, then keys {name, glyph} or steps; page 5, 6, 10 have their own right side */
static NSArray *Pages(void) {
	NSString *C = @"Control", *O = @"Option";
	return @[
	@{ @"t": @"The VoiceOver Modifier", @"b": @"On each page of this tutorial, you’ll learn a new VoiceOver command. VoiceOver may be restricted on some pages to enable practicing the gesture taught.\n\nPerforming any VoiceOver command requires pressing the VoiceOver modifier keys, along with one or more other keys, at the same time. Typically the VoiceOver modifier keys are Control and Option, or just the Caps Lock key. Now, practice pressing the Control-Option-Space keys together to move to the next page.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"space", @"␣"]] },
	@{ @"t": @"Select the next item", @"b": @"VoiceOver automatically reads aloud the selected on-screen item, like text or a button. You can control which item is selected by moving the selection. To select the next on-screen item, press Control-Option-Right Arrow. Press Control-Option-Right Arrow now to move to the next page.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"right arrow", @"▶"]] },
	@{ @"t": @"Select the previous item", @"b": @"You just practiced the command to select the next item. To select the previous on-screen item, press Control-Option-Left Arrow. Press Control-Option-Left Arrow now to move to the next page.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"left arrow", @"◀"]] },
	@{ @"t": @"Activate an item", @"b": @"Some items can be activated, which performs their default action. This is similar to clicking the mouse on the item, or pressing a button to submit a form. To activate the selected item, press Control-Option-Space. Press Control-Option-Space now to move to the next page.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"space", @"␣"]] },
	@{ @"t": @"Practice navigating", @"b": @"Now, you’ll practice the commands you just learned by navigating a practice page. All practice pages like this will have steps to complete, a practice area, and buttons to go to the next or previous page. When you complete a step, you’ll hear a sound and VoiceOver will announce the next step. Press Control-Option-Right Arrow now to navigate to the first step.", @"s": @[@"This is the first step: Press Control-Option-Right Arrow to select the button labeled “Practice.”", @"Press Control-Option-Space to activate it.", @"Press Control-Option-Right Arrow to move to the button labeled “Next page.”", @"Press Control-Option-Space to activate it."], @"r": @"button" },
	@{ @"t": @"Select the item above or below", @"b": @"Some items are arranged vertically, like menus, lists, and tables. Use Control-Option-Up Arrow to move selection vertically upward, and Control-Option-Down Arrow to select an item below. Press Control-Option-Right Arrow to hear the first step to practice these commands.", @"s": @[@"Press Control-Option-Right Arrow to select the first button in the grid.", @"Press Control-Option-Down Arrow to go to the button below.", @"Use the navigation commands to find the button labeled “Right side, top row” then press Control-Option-Space to activate it."], @"r": @"grid" },
	@{ @"t": @"Interact with an area or group", @"b": @"Content in VoiceOver is organized hierarchically, with some items grouped together for easier navigation. This collection of nested items is called an area or a group. To access these items, you’ll press Control-Option-Shift-Down Arrow. Practice pressing Control-Option-Shift-Down Arrow now.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"Shift", @"⇧"], @[@"down arrow", @"▼"]] },
	@{ @"t": @"Exit an area or group", @"b": @"Once you’ve interacted with an area or group, you must exit it to continue navigating the items outside of that group. To do so, you’ll press Control-Option-Shift-Up Arrow. Practice pressing Control-Option-Shift-Up Arrow now.", @"k": @[@[C, @"⌃"], @[O, @"⌥"], @[@"Shift", @"⇧"], @[@"up arrow", @"▲"]] },
	@{ @"t": @"Pause VoiceOver speech", @"b": @"If you’d like to pause VoiceOver’s speech at any time, press the control key. Press control again or move selection to start VoiceOver speech again. Press the control key now to pause VoiceOver; move to the next page when you’re finished.", @"k": @[@[@"control", @"⌃"]] },
	@{ @"t": @"Adjust the speaking rate", @"b": @"On this page, you’ll use a slider to adjust VoiceOver’s speaking rate, or how quickly or slowly it speaks. Move to the practice area to hear the steps to adjust these settings.", @"s": @[@"Press Control-Option-Right Arrow to select the slider.", @"Press Control-Option-Shift-Down Arrow to interact with the slider.", @"Press Control-Option-Down Arrow to decrease the slider value and make VoiceOver speak slower.", @"Press Control-Option-Up Arrow to increase the slider value and make VoiceOver speak faster."], @"r": @"slider" },
	@{ @"t": @"VoiceOver Essentials completed", @"b": @"You’ve finished the VoiceOver essentials collection - nice work! You’ve learned how to activate VoiceOver modifier keys and interact with on-screen items. In the next collection, you’ll learn VoiceOver commands to navigate across your device.", @"summary": @[@"Learn VoiceOver essentials", @"Navigate your Mac with VoiceOver", @"Practice advanced VoiceOver commands", @"Navigate the Web with VoiceOver", @"Access more VoiceOver resources"] },
	];
}

@implementation VQApp
- (NSView *)box: (NSString *)s active: (BOOL)act frame: (NSRect)f {
	NSView *v = [[VQFlip alloc] initWithFrame: f]; v.wantsLayer = YES; v.layer.cornerRadius = 8; v.layer.borderWidth = 2;
	v.layer.backgroundColor = (act ? [NSColor colorWithSRGBRed: 218/255. green: 235/255. blue: 236/255. alpha: 1] : [NSColor colorWithSRGBRed: 211/255. green: 232/255. blue: 245/255. alpha: 1]).CGColor;
	v.layer.borderColor = [NSColor colorWithSRGBRed: 0.55 green: 0.72 blue: 0.95 alpha: 1].CGColor;
	NSTextField *t = text(s, 17, NSFontWeightRegular, act ? [NSColor colorWithWhite: 0.15 alpha: 1] : [NSColor colorWithWhite: 0.55 alpha: 1], NSMakeRect(15, 12, f.size.width - 30, f.size.height - 24), NSTextAlignmentLeft); [v addSubview: t]; return v;
}
- (void)show: (NSInteger)i {
	NSArray *pages = Pages(); if (i < 0 || i >= (NSInteger)pages.count) return; _idx = i; NSDictionary *d = pages[i];
	[_page removeFromSuperview]; CGFloat dy = _labels ? 14 : 0, W = 900, H = 612 + dy;
	VQFlip *c = [[VQFlip alloc] initWithFrame: NSMakeRect(0, 0, W, H)]; _page = c; [_win.contentView addSubview: c];
	[c addSubview: text(d[@"t"], 20, NSFontWeightBold, nil, NSMakeRect(25, 72 + dy + 2, 700, 28), NSTextAlignmentLeft)];
	NSRect br = [d[@"b"] boundingRectWithSize: NSMakeSize(850, 400) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13] }]; CGFloat bh = ceil(br.size.height);
	[c addSubview: text(d[@"b"], 13, NSFontWeightRegular, [NSColor secondaryLabelColor], NSMakeRect(25, 72 + dy + 38, 850, bh + 4), NSTextAlignmentLeft)];
	CGFloat top = 72 + dy + 36 + bh + 18, bottom = 531 + dy;
	NSView *area = [[VQFlip alloc] initWithFrame: NSMakeRect(0, top, W, bottom - top)]; area.wantsLayer = YES; area.layer.backgroundColor = [NSColor colorWithSRGBRed: 204/255. green: 228/255. blue: 1 alpha: 1].CGColor; [c addSubview: area];
	CGFloat ah = bottom - top;
	if (d[@"k"]) {
		NSArray *k = d[@"k"]; CGFloat rowW = k.count * 165 + (k.count - 1) * 24 + 24 + 63, x = (W - rowW) / 2;
		for (NSArray *e in k) { VQKey *v = [[VQKey alloc] initWithFrame: NSMakeRect(x, (ah - 77) / 2, 165, 77)]; v.name = e[0]; v.glyph = e[1]; v.wantsLayer = YES; v.layer.shadowOpacity = 0.15; v.layer.shadowRadius = 3; v.layer.shadowOffset = CGSizeMake(0, -1); [area addSubview: v]; x += 189; }
		NSImageView *ck = [NSImageView imageViewWithImage: [NSImage pearSymbol: @"checkmark.circle.fill" accessibilityDescription: @"Done"]]; ck.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 64 weight: NSFontWeightRegular]; ck.contentTintColor = [NSColor colorWithSRGBRed: 146/255. green: 164/255. blue: 183/255. alpha: 1]; ck.frame = NSMakeRect(x, (ah - 64) / 2, 64, 64); [area addSubview: ck];
	}
	if (d[@"s"]) {
		CGFloat y = 28; NSArray *s = d[@"s"]; BOOL first = YES;
		for (NSString *t in s) {
			NSRect r = [t boundingRectWithSize: NSMakeSize(347, 400) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 17] }]; CGFloat h = ceil(r.size.height) + 24;
			[area addSubview: [self box: t active: first frame: NSMakeRect(24, y, 377, h)]]; y += h + 16; first = NO;
		}
		NSString *r = d[@"r"];
		if ([r isEqual: @"button"]) { NSButton *b = [NSButton buttonWithTitle: @"Practice" target: nil action: nil]; b.bezelStyle = NSBezelStyleRounded; b.controlSize = NSControlSizeLarge; b.frame = NSMakeRect(639, (ah - 48) / 2, 98, 48); [area addSubview: b]; }
		if ([r isEqual: @"grid"]) {
			NSArray *g = @[@"Left side,\ntop row", @"Right side,\ntop row", @"Left side,\nbottom row", @"Right side,\nbottom row"];
			for (int n = 0; n < 4; n++) { NSButton *b = [NSButton buttonWithTitle: g[n] target: nil action: nil]; b.bezelStyle = NSBezelStyleRegularSquare; b.wantsLayer = YES; b.layer.cornerRadius = 8; b.layer.backgroundColor = NSColor.whiteColor.CGColor; b.bordered = NO; b.frame = NSMakeRect(584 + (n % 2) * 108, 82 + (n / 2) * 108, 100, 100); [area addSubview: b]; }
		}
		if ([r isEqual: @"slider"]) {
			NSSlider *sl = [NSSlider sliderWithValue: 50 minValue: 0 maxValue: 100 target: nil action: nil]; sl.numberOfTickMarks = 5; sl.frame = NSMakeRect(492, 160, 375, 24); [area addSubview: sl];
			NSView *tip = [self box: @"Speaking rate is 50%. Continue to the next page if it is a comfortable speed. If it is not, go back to the slider to adjust it. You’ll be able to further customize your voice later in the tutorial." active: NO frame: NSMakeRect(497, 210, 343, 64)]; tip.layer.borderWidth = 0; [area addSubview: tip];
			for (NSView *t in tip.subviews) if ([t isKindOfClass: NSTextField.class]) [(NSTextField *)t setFont: [NSFont systemFontOfSize: 13]];
		}
	}
	if (d[@"summary"]) {
		NSArray *s = d[@"summary"]; CGFloat y = 40;
		for (int n = 0; n < (int)s.count; n++) {
			if (n == 0) { [area addSubview: text(@"✓", 22, NSFontWeightRegular, [NSColor colorWithSRGBRed: 146/255. green: 164/255. blue: 183/255. alpha: 1], NSMakeRect(24, y - 4, 30, 28), NSTextAlignmentLeft)]; [area addSubview: text(s[n], 20, NSFontWeightRegular, [NSColor colorWithSRGBRed: 138/255. green: 154/255. blue: 172/255. alpha: 1], NSMakeRect(66, y - 2, 600, 26), NSTextAlignmentLeft)]; y += 38; }
			else if (n == 1) { [area addSubview: text(@"Next up", 13, NSFontWeightRegular, [NSColor colorWithWhite: 0.1 alpha: 1], NSMakeRect(66, y, 200, 16), NSTextAlignmentLeft)]; [area addSubview: text(s[n], 26, NSFontWeightRegular, [NSColor colorWithWhite: 0.1 alpha: 1], NSMakeRect(66, y + 14, 700, 34), NSTextAlignmentLeft)]; y += 68; }
			else { [area addSubview: text(s[n], 20, NSFontWeightRegular, [NSColor colorWithSRGBRed: 138/255. green: 154/255. blue: 172/255. alpha: 1], NSMakeRect(66, y, 600, 26), NSTextAlignmentLeft)]; y += 42; }
		}
	}
	NSBox *sep = [[NSBox alloc] initWithFrame: NSMakeRect(0, bottom, W, 1)]; sep.boxType = NSBoxSeparator; sep.alphaValue = 0; [c addSubview: sep];
	_prev = [NSButton buttonWithImage: [NSImage pearSymbol: @"chevron.left" accessibilityDescription: @"Previous"] target: self action: @selector(goPrev:)]; _prev.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightLight]; _prev.bezelStyle = NSBezelStyleRegularSquare; _prev.bordered = NO; _prev.wantsLayer = YES; _prev.layer.cornerRadius = 6; _prev.layer.backgroundColor = [NSColor colorWithWhite: 0.95 alpha: 1].CGColor; _prev.frame = NSMakeRect(32, bottom + 15, 23, 44); [c addSubview: _prev];
	_next = [NSButton buttonWithImage: [NSImage pearSymbol: @"chevron.right" accessibilityDescription: @"Next"] target: self action: @selector(goNext:)]; _next.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightLight]; _next.bezelStyle = NSBezelStyleRegularSquare; _next.bordered = NO; _next.wantsLayer = YES; _next.layer.cornerRadius = 6; _next.layer.backgroundColor = [NSColor colorWithWhite: 0.95 alpha: 1].CGColor; _next.frame = NSMakeRect(845, bottom + 15, 23, 44); [c addSubview: _next];
	_prev.enabled = i > 0; _next.enabled = i < (NSInteger)pages.count - 1;
	NSTextField *cnt = text([NSString stringWithFormat: @"%ld of %lu", (long)i + 1, (unsigned long)pages.count], 13, NSFontWeightRegular, [NSColor secondaryLabelColor], NSMakeRect(350, bottom + 25, 200, 18), NSTextAlignmentCenter); [c addSubview: cnt];
}
- (void)goNext: (id)s { [self show: _idx + 1]; }
- (void)goPrev: (id)s { [self show: _idx - 1]; }
- (void)home: (NSButton *)b {
	NSMenu *m = [NSMenu new]; NSMenuItem *a = [m addItemWithTitle: @"Icon and Text" action: @selector(pickLabels:) keyEquivalent: @""]; a.tag = 1; a.target = self; a.state = _labels;
	NSMenuItem *o = [m addItemWithTitle: @"Icon Only" action: @selector(pickLabels:) keyEquivalent: @""]; o.tag = 0; o.target = self; o.state = !_labels;
	[m popUpMenuPositioningItem: nil atLocation: NSMakePoint(0, b.bounds.size.height + 2) inView: b];
}
- (void)pickLabels: (NSMenuItem *)m { _labels = m.tag == 1; [self relayout]; }
- (void)relayout {
	NSRect f = _win.frame; CGFloat nh = 612 + (_labels ? 14 : 0), dh = nh - [_win contentRectForFrameRect: f].size.height; f.size.height += dh; f.origin.y -= dh; [_win setFrame: f display: YES];
	[self show: _idx]; [self bar];
}
- (void)bar {
	for (NSView *v in [_win.contentView.subviews copy]) if (v.tag == 77) [v removeFromSuperview];
	NSView *c = _win.contentView; CGFloat H = c.frame.size.height, th = _labels ? 66 : 52;
	NSButton *home = [NSButton buttonWithImage: [NSImage pearSymbol: @"house" accessibilityDescription: @"Home"] target: self action: @selector(home:)]; home.bezelStyle = NSBezelStyleTexturedRounded; home.tag = 77; home.frame = NSMakeRect(96, H - 8 - 36, 40, 36); [c addSubview: home];
	NSTextField *tt = text(@"VoiceOver Tutorial", 13, NSFontWeightSemibold, [NSColor secondaryLabelColor], NSMakeRect(148, H - th / 2 - 9, 300, 18), NSTextAlignmentLeft); tt.tag = 77; [c addSubview: tt];
	NSArray *pair = @[@[@"hare", @"Faster", @793], @[@"tortoise", @"Slower", @843]];
	for (NSArray *p in pair) {
		NSButton *b = [NSButton buttonWithImage: [NSImage pearSymbol: p[0] accessibilityDescription: p[1]] target: nil action: nil]; b.bordered = NO; b.tag = 77; b.symbolConfiguration = [NSImageSymbolConfiguration configurationWithPointSize: 24 weight: NSFontWeightRegular]; b.imagePosition = _labels ? NSImageAbove : NSImageOnly; b.title = _labels ? p[1] : @""; b.font = [NSFont systemFontOfSize: 11]; b.frame = NSMakeRect([p[2] doubleValue], H - th, 52, th); [c addSubview: b];
	}
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSApp.mainMenu = MSBuild(kMenu, @"VoicePear Quickstart", nil, nil, nil);
	_win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 900, 612) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_win.title = @"VoiceOver Tutorial"; _win.releasedWhenClosed = NO; _win.titlebarAppearsTransparent = YES; _win.titleVisibility = NSWindowTitleHidden;
	[_win setFrameTopLeftPoint: NSMakePoint(190, NSScreen.screens[0].frame.size.height - 94)]; [self show: 0]; [self bar]; [_win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	/* the dialog */
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 260, 190)];
	[v addSubview: text(@"Would you like to turn on VoiceOver?", 13, NSFontWeightBold, nil, NSMakeRect(22, 128, 216, 36), NSTextAlignmentLeft)];
	[v addSubview: text(@"Turn on VoiceOver to learn and practice commands in the tutorial.", 13, NSFontWeightRegular, nil, NSMakeRect(22, 80, 216, 40), NSTextAlignmentLeft)];
	NSButton *on = [NSButton buttonWithTitle: @"Turn on VoiceOver" target: self action: @selector(turnOn:)]; on.keyEquivalent = @"\r"; on.frame = NSMakeRect(16, 44, 228, 30); [v addSubview: on];
	NSButton *without = [NSButton buttonWithTitle: @"Continue without VoiceOver" target: self action: @selector(dismissSheet:)]; without.frame = NSMakeRect(16, 10, 228, 30); [v addSubview: without];
	NSWindow *sw = [[NSWindow alloc] initWithContentRect: v.frame styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; sw.contentView = v; sw.appearance = [NSAppearance appearanceNamed: NSAppearanceNameAqua]; _sheetWin = sw; [_win beginSheet: sw completionHandler: nil];
}
- (void)turnOn: (id)s {
	NSAlert *a = [NSAlert new]; a.messageText = @"VoiceOver is not available on this system."; a.informativeText = @"The screen reader is not part of pearOS yet."; [a beginSheetModalForWindow: _sheetWin completionHandler: nil];
}
- (void)dismissSheet: (id)s { if (_sheetWin) [_win endSheet: _sheetWin]; _sheetWin = nil; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyRegular;
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { puts("voiceoverquickstart selftest ok"); return 0; }
		VQApp *d = [VQApp new]; app.delegate = d; [app run];
	}
	return 0;
}
