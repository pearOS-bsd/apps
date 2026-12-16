/* Grapher (com.apple.grapher): our own program on the public AppKit API.  2D Cartesian graphs of y=f(x) with an expression
   evaluator of our own, pan and zoom, menus, titles and key equivalents as the original's MainMenu.  The original's document
   format (.gcx, an NSArchiver stream of private classes) is NOT read or written. */
#import <Cocoa/Cocoa.h>
#include <math.h>

/* ------------------------------------------------------------------ expression evaluator */
@interface GXNode : NSObject
@property (nonatomic) int kind;          /* 0 number, 1 variable, 2 unary minus, 3 binary, 4 function */
@property (nonatomic) double num; @property (nonatomic) char op; @property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) GXNode *a, *b;
@end
@implementation GXNode
- (double)eval:(double)x
{
	switch (self.kind) {
	case 0: return self.num;
	case 1: return x;
	case 2: return -[self.a eval:x];
	case 3: { double l = [self.a eval:x], r = [self.b eval:x];
		switch (self.op) { case '+': return l + r; case '-': return l - r; case '*': return l * r; case '/': return l / r; default: return pow(l, r); } }
	default: {
		double v = [self.a eval:x]; NSString *n = self.name;
		if ([n isEqualToString:@"sin"]) return sin(v); if ([n isEqualToString:@"cos"]) return cos(v); if ([n isEqualToString:@"tan"]) return tan(v);
		if ([n isEqualToString:@"asin"] || [n isEqualToString:@"arcsin"]) return asin(v); if ([n isEqualToString:@"acos"] || [n isEqualToString:@"arccos"]) return acos(v);
		if ([n isEqualToString:@"atan"] || [n isEqualToString:@"arctan"]) return atan(v);
		if ([n isEqualToString:@"sinh"]) return sinh(v); if ([n isEqualToString:@"cosh"]) return cosh(v); if ([n isEqualToString:@"tanh"]) return tanh(v);
		if ([n isEqualToString:@"exp"]) return exp(v); if ([n isEqualToString:@"ln"]) return log(v); if ([n isEqualToString:@"log"]) return log10(v);
		if ([n isEqualToString:@"sqrt"]) return sqrt(v); if ([n isEqualToString:@"abs"]) return fabs(v); if ([n isEqualToString:@"floor"]) return floor(v); if ([n isEqualToString:@"ceil"]) return ceil(v);
		if ([n isEqualToString:@"sgn"]) return v > 0 ? 1 : v < 0 ? -1 : 0;
		return NAN; }
	}
}
@end

