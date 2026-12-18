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
#import <CoreText/CoreText.h>

/* The characters and their names come from the system at run time, nothing is listed here: a code point is an emoji when the system's text engine draws it with the emoji
 * font (CTFontCreateForString answers the font named "...Emoji"); its name is the Unicode name (CFStringTransform "Any-Name"); the section is chosen from words of that
 * name, which is a GUESS (the Mac's categories come from Apple's data, not read here).  The order is the Unicode order.  Search matches the name. */
static NSMutableDictionary<NSString *, NSString *> *gNames;
static NSArray<NSArray *> *Sections(void) {
	static NSArray *cached; if (cached) return cached;
	gNames = [NSMutableDictionary dictionary];
	NSArray *cats = @[
		@[@"Smileys & People", @[@"FACE", @"SMIL", @"HAND", @"FINGER", @"PERSON", @"MAN ", @"WOMAN", @"BABY", @"HEART EYES", @"EYE", @"MOUTH", @"TONGUE", @"SKULL", @"GHOST", @"SPEAK", @"CLAP", @"THUMBS", @"BODY", @"FOOT", @"EAR", @"NOSE"]],
		@[@"Animals & Nature", @[@"ANIMAL", @"CAT", @"DOG", @"BIRD", @"FISH", @"FLOWER", @"TREE", @"LEAF", @"BEAR", @"MONKEY", @"HORSE", @"COW", @"PIG", @"RABBIT", @"INSECT", @"BUG", @"MOON", @"SUN", @"STAR", @"CLOUD", @"SNOW", @"RAIN", @"MOUNTAIN", @"WAVE"]],
		@[@"Food & Drink", @[@"FOOD", @"FRUIT", @"APPLE", @"PIZZA", @"CAKE", @"COFFEE", @"TEA", @"BEER", @"WINE", @"BREAD", @"MEAT", @"VEGETABLE", @"BURGER", @"CANDY", @"ICE CREAM", @"BOTTLE", @"CUP"]],
		@[@"Activity", @[@"BALL", @"GAME", @"TROPHY", @"MEDAL", @"SPORT", @"RUNNING", @"SWIMM", @"MUSIC", @"GUITAR", @"MICROPHONE", @"DICE", @"CARD", @"FOOTBALL"]],
		@[@"Travel & Places", @[@"CAR", @"TRAIN", @"AIRPLANE", @"SHIP", @"BOAT", @"BUS", @"BICYCLE", @"BUILDING", @"HOUSE", @"CASTLE", @"TRAFFIC", @"ROCKET", @"GLOBE", @"WORLD", @"MAP"]],
		@[@"Objects", @[@"PHONE", @"COMPUTER", @"CAMERA", @"BOOK", @"LIGHT BULB", @"KEY", @"LOCK", @"CLOCK", @"WATCH", @"TOOL", @"HAMMER", @"ENVELOPE", @"PEN", @"MONEY", @"GIFT", @"BELL"]],
		@[@"Symbols", @[@"HEART", @"SIGN", @"SYMBOL", @"ARROW", @"MARK", @"CIRCLE", @"SQUARE", @"DIAMOND", @"BUTTON", @"CHECK", @"CROSS", @"PLUS", @"MINUS", @"NUMBER"]]];
	NSMutableArray *buckets = [NSMutableArray array]; for (NSArray *c in cats) [buckets addObject: [NSMutableArray array]];
	CTFontRef base = CTFontCreateWithName(CFSTR("Helvetica"), 14, NULL);
	NSArray *ranges = @[@[@0x203C, @0x3299], @[@0x1F000, @0x1FAFF]];
	for (NSArray *r in ranges) for (UTF32Char c = [r[0] unsignedIntValue]; c <= [r[1] unsignedIntValue]; c++) {
		UTF32Char le = NSSwapHostIntToLittle(c); NSString *s = [[NSString alloc] initWithBytes: &le length: 4 encoding: NSUTF32LittleEndianStringEncoding]; if (!s) continue;
		CTFontRef f = CTFontCreateForString(base, (__bridge CFStringRef)s, CFRangeMake(0, (CFIndex)s.length)); NSString *fn = f ? (__bridge_transfer NSString *)CTFontCopyPostScriptName(f) : nil; if (f) CFRelease(f);
		if (![fn.lowercaseString containsString: @"emoji"]) continue;
		NSMutableString *nm = [s mutableCopy]; CFStringTransform((__bridge CFMutableStringRef)nm, NULL, CFSTR("Any-Name"), false);
		NSString *name = [[nm stringByReplacingOccurrencesOfString: @"\\N{" withString: @""] stringByReplacingOccurrencesOfString: @"}" withString: @""]; gNames[s] = name;
		NSUInteger b = cats.count - 1;   /* default: Symbols */
		for (NSUInteger i = 0; i < cats.count; i++) { for (NSString *k in cats[i][1]) if ([name containsString: k]) { b = i; goto found; } }
		found: [buckets[b] addObject: s];
	}
	if (base) CFRelease(base);
	NSMutableArray *out = [NSMutableArray array];
	for (NSUInteger i = 0; i < cats.count; i++) if ([buckets[i] count]) [out addObject: @[cats[i][0], buckets[i]]];
	cached = out; return out;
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
- (NSArray *)matching: (NSArray *)chars {   /* the search field: the character itself or a word of its Unicode name */
	if (!self.filter.length) return chars; NSString *q = self.filter.uppercaseString;
	return [chars filteredArrayUsingPredicate: [NSPredicate predicateWithBlock: ^BOOL(NSString *c, id b) { return [c containsString: self.filter] || [gNames[c] containsString: q]; }]];
}
- (void)rebuild {
	NSArray *recent = [NSUserDefaults.standardUserDefaults arrayForKey: @"RecentEmoji"] ?: @[];
	NSMutableArray *secs = [NSMutableArray arrayWithObject: @[@"FREQUENTLY USED", recent]]; [secs addObjectsFromArray: Sections()];
	NSView *doc = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 303, 100)]; doc.autoresizingMask = NSViewNotSizable; CGFloat y = 0; self.sectionY = [NSMutableArray array];
	for (NSArray *s in secs) {   /* first pass: the height of the document, sections top to bottom: a header 22 high, then rows of 6 cells 47 x 45 */
		NSArray *chars = s[1]; if (self.filter.length) chars = [self matching: chars];
		if (!chars.count && !(self.filter.length == 0 && [s[0] isEqual: @"FREQUENTLY USED"])) continue;
		[self.sectionY addObject: @(y)]; y += 22 + ceil(chars.count / 6.0) * 45;
	}
	doc.frame = NSMakeRect(0, 0, 303, MAX(y, 355)); CGFloat top = 0;
	for (NSArray *s in secs) {
		NSArray *chars = s[1]; if (self.filter.length) chars = [self matching: chars];
		if (!chars.count && !(self.filter.length == 0 && [s[0] isEqual: @"FREQUENTLY USED"])) continue;
		NSTextField *h = [NSTextField labelWithString: s[0]]; h.font = [NSFont boldSystemFontOfSize: 10]; h.textColor = NSColor.secondaryLabelColor; h.frame = NSMakeRect(12, NSHeight(doc.frame) - top - 18, 280, 14); [doc addSubview: h]; top += 22;
		for (NSUInteger i = 0; i < chars.count; i++) {
			NSButton *b = [NSButton buttonWithTitle: chars[i] target: self action: @selector(pick:)]; b.bordered = NO; b.font = [NSFont systemFontOfSize: 28]; b.focusRingType = NSFocusRingTypeNone;
			b.frame = NSMakeRect(12 + (i % 6) * 47, NSHeight(doc.frame) - top - (i / 6 + 1) * 45, 47, 45); [doc addSubview: b];
		}
		top += ceil(chars.count / 6.0) * 45;
	}
	self.scroll.documentView = doc; [doc scrollPoint: NSMakePoint(0, NSHeight(doc.frame))];   /* top of the list (the view is not flipped) */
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
