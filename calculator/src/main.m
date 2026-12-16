/* Calculator (com.apple.calculator), the Basic mode: the window of macOS 26 (230 x 408, round glass buttons 48 x 48 on a 54 point grid), an immediate-execution calculator on decimal numbers.  Geometry and colours
 * were read from the program of macOS 26.7.2 (accessibility API and pixels; docs/development/DEFAULT-APPS.md).  Scientific, Programmer, Convert, RPN, Math Notes and the history are not written. */
#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

/* The engine keeps the expression as typed (7+5, 8+2×) and evaluates it when = is pressed, with the usual precedence; the display shows the expression while it is typed, then the result with the
 * expression above it (the "Last Expression" and the "Edit field" of the original).  Numbers are decimals. */
@interface CalcEngine : NSObject
@property (strong) NSMutableArray<NSString *> *tokens;       /* number strings (raw digits) and operators + - * / % */
@property (copy) NSString *entry;                             /* the number being typed, raw ("" when none) */
@property (copy) NSString *result;                            /* the result shown after = (nil while typing) */
@property (copy) NSString *lastExpression;
@property (assign) BOOL undefined;
@property (assign) int decimals;
@property (assign) BOOL thousands;
@property (copy) NSString *repeatOp, *repeatOperand;
- (NSString *)expressionText;
- (NSString *)mainText;
- (BOOL)isClear;
- (void)digit: (int)d;
- (void)point;
- (void)op: (NSString *)o;
- (void)equals;
- (void)percent;
- (void)negate;
- (void)clear;
- (void)backspace;
@end