@interface GXParser : NSObject
- (GXNode *)parse:(NSString *)s;
@end
@implementation GXParser
{ NSString *src; NSUInteger pos; BOOL bad; }
static GXNode *N(int k) { GXNode *n = [GXNode new]; n.kind = k; return n; }
- (unichar)peek { while (pos < [src length] && [src characterAtIndex:pos] == ' ') pos++; return pos < [src length] ? [src characterAtIndex:pos] : 0; }
- (GXNode *)parse:(NSString *)s
{
	src = s; pos = 0; bad = NO; GXNode *n = [self expr]; if ([self peek] != 0) bad = YES; return bad ? nil : n;
}
- (GXNode *)expr
{
	GXNode *l = [self term];
	for (;;) { unichar c = [self peek]; if (c != '+' && c != '-') return l; pos++; GXNode *b = N(3); b.op = (char)c; b.a = l; b.b = [self term]; l = b; }
}
- (BOOL)startsFactor { unichar c = [self peek]; return (c >= '0' && c <= '9') || c == '.' || c == '(' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == 0x3c0; }
- (GXNode *)term
{
	GXNode *l = [self unary];
	for (;;) {
		unichar c = [self peek]; GXNode *b = N(3);
		if (c == '*' || c == '/') { pos++; b.op = (char)c; b.a = l; b.b = [self unary]; l = b; }
		else if (c == 0xd7) { pos++; b.op = '*'; b.a = l; b.b = [self unary]; l = b; }
		else if ([self startsFactor]) { b.op = '*'; b.a = l; b.b = [self unary]; l = b; }      /* 2x, 3(x+1), x sin(x) */
		else return l;
	}
}
- (GXNode *)unary
{
	unichar c = [self peek]; if (c == '-') { pos++; GXNode *n = N(2); n.a = [self unary]; return n; } if (c == '+') { pos++; return [self unary]; }
	GXNode *base = [self atom]; if ([self peek] == '^') { pos++; GXNode *p = N(3); p.op = '^'; p.a = base; p.b = [self unary]; return p; } return base;
}
- (GXNode *)atom
{
	unichar c = [self peek];
	if ((c >= '0' && c <= '9') || c == '.') { NSUInteger s = pos; while (pos < [src length] && (([src characterAtIndex:pos] >= '0' && [src characterAtIndex:pos] <= '9') || [src characterAtIndex:pos] == '.')) pos++; GXNode *n = N(0); n.num = [[src substringWithRange:NSMakeRange(s, pos - s)] doubleValue]; return n; }
	if (c == '(') { pos++; GXNode *n = [self expr]; if ([self peek] != ')') bad = YES; else pos++; return n; }
	if (c == '|') { pos++; GXNode *n = N(4); n.name = @"abs"; n.a = [self expr]; if ([self peek] != '|') bad = YES; else pos++; return n; }
	if (c == 0x3c0) { pos++; GXNode *n = N(0); n.num = M_PI; return n; }
	if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
		NSUInteger s = pos; while (pos < [src length] && (([src characterAtIndex:pos] >= 'a' && [src characterAtIndex:pos] <= 'z') || ([src characterAtIndex:pos] >= 'A' && [src characterAtIndex:pos] <= 'Z'))) pos++;
		NSString *id_ = [src substringWithRange:NSMakeRange(s, pos - s)];
		if ([id_ isEqualToString:@"x"]) return N(1);
		if ([id_ isEqualToString:@"pi"]) { GXNode *n = N(0); n.num = M_PI; return n; }
		if ([id_ isEqualToString:@"e"]) { GXNode *n = N(0); n.num = M_E; return n; }
		if ([self peek] == '(') { pos++; GXNode *n = N(4); n.name = id_; n.a = [self expr]; if ([self peek] != ')') bad = YES; else pos++; return n; }
		if ([id_ length] > 1) { pos = s + 1; return N(1); }
		bad = YES; return N(0);
	}
	bad = YES; return N(0);
}
@end

