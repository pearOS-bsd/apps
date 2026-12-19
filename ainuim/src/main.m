/* AinuIM (com.apple.inputmethod.Ainu): the Ainu input method: Latin letters become Ainu katakana (including the small final-consonant kana).
 * What was measured on the Mac VM (macOS 26.7.2, 2026-12-19): /System/Library/Input Methods/AinuIM.app is a classic IMK application (no appex), LSUIElement; IMKServer
 * connection "com.apple.inputmethod.Ainu.IMK_Connection", controller class AINInputController, one input mode com.apple.inputmethod.AinuIM.Ainu (TISTypeKeyboardInputMode,
 * language ain, icon Ainu.tiff); no engine framework (only InputMethodKit and AppKit are linked); the table is the plist AinuRomaji.plist.  Enabling the mode on the Mac needs the
 * bundle's input method source first (TISEnableInputSource of com.apple.inputmethod.AinuIM.Ainu returned 0 but TISSelectInputSource -50 until the bundle was enabled).
 * NOT verified: Apple's behaviour was NOT compared.  The probe (typing strings into TextEdit through the active mode and reading the text back) timed out on the VM, so the
 * table below is written from the Ainu katakana orthography (Unicode block "Katakana Phonetic Extensions": small k s t n h p m r letters, ㇰ ㇱ ㇲ ㇳ ㇴ ㇵ ㇶ ㇷ ㇸ ㇹ ㇷ゚ ㇺ ㇻ..ㇿ) and is a GUESS, in
 * particular the vowel-harmony of final h and r, final s, "ti" / "tu", and what Apple shows as marked text.  Our extra: AinuIM --convert STRING prints the conversion.
 * Done: IMKServer + IMKInputController: letters are collected as marked text (the converted preview), Space or any other key commits, Return commits, Backspace edits.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <InputMethodKit/InputMethodKit.h>

static NSString *Conv(NSString *in) {
	static NSDictionary *syl, *coda; static NSString *V = @"aiueo";
	if (!syl) {
		syl = @{ @"k": @[@"カ", @"キ", @"ク", @"ケ", @"コ"], @"s": @[@"サ", @"シ", @"ス", @"セ", @"ソ"], @"t": @[@"タ", @"ティ", @"トゥ", @"テ", @"ト"], @"c": @[@"チャ", @"チ", @"チュ", @"チェ", @"チョ"],
			@"n": @[@"ナ", @"ニ", @"ヌ", @"ネ", @"ノ"], @"h": @[@"ハ", @"ヒ", @"フ", @"ヘ", @"ホ"], @"p": @[@"パ", @"ピ", @"プ", @"ペ", @"ポ"], @"m": @[@"マ", @"ミ", @"ム", @"メ", @"モ"],
			@"y": @[@"ヤ", @"イ", @"ユ", @"イェ", @"ヨ"], @"r": @[@"ラ", @"リ", @"ル", @"レ", @"ロ"], @"w": @[@"ワ", @"ウィ", @"ウ", @"ウェ", @"ウォ"] };
		coda = @{ @"k": @"ㇰ", @"t": @"ㇳ", @"n": @"ㇴ", @"p": @"ㇷ゚", @"m": @"ㇺ", @"y": @"ィ", @"w": @"ゥ", @"s": @[@"ㇱ", @"ㇱ", @"ㇲ", @"ㇱ", @"ㇱ"], @"h": @[@"ㇵ", @"ㇶ", @"ㇷ", @"ㇸ", @"ㇹ"], @"r": @[@"ㇻ", @"ㇼ", @"ㇽ", @"ㇾ", @"ㇿ"] };
	}
	NSString *s = in.lowercaseString; NSMutableString *out = [NSMutableString string]; NSInteger lastV = 0;
	NSArray *kana = @[@"ア", @"イ", @"ウ", @"エ", @"オ"];
	for (NSUInteger i = 0; i < s.length; i++) {
		NSString *c = [s substringWithRange: NSMakeRange(i, 1)]; NSUInteger v = [V rangeOfString: c].location;
		if (v != NSNotFound) { [out appendString: kana[v]]; lastV = (NSInteger)v; continue; }
		NSString *next = i + 1 < s.length ? [s substringWithRange: NSMakeRange(i + 1, 1)] : nil; NSUInteger nv = next ? [V rangeOfString: next].location : NSNotFound;
		if (syl[c] && nv != NSNotFound) { [out appendString: syl[c][nv]]; lastV = (NSInteger)nv; i++; continue; }
		id cd = coda[c];   /* a consonant not followed by a vowel: the small final kana (harmonised with the vowel before it where the orthography does so) */
		if ([cd isKindOfClass: [NSArray class]]) [out appendString: cd[lastV]]; else if (cd) [out appendString: cd]; else [out appendString: c];
	}
	return out;
}