@implementation CalcEngine
- (instancetype)init { if ((self = [super init])) { self.decimals = 8; self.thousands = YES; [self allClear]; } return self; }
- (void)allClear { self.tokens = [NSMutableArray array]; self.entry = @""; self.result = nil; self.lastExpression = nil; self.undefined = NO; self.repeatOp = self.repeatOperand = nil; }
- (BOOL)isClear { return !self.tokens.count && !self.entry.length && !self.result; }
- (NSString *)group: (NSString *)raw {       /* a raw number with the thousands separators and the decimal separator of the locale */
	if (!raw.length) return @""; BOOL neg = [raw hasPrefix: @"-"]; NSString *e = neg ? [raw substringFromIndex: 1] : raw; NSRange p = [e rangeOfString: @"."];
	NSString *ip = p.location == NSNotFound ? e : [e substringToIndex: p.location], *fp = p.location == NSNotFound ? nil : [e substringFromIndex: p.location + 1];
	NSNumberFormatter *f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; f.usesGroupingSeparator = self.thousands; f.locale = NSLocale.currentLocale; f.maximumFractionDigits = 0;
	NSString *g = ip.length ? [f stringFromNumber: [NSDecimalNumber decimalNumberWithString: ip]] : @"0";
	return [NSString stringWithFormat: @"%@%@%@", neg ? @"-" : @"", g, fp ? [NSString stringWithFormat: @"%@%@", NSLocale.currentLocale.decimalSeparator, fp] : @""];
}
- (NSString *)show: (NSString *)t { if ([t isEqualToString: @"*"]) return @"×"; if ([t isEqualToString: @"/"]) return @"÷"; if ([t isEqualToString: @"-"]) return @"-"; if ([t length] == 1 && strchr("+%", [t characterAtIndex: 0])) return t; return [self group: t]; }
- (NSString *)expressionText { NSMutableString *s = [NSMutableString string]; for (NSString *t in self.tokens) [s appendString: [self show: t]]; [s appendString: [self group: self.entry]]; return s; }
- (NSString *)format: (NSDecimalNumber *)n {
	if ([n isEqualToNumber: NSDecimalNumber.notANumber]) return @"Undefined";
	NSNumberFormatter *f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; f.locale = NSLocale.currentLocale; f.usesGroupingSeparator = self.thousands; f.maximumFractionDigits = self.decimals; f.minimumFractionDigits = 0; f.roundingMode = NSNumberFormatterRoundHalfUp;
	if (fabs(n.doubleValue) >= 1e16) { f.numberStyle = NSNumberFormatterScientificStyle; f.maximumSignificantDigits = 9; f.exponentSymbol = @"e"; }
	return [f stringFromNumber: n];
}
- (NSString *)mainText { if (self.result) return self.result; if (!self.tokens.count && !self.entry.length) return @"0"; return [self expressionText]; }
- (NSDecimalNumber *)num: (NSString *)s { NSDecimalNumber *n = [NSDecimalNumber decimalNumberWithString: s locale: @{ NSLocaleDecimalSeparator: @"." }]; return n; }
- (NSDecimalNumberHandler *)h { return [NSDecimalNumberHandler decimalNumberHandlerWithRoundingMode: NSRoundPlain scale: 15 raiseOnExactness: NO raiseOnOverflow: NO raiseOnUnderflow: NO raiseOnDivideByZero: NO]; }
- (NSDecimalNumber *)apply: (NSString *)o to: (NSDecimalNumber *)a and: (NSDecimalNumber *)b {
	switch ([o characterAtIndex: 0]) {
		case '+': return [a decimalNumberByAdding: b withBehavior: self.h];
		case '-': return [a decimalNumberBySubtracting: b withBehavior: self.h];
		case '*': return [a decimalNumberByMultiplyingBy: b withBehavior: self.h];
		default: if ([b isEqualToNumber: NSDecimalNumber.zero]) { self.undefined = YES; return NSDecimalNumber.zero; } return [a decimalNumberByDividingBy: b withBehavior: self.h];
	}
}
/* tokens -> value: terms of * and / first; a number followed by % is that many hundredths (of the sum before it after + or -) */
- (NSDecimalNumber *)evaluate: (NSArray<NSString *> *)t {
	NSMutableArray *items = [NSMutableArray array]; NSDecimalNumber *h = [NSDecimalNumber decimalNumberWithString: @"100"];
	for (NSUInteger i = 0; i < t.count; i++) { NSString *x = t[i]; if ([x isEqualToString: @"%"]) { NSDecimalNumber *v = items.lastObject; [items removeLastObject]; NSString *prev = items.lastObject;
		if (items.count >= 2 && ([prev isEqualToString: @"+"] || [prev isEqualToString: @"-"])) { NSDecimalNumber *base = [self evaluate: [items subarrayWithRange: NSMakeRange(0, items.count - 1)]]; v = [[base decimalNumberByMultiplyingBy: v] decimalNumberByDividingBy: h]; } else v = [v decimalNumberByDividingBy: h];
		[items addObject: v]; }
		else if (strchr("+-*/", [x characterAtIndex: 0]) && x.length == 1 && !(i == 0 || strchr("+-*/", [t[i-1] characterAtIndex: 0]) ? NO : NO)) [items addObject: x]; else [items addObject: [self num: x]]; }
	/* the numbers may be NSDecimalNumber or operator strings: reduce * and / */
	NSMutableArray *r = [NSMutableArray array];
	for (NSUInteger i = 0; i < items.count; i++) { id x = items[i]; if ([x isKindOfClass: NSString.class] && ([x isEqualToString: @"*"] || [x isEqualToString: @"/"])) { NSDecimalNumber *a = r.lastObject; [r removeLastObject]; NSDecimalNumber *b = items[++i]; [r addObject: [self apply: x to: a and: b]]; } else [r addObject: x]; }
	NSDecimalNumber *acc = r.count ? r[0] : NSDecimalNumber.zero; for (NSUInteger i = 1; i + 1 < r.count; i += 2) acc = [self apply: r[i] to: acc and: r[i + 1]];
	return acc;
}
- (void)startFresh { if (self.result) { self.result = nil; if (!self.tokens.count) self.entry = @""; } }
- (void)digit: (int)d {
	if (self.undefined) self.undefined = NO;
	if (self.result) { self.result = nil; self.tokens = [NSMutableArray array]; self.entry = @""; self.repeatOp = nil; }
	NSString *e = self.entry; int digits = 0; for (NSUInteger i = 0; i < e.length; i++) if (isdigit([e characterAtIndex: i])) digits++;
	if (digits >= 15) return;
	if ([e isEqualToString: @"0"] || [e isEqualToString: @"-0"]) e = [e hasPrefix: @"-"] ? @"-" : @"";
	self.entry = [e stringByAppendingFormat: @"%d", d];
}
- (void)point { if (self.undefined) return; if (self.result) { self.result = nil; self.tokens = [NSMutableArray array]; self.entry = @""; } if ([self.entry containsString: @"."]) return; self.entry = !self.entry.length || [self.entry isEqualToString: @"-"] ? [self.entry stringByAppendingString: @"0."] : [self.entry stringByAppendingString: @"."]; }
- (void)op: (NSString *)o {
	if (self.undefined) return;
	if (self.result) { NSString *r = [self.result stringByReplacingOccurrencesOfString: NSLocale.currentLocale.groupingSeparator withString: @""]; self.tokens = [NSMutableArray arrayWithObject: [r stringByReplacingOccurrencesOfString: NSLocale.currentLocale.decimalSeparator withString: @"."]]; self.entry = @""; self.result = nil; self.tokens = [NSMutableArray arrayWithObject: self.tokens[0]]; [self.tokens addObject: o]; self.repeatOp = nil; return; }
	if (self.entry.length) { [self.tokens addObject: self.entry]; self.entry = @""; [self.tokens addObject: o]; }
	else if (self.tokens.count) { NSString *l = self.tokens.lastObject; if ([l isEqualToString: @"%"]) [self.tokens addObject: o]; else if (strchr("+-*/", [l characterAtIndex: 0]) && l.length == 1) self.tokens[self.tokens.count - 1] = o; else [self.tokens addObject: o]; }
	else if ([o isEqualToString: @"-"]) self.entry = @"-";
	else { [self.tokens addObject: @"0"]; [self.tokens addObject: o]; }
}
- (void)equals {
	if (self.undefined) return;
	if (self.result && self.repeatOp) {       /* = again: the last operation once more on the result */
		NSDecimalNumber *r = [self num: [[self.result stringByReplacingOccurrencesOfString: NSLocale.currentLocale.groupingSeparator withString: @""] stringByReplacingOccurrencesOfString: NSLocale.currentLocale.decimalSeparator withString: @"."]];
		NSArray *t = @[ r.stringValue, self.repeatOp, self.repeatOperand ]; self.lastExpression = [NSString stringWithFormat: @"%@%@%@", [self group: r.stringValue], [self show: self.repeatOp], [self group: self.repeatOperand]];
		NSDecimalNumber *v = [self evaluate: t]; self.result = self.undefined ? nil : [self format: v]; return;
	}
	NSMutableArray *t = [self.tokens mutableCopy]; if (self.entry.length) [t addObject: self.entry];
	while (t.count && strchr("+-*/", [t.lastObject characterAtIndex: 0]) && [t.lastObject length] == 1) [t removeLastObject];
	if (!t.count) return;
	if (t.count == 1 && !self.entry.length) { return; }
	NSString *expr = [self expressionText]; while (expr.length && strchr("+-×÷", 0)) break;
	NSDecimalNumber *v = [self evaluate: t];
	if (self.undefined) { self.lastExpression = [self expressionText]; self.tokens = [NSMutableArray array]; self.entry = @""; self.result = @"Undefined"; return; }
	/* the operation = repeats: the last operator and the number after it */
	for (NSInteger i = (NSInteger)t.count - 1; i >= 1; i--) { NSString *x = t[i]; if (x.length == 1 && strchr("+-*/", [x characterAtIndex: 0]) && i + 1 < (NSInteger)t.count) { self.repeatOp = x; self.repeatOperand = t[i + 1]; break; } }
	self.lastExpression = [self.expressionText stringByTrimmingCharactersInSet: [NSCharacterSet characterSetWithCharactersInString: @"+-×÷"]];
	self.tokens = [NSMutableArray array]; self.entry = @""; self.result = self.undefined ? nil : [self format: v];
}
- (void)percent { if (self.undefined) return; if (self.entry.length) { [self.tokens addObject: self.entry]; self.entry = @""; [self.tokens addObject: @"%"]; } else if (self.result) { NSDecimalNumber *r = [self num: [[self.result stringByReplacingOccurrencesOfString: NSLocale.currentLocale.groupingSeparator withString: @""] stringByReplacingOccurrencesOfString: NSLocale.currentLocale.decimalSeparator withString: @"."]]; self.result = [self format: [r decimalNumberByDividingBy: [NSDecimalNumber decimalNumberWithString: @"100"]]]; } }
- (void)negate { if (self.undefined) return; if (self.result) { self.result = [self.result hasPrefix: @"-"] ? [self.result substringFromIndex: 1] : [@"-" stringByAppendingString: self.result]; return; } if (self.entry.length) self.entry = [self.entry hasPrefix: @"-"] ? [self.entry substringFromIndex: 1] : [@"-" stringByAppendingString: self.entry]; else self.entry = @"-"; }
- (void)clear { if (self.entry.length && !self.result) self.entry = @""; else [self allClear]; }
- (void)backspace { if (self.undefined || self.result) return; if (self.entry.length) self.entry = [self.entry substringToIndex: self.entry.length - 1]; else if (self.tokens.count) { NSString *l = self.tokens.lastObject; [self.tokens removeLastObject]; if (!(l.length == 1 && strchr("+-*/%", [l characterAtIndex: 0]))) self.entry = [l substringToIndex: l.length - 1]; } }
@end