/* ------------------------------------------------------------------ the graph */
@interface GXGraphView : NSView
@property (nonatomic, strong) NSMutableArray<NSString *> *equations;
@property (nonatomic) double cx, cy, scale;       /* the centre of the view in graph units, and points per unit */
@end
@implementation GXGraphView
{ NSPoint drag; }
- (instancetype)initWithFrame:(NSRect)f { self = [super initWithFrame:f]; _equations = [NSMutableArray arrayWithObject:@"y=x^2"]; _scale = 40; return self; }
- (BOOL)isFlipped { return NO; }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSPoint)toView:(double)x y:(double)y { NSRect b = [self bounds]; return NSMakePoint(b.size.width / 2 + (x - _cx) * _scale, b.size.height / 2 + (y - _cy) * _scale); }
+ (NSColor *)curveColor:(NSUInteger)i { NSArray *c = @[[NSColor systemBlueColor], [NSColor systemRedColor], [NSColor systemGreenColor], [NSColor systemOrangeColor], [NSColor systemPurpleColor]]; return c[i % [c count]]; }
static double Step(double span) { double raw = span / 8, p = pow(10, floor(log10(raw))), m = raw / p; return (m < 1.5 ? 1 : m < 3.5 ? 2 : m < 7.5 ? 5 : 10) * p; }
- (void)drawRect:(NSRect)dirty
{
	NSRect b = [self bounds]; [[NSColor textBackgroundColor] setFill]; NSRectFill(b);
	double x0 = _cx - b.size.width / 2 / _scale, x1 = _cx + b.size.width / 2 / _scale, y0 = _cy - b.size.height / 2 / _scale, y1 = _cy + b.size.height / 2 / _scale;
	double st = Step(x1 - x0); NSDictionary *at = @{NSFontAttributeName: [NSFont systemFontOfSize:10], NSForegroundColorAttributeName: [NSColor secondaryLabelColor]};
	for (double x = ceil(x0 / st) * st; x <= x1; x += st) {
		NSPoint p = [self toView:x y:0]; [[NSColor colorWithWhite:0.5 alpha:0.2] setFill]; NSRectFill(NSMakeRect(floor(p.x), 0, 1, b.size.height));
		if (fabs(x) > st / 2) { NSPoint o = [self toView:0 y:0]; double ly = MIN(MAX(o.y - 14, 4), b.size.height - 16); [[NSString stringWithFormat:@"%g", round(x / st * 1e6) / 1e6 * st] drawAtPoint:NSMakePoint(p.x + 3, ly) withAttributes:at]; }
	}
	for (double y = ceil(y0 / st) * st; y <= y1; y += st) {
		NSPoint p = [self toView:0 y:y]; [[NSColor colorWithWhite:0.5 alpha:0.2] setFill]; NSRectFill(NSMakeRect(0, floor(p.y), b.size.width, 1));
		if (fabs(y) > st / 2) { NSPoint o = [self toView:0 y:0]; double lx = MIN(MAX(o.x + 4, 4), b.size.width - 40); [[NSString stringWithFormat:@"%g", round(y / st * 1e6) / 1e6 * st] drawAtPoint:NSMakePoint(lx, p.y + 2) withAttributes:at]; }
	}
	NSPoint o = [self toView:0 y:0]; [[NSColor labelColor] setFill]; NSRectFill(NSMakeRect(0, floor(o.y), b.size.width, 1)); NSRectFill(NSMakeRect(floor(o.x), 0, 1, b.size.height));
	GXParser *ps = [GXParser new];
	for (NSUInteger i = 0; i < [_equations count]; i++) {
		NSString *e = _equations[i]; NSRange eq = [e rangeOfString:@"="]; NSString *rhs = eq.location == NSNotFound ? e : [e substringFromIndex:eq.location + 1];
		GXNode *n = [ps parse:rhs]; if (!n) continue;
		NSBezierPath *path = [NSBezierPath bezierPath]; [path setLineWidth:2]; BOOL pen = NO; double prev = NAN;
		for (double px = 0; px <= b.size.width; px += 1) {
			double x = _cx + (px - b.size.width / 2) / _scale, y = [n eval:x];
			if (!isfinite(y) || fabs(y) > 1e6 || (pen && isfinite(prev) && fabs(y - prev) * _scale > b.size.height * 2)) { pen = NO; prev = NAN; continue; }
			NSPoint p = [self toView:x y:y]; if (!pen) { [path moveToPoint:p]; pen = YES; } else [path lineToPoint:p]; prev = y;
		}
		[[GXGraphView curveColor:i] setStroke]; [path stroke];
	}
}
- (void)mouseDown:(NSEvent *)e { drag = [self convertPoint:[e locationInWindow] fromView:nil]; }
- (void)mouseDragged:(NSEvent *)e { NSPoint p = [self convertPoint:[e locationInWindow] fromView:nil]; _cx -= (p.x - drag.x) / _scale; _cy -= (p.y - drag.y) / _scale; drag = p; [self setNeedsDisplay:YES]; }
- (void)scrollWheel:(NSEvent *)e { _cx -= [e scrollingDeltaX] / _scale; _cy += [e scrollingDeltaY] / _scale; [self setNeedsDisplay:YES]; }
- (void)magnifyWithEvent:(NSEvent *)e { _scale = MIN(MAX(_scale * (1 + [e magnification]), 1), 5000); [self setNeedsDisplay:YES]; }
- (void)zoomBy:(double)f { _scale = MIN(MAX(_scale * f, 1), 5000); [self setNeedsDisplay:YES]; }
@end

