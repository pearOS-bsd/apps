/* CharacterPalette (com.apple.CharacterPaletteIM): the Emoji & Symbols panel of Edit > Emoji & Symbols, Control-Command-Space and the Globe key.
 * MEASURED on the Mac VM (macOS 26.7.2, 2026-12-18; Control-Command-Space in TextEdit; AX tree + screen dump): a panel 320 x 481 at (480, 143), AXSystemDialog (window
 * level 20, the owner name of its window is "Emoji & Symbols"), above the text field's window and not activating it: a close button at the top left, a search
 * field, a scroll area 320 x 355 starting at y 87 with a table whose rows are sections (SUGGESTED, FREQUENTLY USED, then the categories) of emoji cells 47 x 45
 * (6 per row), and at the bottom the category bar: recently used (clock), smileys & people, animals & nature, food & drink, activity, travel & places, objects,
 * symbols, flags and a "more" chevron.  Clicking a cell types it into the field that has the keyboard focus (no activation of the palette).
 * NOT measured: the exact positions of the close / search / expand controls, the expanded window, skin tones, the search results, the Characters tab; the emoji
 * list here is NOT Apple's (their names and order come from Apple's data): sections are built from Unicode ranges, "frequently used" is kept in this program's
 * own preference (RecentEmoji).  Typing goes through key events with a Unicode string (CGEvent), which needs the Accessibility permission, where the Mac's palette uses
 * the input method protocol.  The font is the system's emoji font, read at run time.
 * Run:  CharacterPalette   (it toggles: a second start closes the panel).
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

static NSArray<NSArray *> *Sections(void) {
	NSArray *spec = @[
		@[@"Smileys & People", @[@[@0x1F600, @0x1F64F], @[@0x1F910, @0x1F92F], @[@0x1F440, @0x1F487]]],
		@[@"Animals & Nature", @[@[@0x1F400, @0x1F43F], @[@0x1F980, @0x1F9AE], @[@0x1F331, @0x1F344]]],
		@[@"Food & Drink", @[@[@0x1F345, @0x1F37F], @[@0x1F950, @0x1F96B]]],
		@[@"Activity", @[@[@0x1F3A0, @0x1F3CA], @[@0x26BD, @0x26BE]]],
		@[@"Travel & Places", @[@[@0x1F680, @0x1F6A4], @[@0x1F30D, @0x1F320]]],
		@[@"Objects", @[@[@0x1F4A1, @0x1F4FF]]],
		@[@"Symbols", @[@[@0x2764, @0x2764], @[@0x1F495, @0x1F49F], @[@0x1F4AF, @0x1F4AF], @[@0x2705, @0x2705], @[@0x274C, @0x274C]]],
	];
	NSMutableArray *out = [NSMutableArray array];
	for (NSArray *s in spec) {
		NSMutableArray *chars = [NSMutableArray array];
		for (NSArray *r in s[1]) for (UTF32Char c = [r[0] unsignedIntValue]; c <= [r[1] unsignedIntValue]; c++) {
			UTF32Char le = NSSwapHostIntToLittle(c); [chars addObject: [[NSString alloc] initWithBytes: &le length: 4 encoding: NSUTF32LittleEndianStringEncoding]];
		}
		[out addObject: @[s[0], chars]];
	}
	return out;
}

@interface CP : NSObject <NSApplicationDelegate, NSSearchFieldDelegate>
@property (strong) NSPanel *panel; @property (strong) NSView *grid; @property (strong) NSScrollView *scroll; @property (strong) NSMutableArray *sectionY; @property (strong) NSString *filter;
@end
@implementation CP
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(480, 800 - 143 - 481, 320, 481) styleMask: NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing: NSBackingStoreBuffered defer: NO];
	self.panel = p; p.level = 20; p.floatingPanel = YES; p.hidesOnDeactivate = NO; p.opaque = NO; p.backgroundColor = NSColor.clearColor; p.hasShadow = YES;
	NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 320, 481)]; v.material = NSVisualEffectMaterialMenu; v.state = NSVisualEffectStateActive; v.wantsLayer = YES; v.layer.cornerRadius = 12; p.contentView = v;
	NSButton *close = [NSButton buttonWithTitle: @"" target: NSApp action: @selector(terminate:)]; close.bezelStyle = NSBezelStyleCircular; close.image = [NSImage imageWithSystemSymbolName: @"xmark.circle.fill" accessibilityDescription: @"close"]; close.bordered = NO; close.frame = NSMakeRect(8, 451, 22, 22); [v addSubview: close];
	NSSearchField *sf = [[NSSearchField alloc] initWithFrame: NSMakeRect(12, 412, 296, 28)]; sf.delegate = self; sf.placeholderString = @"Search"; [v addSubview: sf];
	self.scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 40, 320, 355)]; self.scroll.hasVerticalScroller = YES; self.scroll.drawsBackground = NO; [v addSubview: self.scroll];
	[self rebuild];
	NSArray *cats = @[@"clock", @"face.smiling", @"pawprint", @"leaf", @"soccerball", @"car", @"lightbulb", @"heart", @"flag"]; CGFloat x = 14;
	for (NSUInteger i = 0; i < cats.count; i++) {
		NSButton *b = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: cats[i] accessibilityDescription: cats[i]] target: self action: @selector(jump:)]; b.bordered = NO; b.tag = (NSInteger)i; b.frame = NSMakeRect(x, 8, 28, 24); [v addSubview: b]; x += 33;
	}
	[p orderFrontRegardless];
}
- (void)rebuild {
	NSArray *recent = [NSUserDefaults.standardUserDefaults arrayForKey: @"RecentEmoji"] ?: @[];
	NSMutableArray *secs = [NSMutableArray arrayWithObject: @[@"FREQUENTLY USED", recent]]; [secs addObjectsFromArray: Sections()];
	NSView *doc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 303, 100)]; doc.autoresizingMask = NSViewNotSizable; CGFloat y = 0; self.sectionY = [NSMutableArray array];
	for (NSArray *s in secs) {   /* first pass: the height of the document, sections top to bottom: a header 22 high, then rows of 6 cells 47 x 45 */
		NSArray *chars = s[1]; if (self.filter.length) chars = [chars filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"self CONTAINS %@", self.filter]];
		if (!chars.count && !(self.filter.length == 0 && [s[0] isEqual: @"FREQUENTLY USED"])) continue;
		[self.sectionY addObject: @(y)]; y += 22 + ceil(chars.count / 6.0) * 45;
	}
	doc.frame = NSMakeRect(0, 0, 303, MAX(y, 355)); CGFloat top = 0;
	for (NSArray *s in secs) {
		NSArray *chars = s[1]; if (self.filter.length) chars = [chars filteredArrayUsingPredicate: [NSPredicate predicateWithFormat: @"self CONTAINS %@", self.filter]];
		if (!chars.count && !(self.filter.length == 0 && [s[0] isEqual: @"FREQUENTLY USED"])) continue;
		NSTextField *h = [NSTextField labelWithString: s[0]]; h.font = [NSFont boldSystemFontOfSize: 10]; h.textColor = NSColor.secondaryLabelColor; h.frame = NSMakeRect(12, NSHeight(doc.frame) - top - 18, 280, 14); [doc addSubview: h]; top += 22;
		for (NSUInteger i = 0; i < chars.count; i++) {
			NSButton *b = [NSButton buttonWithTitle: chars[i] target: self action: @selector(pick:)]; b.bordered = NO; b.font = [NSFont systemFontOfSize: 28]; b.focusRingType = NSFocusRingTypeNone;
			b.frame = NSMakeRect(12 + (i % 6) * 47, NSHeight(doc.frame) - top - (i / 6 + 1) * 45, 47, 45); [doc addSubview: b];
		}
		top += ceil(chars.count / 6.0) * 45;
	}
	self.scroll.documentView = doc;
}
- (void)pick: (NSButton *)b {   /* type the emoji into the field that has the keyboard focus, and remember it */
	NSString *s = b.title; UniChar buf[8]; NSUInteger n = MIN(s.length, 8); [s getCharacters: buf range: NSMakeRange(0, n)];
	for (int down = 1; down >= 0; down--) { CGEventRef e = CGEventCreateKeyboardEvent(NULL, 0, down); CGEventKeyboardSetUnicodeString(e, (UniCharCount)n, buf); CGEventPost(kCGHIDEventTap, e); CFRelease(e); }
	NSMutableArray *r = [([NSUserDefaults.standardUserDefaults arrayForKey: @"RecentEmoji"] ?: @[]) mutableCopy]; [r removeObject: s]; [r insertObject: s atIndex: 0]; while (r.count > 24) [r removeLastObject];
	[NSUserDefaults.standardUserDefaults setObject: r forKey: @"RecentEmoji"];
}
- (void)jump: (NSButton *)b {
	NSInteger i = MIN(b.tag, (NSInteger)self.sectionY.count - 1); NSView *doc = self.scroll.documentView; if (i < 0) return;
	[doc scrollPoint: NSMakePoint(0, NSHeight(doc.frame) - [self.sectionY[i] doubleValue] - 355)];
}
- (void)controlTextDidChange: (NSNotification *)n { self.filter = [n.object stringValue]; [self rebuild]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		for (NSRunningApplication *r in [NSRunningApplication runningApplicationsWithBundleIdentifier: @"com.apple.CharacterPaletteIM"]) if (r.processIdentifier != getpid()) { [r terminate]; return 0; }   /* a second start closes the panel */
		CP *d = [CP new]; app.delegate = d; [app run];
	}
	return 0;
}