#define BG [NSColor colorWithSRGBRed: 36 / 255.0 green: 38 / 255.0 blue: 39 / 255.0 alpha: 1]
@interface CalcButton : NSButton
@property (assign) int kind;       /* 0 number, 1 function, 2 operator */
@property (assign) BOOL active;    /* an operator that is pending */
@property (assign) NSRect axRect;       /* what the accessibility API reports (window top left coordinates), zero: the frame */
@property (assign) BOOL calculatorGlyph, plain, dark;
@end
@implementation CalcButton
- (BOOL)isFlipped { return YES; }
- (NSRect)accessibilityFrame {       /* the original's controls report the circle itself: our views are drawn the same size, the accessibility frame is cut to it */
	NSRect r = self.axRect.size.width ? self.axRect : self.bounds;
	if (self.axRect.size.width) { NSRect wf = self.window.frame; r = NSMakeRect(wf.origin.x + r.origin.x, NSMaxY(wf) - r.origin.y - r.size.height, r.size.width, r.size.height); return r; }
	return [self.window convertRectToScreen: [self convertRect: r toView: nil]];
}
- (void)drawRect: (NSRect)d {
	NSColor *fill = self.kind == 2 ? [NSColor colorWithSRGBRed: 1 green: 146 / 255.0 blue: 0 alpha: 1] : self.kind == 1 ? [NSColor colorWithSRGBRed: 114 / 255.0 green: 116 / 255.0 blue: 117 / 255.0 alpha: 1] : [NSColor colorWithSRGBRed: 72 / 255.0 green: 73 / 255.0 blue: 74 / 255.0 alpha: 1];
	NSColor *text = NSColor.whiteColor;
	if (self.active) { fill = NSColor.whiteColor; text = [NSColor colorWithSRGBRed: 1 green: 146 / 255.0 blue: 0 alpha: 1]; }
	if (self.isHighlighted) fill = [fill blendedColorWithFraction: 0.25 ofColor: NSColor.whiteColor];
	if (self.dark) fill = [NSColor colorWithSRGBRed: 29 / 255.0 green: 30 / 255.0 blue: 31 / 255.0 alpha: 1];
	NSBezierPath *c = [NSBezierPath bezierPathWithOvalInRect: NSInsetRect(self.bounds, 0.5, 0.5)];
	if (!self.plain) { [fill setFill]; [c fill]; [[NSColor colorWithWhite: 1 alpha: 0.18] setStroke]; c.lineWidth = 1; [c stroke]; }
	if (self.calculatorGlyph) {       /* the mode button: a small calculator, drawn here (no symbol of that name on this system) */
		NSColor *w = NSColor.whiteColor; [w setStroke]; NSBezierPath *b = [NSBezierPath bezierPathWithRoundedRect: NSMakeRect(14, 11, 12, 18) xRadius: 2.2 yRadius: 2.2]; b.lineWidth = 1.5; [b stroke];
		[w setFill]; NSRectFill(NSMakeRect(16.5, 13.5, 7, 3)); for (int r = 0; r < 3; r++) for (int c = 0; c < 3; c++) NSRectFill(NSMakeRect(16.5 + 2.8 * c, 18.5 + 3.2 * r, 1.4, 1.4));
		return;
	}
	if (self.image) { NSImage *im = self.image; NSSize s = im.size; [im drawInRect: NSMakeRect((self.bounds.size.width - s.width) / 2, (self.bounds.size.height - s.height) / 2, s.width, s.height) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1]; return; }
	NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: self.title.length > 1 ? 22 : 26 weight: NSFontWeightRegular], NSForegroundColorAttributeName: text };
	NSSize sz = [self.title sizeWithAttributes: at]; [self.title drawAtPoint: NSMakePoint((self.bounds.size.width - sz.width) / 2, (self.bounds.size.height - sz.height) / 2) withAttributes: at];
}
@end