/* ------------------------------------------------------------------ the document window */
@interface GXWindow : NSWindowController <NSTextFieldDelegate>
@property (nonatomic, strong) GXGraphView *graph; @property (nonatomic, strong) NSTextField *field;
@end
@implementation GXWindow
- (instancetype)initWithIndex:(int)idx
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 640, 480) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:idx > 1 ? [NSString stringWithFormat:@"Untitled %d", idx] : @"Untitled"]; [w setReleasedWhenClosed:NO]; [w setMinSize:NSMakeSize(320, 240)];
	NSView *c = [w contentView]; NSRect b = [c bounds];
	_graph = [[GXGraphView alloc] initWithFrame:NSMakeRect(0, 0, b.size.width, b.size.height - 36)]; [_graph setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [c addSubview:_graph];
	_field = [[NSTextField alloc] initWithFrame:NSMakeRect(8, b.size.height - 30, b.size.width - 16, 24)]; [_field setAutoresizingMask:NSViewWidthSizable | NSViewMinYMargin];
	[_field setStringValue:@"y=x^2"]; [_field setPlaceholderString:@"y = f(x)"]; [_field setDelegate:self]; [c addSubview:_field];
	static int off; [w cascadeTopLeftFromPoint:NSMakePoint(120 + off * 22, 700 - off * 22)]; off = (off + 1) % 8; return self;
}
- (void)controlTextDidChange:(NSNotification *)n { [_graph setEquations:[NSMutableArray arrayWithObject:[_field stringValue]]]; [_graph setNeedsDisplay:YES]; }
@end

/* ------------------------------------------------------------------ application */
@interface GXApp : NSObject <NSApplicationDelegate>
@end
@implementation GXApp
{ NSMutableArray<GXWindow *> *wins; int count; }
- (GXWindow *)front { NSWindow *k = [NSApp keyWindow]; for (GXWindow *w in wins) if ([w window] == k) return w; return nil; }
- (void)newDocument:(id)s { if (!wins) wins = [NSMutableArray array]; GXWindow *w = [[GXWindow alloc] initWithIndex:++count]; [wins addObject:w]; [w showWindow:nil]; }
- (void)zoomIn:(id)s { [[self front].graph zoomBy:1.25]; }
- (void)zoomOut:(id)s { [[self front].graph zoomBy:0.8]; }
- (void)showHelp:(id)s { [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"https://support.apple.com/guide/grapher/welcome/mac"]]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n { [self newDocument:nil]; [NSApp activateIgnoringOtherApps:YES]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (BOOL)validateMenuItem:(NSMenuItem *)mi
{
	SEL a = [mi action]; if (a == @selector(newDocument:) || a == @selector(showHelp:)) return YES;
	if (a == @selector(zoomIn:) || a == @selector(zoomOut:)) return [self front] != nil;
	return [mi target] != self;
}
@end

static NSMenuItem *M(NSMenu *m, NSString *t, SEL s, NSString *k, NSEventModifierFlags mask, id target)
{
	NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:s keyEquivalent:k ?: @""]; if (mask) [i setKeyEquivalentModifierMask:mask]; [i setTarget:target]; [m addItem:i]; return i;
}
static NSMenu *SUB(NSMenu *m, NSString *t) { NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:t action:nil keyEquivalent:@""]; NSMenu *s = [[NSMenu alloc] initWithTitle:t]; [i setSubmenu:s]; [m addItem:i]; return s; }
static void SEP(NSMenu *m) { [m addItem:[NSMenuItem separatorItem]]; }