@interface AINInputController : IMKInputController @property (strong) NSMutableString *buf; @end
@implementation AINInputController
- (NSMutableString *)b { if (!_buf) _buf = [NSMutableString string]; return _buf; }
- (NSUInteger)recognizedEvents: (id)sender { return NSEventMaskKeyDown; }
- (void)show: (id)client { [client setMarkedText: Conv(self.b) selectionRange: NSMakeRange(Conv(self.b).length, 0) replacementRange: NSMakeRange(NSNotFound, 0)]; }
- (void)commit: (id)client { if (!self.b.length) return; [client insertText: Conv(self.b) replacementRange: NSMakeRange(NSNotFound, 0)]; [self.b setString: @""]; }
- (BOOL)inputText: (NSString *)s client: (id)client {
	unichar c = s.length ? [s characterAtIndex: 0] : 0;
	if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) { [self.b appendString: s]; [self show: client]; return YES; }
	if (self.b.length) { [self commit: client]; if (c == ' ') return YES; }   /* the space only commits; any other key is typed after the commit */
	return NO;
}
- (BOOL)didCommandBySelector: (SEL)sel client: (id)client {
	if (!self.b.length) return NO;
	if (sel == @selector(insertNewline:)) { [self commit: client]; return YES; }
	if (sel == @selector(deleteBackward:)) { [self.b deleteCharactersInRange: NSMakeRange(self.b.length - 1, 1)]; self.b.length ? [self show: client] : [client setMarkedText: @"" selectionRange: NSMakeRange(0, 0) replacementRange: NSMakeRange(NSNotFound, 0)]; return YES; }
	if (sel == @selector(cancelOperation:)) { [self.b setString: @""]; [client setMarkedText: @"" selectionRange: NSMakeRange(0, 0) replacementRange: NSMakeRange(NSNotFound, 0)]; return YES; }
	return NO;
}
- (void)deactivateServer: (id)client { [self commit: client]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		if (argc > 2 && !strcmp(argv[1], "--convert")) { printf("%s\n", Conv(@(argv[2])).UTF8String); return 0; }
		if (argc > 2 && !strcmp(argv[1], "--make-icon")) {   /* the menu icon: a template image with the glyph ア drawn by us (16 x 16 points, @2x) */
			NSImage *i = [NSImage imageWithSize: NSMakeSize(16, 16) flipped: NO drawingHandler: ^BOOL(NSRect r) {
				NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: NSColor.blackColor }; NSSize s = [@"ア" sizeWithAttributes: a];
				[@"ア" drawAtPoint: NSMakePoint(NSMidX(r) - s.width / 2, NSMidY(r) - s.height / 2) withAttributes: a]; return YES; }];
			[[i TIFFRepresentation] writeToFile: @(argv[2]) atomically: YES]; return 0;
		}
		NSString *name = [NSBundle.mainBundle objectForInfoDictionaryKey: @"InputMethodConnectionName"];
		IMKServer *srv = [[IMKServer alloc] initWithName: name bundleIdentifier: NSBundle.mainBundle.bundleIdentifier];
		if (!srv) { fprintf(stderr, "AinuIM: no IMKServer\n"); return 1; }
		[NSApplication sharedApplication]; [NSApp run];
	}
	return 0;
}