@interface CalcView : NSView
@end
@implementation CalcView
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)d { [BG setFill]; NSRectFill(self.bounds); }
@end

@interface CalcController : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation>
@property (strong) NSWindow *window;
@property (strong) CalcEngine *engine;
@property (strong) NSTextField *display, *expression;
@property (strong) CalcButton *clearButton;
@property (strong) NSMutableDictionary<NSString *, CalcButton *> *opButtons;
@end

static NSImage *Symbol(NSString *name, CGFloat size) { NSImage *i = [NSImage imageWithSystemSymbolName: name accessibilityDescription: nil]; if (!i) return nil; NSImageSymbolConfiguration *c = [NSImageSymbolConfiguration configurationWithPointSize: size weight: NSFontWeightMedium]; NSImage *r = [i imageWithSymbolConfiguration: c]; r = [r copy]; [r setTemplate: NO]; NSImage *t = [[NSImage alloc] initWithSize: r.size]; [t lockFocus]; [r drawAtPoint: NSZeroPoint fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1]; [NSColor.whiteColor set]; NSRectFillUsingOperation(NSMakeRect(0, 0, r.size.width, r.size.height), NSCompositingOperationSourceIn); [t unlockFocus]; return t; }

@implementation CalcController
- (void)refresh {
	NSString *s = self.engine.mainText; self.display.stringValue = s;
	CGFloat size = 30; NSFont *f; NSSize sz; do { f = [NSFont systemFontOfSize: size weight: NSFontWeightLight]; sz = [s sizeWithAttributes: @{ NSFontAttributeName: f }]; size -= 2; } while (sz.width > 206 && size > 12);
	self.display.font = f;
	self.expression.stringValue = self.engine.result ? (self.engine.lastExpression ?: @"") : @"";
	if ([self.engine.result isEqualToString: @"Undefined"]) self.engine.undefined = YES;
	self.clearButton.title = self.engine.isClear || self.engine.result ? @"AC" : @"C"; self.clearButton.needsDisplay = YES;
	NSString *last = self.engine.entry.length ? nil : self.engine.tokens.lastObject;
	for (NSString *k in self.opButtons) { self.opButtons[k].active = last && [last isEqualToString: k] && !self.engine.result; self.opButtons[k].needsDisplay = YES; }
}
- (void)press: (CalcButton *)b {
	NSString *t = b.identifier; CalcEngine *e = self.engine;
	if (t.length == 1 && isdigit([t characterAtIndex: 0])) [e digit: [t intValue]];
	else if ([t isEqualToString: @"."]) [e point]; else if ([t isEqualToString: @"+"] || [t isEqualToString: @"-"] || [t isEqualToString: @"*"] || [t isEqualToString: @"/"]) [e op: t];
	else if ([t isEqualToString: @"="]) [e equals]; else if ([t isEqualToString: @"%"]) [e percent]; else if ([t isEqualToString: @"n"]) [e negate]; else if ([t isEqualToString: @"AC"]) [e clear]; else if ([t isEqualToString: @"<"]) [e backspace];
	[self refresh];
}
- (void)buildWindow {
	self.engine = [CalcEngine new];
	NSRect f = NSMakeRect(190, 94, 230, 408);
	self.window = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	self.window.titlebarAppearsTransparent = YES; self.window.titleVisibility = NSWindowTitleHidden; self.window.delegate = self; self.window.releasedWhenClosed = NO; self.window.title = @"Calculator";
	self.window.appearance = [NSAppearance appearanceNamed: NSAppearanceNameDarkAqua]; [self.window setFrameAutosaveName: @"Calculator Window"];
	CalcView *root = [[CalcView alloc] initWithFrame: NSMakeRect(0, 0, 230, 408)]; self.window.contentView = root;
	root.wantsLayer = YES; root.layer.cornerRadius = 26; root.layer.cornerCurve = kCACornerCurveContinuous; root.layer.masksToBounds = YES;       /* the larger corners of a window with a toolbar */
	self.window.opaque = NO; self.window.backgroundColor = NSColor.clearColor;
	self.expression = [NSTextField labelWithString: @""]; self.expression.frame = NSMakeRect(10, 58, 210, 29); self.expression.alignment = NSTextAlignmentRight; self.expression.textColor = [NSColor colorWithWhite: 0.6 alpha: 1]; self.expression.font = [NSFont systemFontOfSize: 14 weight: NSFontWeightRegular]; [root addSubview: self.expression];
	self.display = [NSTextField labelWithString: @"0"]; self.display.frame = NSMakeRect(10, 86, 210, 42); self.display.alignment = NSTextAlignmentRight; self.display.textColor = [NSColor colorWithWhite: 0.93 alpha: 1]; self.display.font = [NSFont systemFontOfSize: 30 weight: NSFontWeightLight]; self.display.lineBreakMode = NSLineBreakByClipping; [root addSubview: self.display];
	NSArray *rows = @[ @[ @"<", @"AC", @"%", @"/" ], @[ @"7", @"8", @"9", @"*" ], @[ @"4", @"5", @"6", @"-" ], @[ @"1", @"2", @"3", @"+" ], @[ @"n", @"0", @".", @"=" ] ];
	NSDictionary *label = @{ @"/": @"÷", @"*": @"×", @"-": @"−", @"+": @"+", @"=": @"=", @"%": @"%", @"AC": @"AC", @".": @".", @"n": @"+/−" };
	NSDictionary *symbol = @{ @"<": @"delete.left", @"/": @"divide", @"*": @"multiply", @"-": @"minus", @"+": @"plus", @"=": @"equal", @"n": @"plus.forwardslash.minus" };
	self.opButtons = [NSMutableDictionary dictionary];
	for (int r = 0; r < 5; r++) for (int c = 0; c < 4; c++) {
		NSString *id_ = rows[r][c]; CalcButton *b = [[CalcButton alloc] initWithFrame: NSMakeRect(10 + 54 * c, 133 + 54 * r, 48, 48)];
		b.identifier = id_; b.bordered = NO; b.title = label[id_] ?: id_; b.target = self; b.action = @selector(press:);
		b.kind = c == 3 ? 2 : (r == 0 || [id_ isEqualToString: @"n"]) ? (r == 0 ? 1 : 0) : 0; if (r == 0) b.kind = c == 3 ? 2 : 1;
		if (symbol[id_]) { NSImage *im = Symbol(symbol[id_], 22); if (im) b.image = im; }
		if ([id_ isEqualToString: @"AC"]) self.clearButton = b;
		[root addSubview: b];
	}
	/* the operator buttons by operation: + - * / */
	self.opButtons = [NSMutableDictionary dictionary]; for (NSView *v in root.subviews) if ([v isKindOfClass: CalcButton.class]) { CalcButton *b = (CalcButton *)v; if ([@[ @"+", @"-", @"*", @"/" ] containsObject: b.identifier]) self.opButtons[b.identifier] = b; }
	/* the two round controls of the toolbar: the sidebar and the mode (drawn here: the toolbar of AppKit makes capsules, the original's are glass circles) */
	for (int i = 0; i < 2; i++) {
		CalcButton *b = [[CalcButton alloc] initWithFrame: NSMakeRect(i ? 184 : 104, 6, 40, 40)]; b.bordered = NO; b.kind = 0; b.identifier = i ? @"mode" : @"sidebar"; if (i) { b.calculatorGlyph = YES; b.dark = YES; } else { b.image = Symbol(@"sidebar.left", 18); b.plain = YES; } b.title = @"";
		b.axRect = i ? NSMakeRect(182, 0, 44, 52) : NSMakeRect(100, 0, 47, 52); b.accessibilityLabel = i ? @"Mode" : @"Show Sidebar"; [root addSubview: b];
	}
	/* the traffic lights sit 10 points further in than AppKit's default */
	for (NSNumber *k in @[ @(NSWindowCloseButton), @(NSWindowMiniaturizeButton), @(NSWindowZoomButton) ]) { NSButton *w = [self.window standardWindowButton: k.intValue]; w.frame = NSOffsetRect(w.frame, 10, -10); }
	[self refresh]; [self.window makeKeyAndOrderFront: nil];
}
- (void)applicationDidFinishLaunching: (NSNotification *)n { [self buildWindow]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)keyDown: (NSEvent *)e {}
- (BOOL)performKey: (NSEvent *)e {
	NSString *c = e.charactersIgnoringModifiers; if (!c.length) return NO; unichar ch = [c characterAtIndex: 0];
	if (e.modifierFlags & NSEventModifierFlagCommand) return NO;
	NSString *id_ = nil;
	if (ch >= '0' && ch <= '9') id_ = [NSString stringWithFormat: @"%c", ch]; else if (ch == '.' || ch == ',') id_ = @"."; else if (ch == '+' || ch == '-' || ch == '*' || ch == '/' || ch == '%') id_ = c;
	else if (ch == 'x' || ch == 'X') id_ = @"*"; else if (ch == '=' || ch == '\r' || ch == 3) id_ = @"="; else if (ch == 27 || ch == 'c' || ch == 'C') id_ = @"AC"; else if (ch == 127 || ch == NSDeleteCharacter) id_ = @"<";
	if (!id_) return NO;
	for (NSView *v in self.window.contentView.subviews) if ([v isKindOfClass: CalcButton.class] && [v.identifier isEqualToString: id_]) { CalcButton *b = (CalcButton *)v; [b highlight: YES]; [self press: b]; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ [b highlight: NO]; }); return YES; }
	return NO;
}
- (void)copy: (id)s { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString: self.engine.result ?: self.engine.mainText forType: NSPasteboardTypeString]; }
- (void)paste: (id)s { NSString *t = [NSPasteboard.generalPasteboard stringForType: NSPasteboardTypeString]; if (!t.length) return; NSDecimalNumber *n = [NSDecimalNumber decimalNumberWithString: [t stringByReplacingOccurrencesOfString: @"," withString: @""] locale: @{ NSLocaleDecimalSeparator: @"." }]; if ([n isEqualToNumber: NSDecimalNumber.notANumber]) return; self.engine.result = nil; self.engine.entry = [n stringValue]; [self refresh]; }
- (void)toggleThousands: (NSMenuItem *)i { self.engine.thousands = !self.engine.thousands; [self refresh]; }
- (void)setDecimals: (NSMenuItem *)i { self.engine.decimals = (int)i.tag; [self refresh]; }
- (void)alwaysOnTop: (NSMenuItem *)i { self.window.level = self.window.level == NSFloatingWindowLevel ? NSNormalWindowLevel : NSFloatingWindowLevel; }
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	if (i.action == @selector(setDecimals:)) i.state = self.engine.decimals == i.tag;
	if (i.action == @selector(toggleThousands:)) i.title = self.engine.thousands ? @"Hide Thousands Separator" : @"Show Thousands Separator";
	if (i.action == @selector(alwaysOnTop:)) i.state = self.window.level == NSFloatingWindowLevel;
	if (i.action == @selector(copy:)) return YES;
	if (i.action == @selector(paste:)) return [NSPasteboard.generalPasteboard stringForType: NSPasteboardTypeString] != nil;
	return YES;
}
@end