int main(int argc, const char **argv)
{
	@autoreleasepool {
		NSApplication *app = [NSApplication sharedApplication]; GXApp *d = [GXApp new]; [app setDelegate:d];
		const NSEventModifierFlags CMD = NSEventModifierFlagCommand, SH = NSEventModifierFlagShift, OPT = NSEventModifierFlagOption;
		NSMenu *bar = [[NSMenu alloc] initWithTitle:@"MainMenu"]; NSMenu *m = SUB(bar, @"Grapher");
		M(m, @"About Grapher", @selector(orderFrontStandardAboutPanel:), nil, 0, nil); SEP(m);
		M(m, @"Preferences…", nil, @",", CMD, nil); SEP(m);
		NSMenu *sv = SUB(m, @"Services"); [app setServicesMenu:sv]; SEP(m);
		M(m, @"Hide Grapher", @selector(hide:), @"h", CMD, nil); M(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT, nil); M(m, @"Show All", @selector(unhideAllApplications:), nil, 0, nil); SEP(m);
		M(m, @"Quit Grapher", @selector(terminate:), @"q", CMD, nil);
		m = SUB(bar, @"File");
		M(m, @"New…", @selector(newDocument:), @"n", CMD, d); M(m, @"Open…", @selector(openDocument:), @"o", CMD, nil); SUB(m, @"Open Recent"); SEP(m);
		M(m, @"Close", @selector(performClose:), @"w", CMD, nil); M(m, @"Save", @selector(saveDocument:), @"s", CMD, nil); M(m, @"Save As…", @selector(saveDocumentAs:), @"S", CMD | SH, nil);
		M(m, @"Save All", @selector(saveAllDocuments:), nil, CMD | OPT, nil); M(m, @"Revert to Saved", @selector(revertDocumentToSaved:), nil, 0, nil); SEP(m);
		M(m, @"Export…", nil, nil, CMD, nil); SEP(m); M(m, @"Print…", @selector(print:), @"p", CMD, nil);
		m = SUB(bar, @"Edit");
		M(m, @"Undo", @selector(undo:), @"z", CMD, nil); M(m, @"Redo", @selector(redo:), @"Z", CMD | SH, nil); SEP(m);
		M(m, @"Cut", @selector(cut:), @"x", CMD, nil); M(m, @"Copy", @selector(copy:), @"c", CMD, nil);
		NSMenu *ca = SUB(m, @"Copy As"); M(ca, @"TIFF", nil, nil, 0, nil); M(ca, @"PDF", nil, nil, 0, nil); M(ca, @"EPS", nil, nil, 0, nil);
		M(m, @"Paste", @selector(paste:), @"v", CMD, nil); M(m, @"Paste and Match Style", @selector(pasteAsPlainText:), @"V", CMD | OPT | SH, nil); SEP(m);
		M(m, @"Duplicate", @selector(duplicate:), @"d", CMD, nil); SEP(m); M(m, @"Select All", @selector(selectAll:), @"a", CMD, nil);
		m = SUB(bar, @"Format");
		NSMenu *fo = SUB(m, @"Font"); M(fo, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", CMD, nil); M(fo, @"Bold", nil, @"b", CMD, nil); M(fo, @"Italic", nil, @"i", CMD, nil); M(fo, @"Underline", @selector(underline:), @"u", CMD, nil); SEP(fo);
		NSMenu *k = SUB(fo, @"Kern"); for (NSString *t in @[@"Use Default", @"Use None", @"Tighten", @"Loosen"]) M(k, t, nil, nil, 0, nil);
		NSMenu *li = SUB(fo, @"Ligature"); for (NSString *t in @[@"Use Default", @"Use None", @"Use All"]) M(li, t, nil, nil, 0, nil);
		NSMenu *bl = SUB(fo, @"Baseline"); M(bl, @"Use Default", nil, @"d", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Superscript", nil, @"e", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Subscript", nil, @"s", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Raise", nil, @"+", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Lower", nil, @"-", CMD | OPT | NSEventModifierFlagControl, nil);
		SEP(fo); M(fo, @"Copy Font", @selector(copyFont:), @"C", CMD | OPT, nil); M(fo, @"Paste Font", @selector(pasteFont:), @"V", CMD | OPT, nil);
		NSMenu *tx = SUB(m, @"Text"); M(tx, @"Align Left", @selector(alignLeft:), @"{", CMD, nil); M(tx, @"Center", @selector(alignCenter:), @"|", CMD, nil); M(tx, @"Justify", @selector(alignJustified:), nil, 0, nil); M(tx, @"Align Right", @selector(alignRight:), @"}", CMD, nil);
		SUB(bar, @"Examples");
		m = SUB(bar, @"Window"); [app setWindowsMenu:m];
		M(m, @"Minimize", @selector(performMiniaturize:), @"m", CMD, nil); M(m, @"Zoom", @selector(performZoom:), nil, 0, nil); SEP(m);
		M(m, @"Zoom In", @selector(zoomIn:), @"+", CMD, d); M(m, @"Zoom Out", @selector(zoomOut:), @"-", CMD, d); SEP(m);
		M(m, @"Bring All to Front", @selector(arrangeInFront:), nil, 0, nil);
		m = SUB(bar, @"Help"); [app setHelpMenu:m]; M(m, @"Grapher Help", @selector(showHelp:), @"?", CMD, d);
		[app setMainMenu:bar]; [app run];
	}
	return 0;
}