@interface CalcApp : NSApplication
@end
@implementation CalcApp
- (void)sendEvent: (NSEvent *)e { if (e.type == NSEventTypeKeyDown && [(CalcController *)self.delegate performKey: e]) return; [super sendEvent: e]; }
@end

static NSMenuItem *Item(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags mods) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k ?: @""]; i.keyEquivalentModifierMask = mods; return i; }
static NSMenu *Sub(NSMenu *m, NSString *t) { NSMenuItem *i = [m addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: t]; i.submenu = s; return s; }
int main(void) {
	@autoreleasepool {
		[NSUserDefaults.standardUserDefaults registerDefaults: @{ @"NSFullScreenMenuItemEverywhere": @NO }];
		NSApplication *app = [CalcApp sharedApplication]; CalcController *d = [CalcController new]; app.delegate = d;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSEventModifierFlags CMD = NSEventModifierFlagCommand, OPT = NSEventModifierFlagOption, CTL = NSEventModifierFlagControl;
		NSMenu *m = Sub(bar, @"Calculator");
		Item(m, @"About Calculator", @selector(orderFrontStandardAboutPanel:), nil, 0); [m addItem: NSMenuItem.separatorItem];
		app.servicesMenu = Sub(m, @"Services"); [m addItem: NSMenuItem.separatorItem];
		Item(m, @"Hide Calculator", @selector(hide:), @"h", CMD); Item(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT); Item(m, @"Show All", @selector(unhideAllApplications:), nil, 0); [m addItem: NSMenuItem.separatorItem];
		Item(m, @"Quit Calculator", @selector(terminate:), @"q", CMD);
		NSMenu *e = Sub(bar, @"Edit");
		Item(e, @"Undo", @selector(undo:), @"z", CMD); Item(e, @"Redo", @selector(redo:), @"z", CMD | NSEventModifierFlagShift); [e addItem: NSMenuItem.separatorItem];
		Item(e, @"Cut", @selector(cut:), @"x", CMD); Item(e, @"Copy", @selector(copy:), @"c", CMD); Item(e, @"Paste", @selector(paste:), @"v", CMD); Item(e, @"Delete", @selector(delete:), nil, 0); Item(e, @"Select All", @selector(selectAll:), @"a", CMD);
		NSMenu *v = Sub(bar, @"View");
		[v addItem: NSMenuItem.separatorItem]; Item(v, @"Basic", @selector(setMode:), @"1", CMD); Item(v, @"Scientific", @selector(setMode:), @"2", CMD); Item(v, @"Programmer", @selector(setMode:), @"3", CMD);
		[v addItem: NSMenuItem.separatorItem]; [v addItem: NSMenuItem.separatorItem];
		Item(v, @"Convert", @selector(convert:), @"c", CMD | OPT); Item(v, @"RPN Mode", @selector(rpn:), @"r", CMD); [v addItem: NSMenuItem.separatorItem];
		Item(v, @"Math Notes…", @selector(mathNotes:), @"m", CMD | OPT); [v addItem: NSMenuItem.separatorItem];
		Item(v, @"Hide Thousands Separator", @selector(toggleThousands:), nil, 0);
		NSMenu *dp = Sub(v, @"Decimal Places"); for (int i = 0; i <= 15; i++) { NSMenuItem *it = Item(dp, [NSString stringWithFormat: @"%d", i], @selector(setDecimals:), nil, 0); it.tag = i; }
		[v addItem: NSMenuItem.separatorItem]; Item(v, @"Show History", @selector(showHistory:), @"s", CMD | CTL);
		NSMenu *w = Sub(bar, @"Window"); app.windowsMenu = w;
		Item(w, @"Close", @selector(performClose:), @"w", CMD); Item(w, @"Close All", @selector(closeAll:), @"w", CMD | OPT).alternate = YES;
		Item(w, @"Minimize", @selector(performMiniaturize:), @"m", CMD); Item(w, @"Minimize All", @selector(miniaturizeAll:), @"m", CMD | OPT).alternate = YES;
		Item(w, @"Zoom", @selector(performZoom:), nil, 0); Item(w, @"Zoom All", @selector(zoomAll:), nil, 0).alternate = YES;
		[w addItem: NSMenuItem.separatorItem]; Item(w, @"Always on Top", @selector(alwaysOnTop:), nil, 0); [w addItem: NSMenuItem.separatorItem];
		Item(w, @"Bring All to Front", @selector(arrangeInFront:), nil, 0);
		NSMenu *h = Sub(bar, @"Help"); app.helpMenu = h; Item(h, @"Calculator Help", @selector(showHelp:), @"?", CMD);
		for (NSMenuItem *i in bar.itemArray) for (NSMenuItem *j in i.submenu.itemArray) { if (j.action && [d respondsToSelector: j.action]) j.target = d; for (NSMenuItem *q in j.submenu.itemArray) if (q.action && [d respondsToSelector: q.action]) q.target = d; }
		[app run];
	}
	return 0;
}
