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
@property (nonatomic) double cx, cy, scale; @property (nonatomic) int style;   /* 0 Default 1 Margins 2 Classic 3 Polar 4 Lin-Log 5 Log-Log 6 White */       /* the centre of the view in graph units, and points per unit */
@end
@implementation GXGraphView
{ NSPoint drag; }
- (instancetype)initWithFrame:(NSRect)f { self = [super initWithFrame:f]; _equations = [NSMutableArray arrayWithObject:@"y=x^2"]; _scale = 40; return self; }
- (BOOL)isFlipped { return NO; }
- (BOOL)acceptsFirstResponder { return YES; }
- (NSPoint)toView:(double)x y:(double)y { NSRect b = [self bounds]; return NSMakePoint(b.size.width / 2 + (x - _cx) * _scale, b.size.height / 2 + (y - _cy) * _scale); }
+ (NSColor *)curveColor:(NSUInteger)i { NSArray *c = @[[NSColor systemBlueColor], [NSColor systemRedColor], [NSColor systemGreenColor], [NSColor systemOrangeColor], [NSColor systemPurpleColor]]; return c[i % [c count]]; }
static double Step(double span) { double raw = span / 8, p = pow(10, floor(log10(raw))), m = raw / p; return (m < 1.5 ? 1 : m < 3.5 ? 2 : m < 7.5 ? 5 : 10) * p; }
- (BOOL)logX { return _style == 5; }
- (BOOL)logY { return _style == 4 || _style == 5; }
- (double)tx:(double)x { return [self logX] ? (x > 0 ? log10(x) : NAN) : x; }
- (double)ty:(double)y { return [self logY] ? (y > 0 ? log10(y) : NAN) : y; }
- (double)ux:(double)u { return [self logX] ? pow(10, u) : u; }
- (void)label:(NSString *)t at:(NSPoint)p { [t drawAtPoint:p withAttributes:@{NSFontAttributeName: [NSFont systemFontOfSize:10], NSForegroundColorAttributeName: [NSColor secondaryLabelColor]}]; }
- (void)drawRect:(NSRect)dirty
{
	NSRect b = [self bounds]; NSRectClip(b); [[NSColor textBackgroundColor] setFill]; NSRectFill(b);
	double x0 = _cx - b.size.width / 2 / _scale, x1 = _cx + b.size.width / 2 / _scale, y0 = _cy - b.size.height / 2 / _scale, y1 = _cy + b.size.height / 2 / _scale;
	NSPoint o = [self toView:0 y:0]; BOOL logx = [self logX], logy = [self logY];
	if (_style != 6) {
		double stx = logx ? 1 : Step(x1 - x0), sty = logy ? 1 : Step(y1 - y0); if (!logx && !logy) sty = stx; if (_style == 3) { stx = sty = Step(MAX(x1 - x0, y1 - y0)); }
		[[NSColor colorWithWhite:0.5 alpha:0.2] setFill];
		if (_style == 3) {                                                                  /* polar: circles around the origin and rays every 30 degrees */
			double rmax = hypot(MAX(fabs(x0), fabs(x1)), MAX(fabs(y0), fabs(y1)));
			for (double r = stx; r <= rmax; r += stx) { NSBezierPath *c = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(o.x - r * _scale, o.y - r * _scale, 2 * r * _scale, 2 * r * _scale)]; [[NSColor colorWithWhite:0.5 alpha:0.3] setStroke]; [c stroke]; if (r < x1) [self label:[NSString stringWithFormat:@"%g", r] at:NSMakePoint(o.x + r * _scale + 2, o.y - 12)]; }
			for (int k = 0; k < 12; k++) { NSBezierPath *l = [NSBezierPath bezierPath]; [l moveToPoint:o]; [l lineToPoint:NSMakePoint(o.x + rmax * _scale * cos(k * M_PI / 6), o.y + rmax * _scale * sin(k * M_PI / 6))]; [[NSColor colorWithWhite:0.5 alpha:0.3] setStroke]; [l stroke]; }
		} else if (_style != 2) {
			for (double u = ceil(x0 / stx) * stx; u <= x1; u += stx) { NSPoint p = [self toView:u y:0]; NSRectFill(NSMakeRect(floor(p.x), 0, 1, b.size.height)); }
			for (double v = ceil(y0 / sty) * sty; v <= y1; v += sty) { NSPoint p = [self toView:0 y:v]; NSRectFill(NSMakeRect(0, floor(p.y), b.size.width, 1)); }
			if (logx) for (int d = (int)floor(x0); d <= (int)ceil(x1); d++) for (int m = 2; m < 10; m++) { NSPoint p = [self toView:d + log10(m) y:0]; NSRectFill(NSMakeRect(floor(p.x), 0, 1, b.size.height)); }
			if (logy) for (int d = (int)floor(y0); d <= (int)ceil(y1); d++) for (int m = 2; m < 10; m++) { NSPoint p = [self toView:0 y:d + log10(m)]; NSRectFill(NSMakeRect(0, floor(p.y), b.size.width, 1)); }
		}
		BOOL margins = _style == 1; double lyx = margins ? 4 : MIN(MAX(o.y - 14, 4), b.size.height - 16), lxy = margins ? 4 : MIN(MAX(o.x + 4, 4), b.size.width - 40);
		if (_style != 3) for (double u = ceil(x0 / stx) * stx; u <= x1; u += stx) { if (!logx && fabs(u) < stx / 2) continue; NSPoint p = [self toView:u y:0]; double val = logx ? pow(10, u) : round(u / stx * 1e6) / 1e6 * stx; [self label:[NSString stringWithFormat:@"%g", val] at:NSMakePoint(p.x + 3, lyx)]; }
		if (_style != 3) for (double v = ceil(y0 / sty) * sty; v <= y1; v += sty) { if (!logy && fabs(v) < sty / 2) continue; NSPoint p = [self toView:0 y:v]; double val = logy ? pow(10, v) : round(v / sty * 1e6) / 1e6 * sty; [self label:[NSString stringWithFormat:@"%g", val] at:NSMakePoint(lxy, p.y + 2)]; }
		[[NSColor labelColor] setFill];
		if (margins) { NSRectFill(NSMakeRect(0, 0, b.size.width, 1)); NSRectFill(NSMakeRect(0, 0, 1, b.size.height)); }
		else { NSRectFill(NSMakeRect(0, floor(o.y), b.size.width, 1)); NSRectFill(NSMakeRect(floor(o.x), 0, 1, b.size.height)); }
	}
	GXParser *ps = [GXParser new];
	for (NSUInteger i = 0; i < [_equations count]; i++) {
		NSString *e = _equations[i]; NSRange eq = [e rangeOfString:@"="]; NSString *rhs = eq.location == NSNotFound ? e : [e substringFromIndex:eq.location + 1];
		GXNode *n = [ps parse:rhs]; if (!n) continue;
		NSBezierPath *path = [NSBezierPath bezierPath]; [path setLineWidth:2]; BOOL pen = NO; double prev = NAN;
		for (double px = 0; px <= b.size.width; px += 1) {
			double u = _cx + (px - b.size.width / 2) / _scale, x = [self ux:u], y = [n eval:x], v = [self ty:y];
			if (!isfinite(v) || fabs(v) > 1e6 || (pen && isfinite(prev) && fabs(v - prev) * _scale > b.size.height * 2)) { pen = NO; prev = NAN; continue; }
			NSPoint p = [self toView:u y:v]; if (!pen) { [path moveToPoint:p]; pen = YES; } else [path lineToPoint:p]; prev = v;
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

/* ------------------------------------------------------------------ the New Graph window (File > New..., and at launch) */
static NSString *const kTemplates2D[] = { @"Default", @"Margins", @"Classic", @"Polar", @"Lin-Log", @"Log-Log", @"White" };   /* "Polar Log" of the original is not offered: its grid is not written */
static const int kStyleOf[] = { 0, 1, 2, 3, 4, 5, 6 };
@interface GXChooser : NSObject <NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic) int result;     /* the style, or -1 when cancelled */
- (int)run;
@end
@implementation GXChooser
{ NSWindow *win; NSTableView *tv; GXGraphView *preview; NSSegmentedControl *tabs; }
- (int)run
{
	win = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 472, 323) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO]; [win setTitle:@"New Graph"]; NSView *c = [win contentView];
	tabs = [NSSegmentedControl segmentedControlWithLabels:@[@"2D Graph", @"3D Graph"] trackingMode:NSSegmentSwitchTrackingSelectOne target:self action:@selector(tabChanged:)]; [tabs setSelectedSegment:0]; [tabs setFrame:NSMakeRect(236 - 84, 282, 168, 24)]; [c addSubview:tabs];
	NSBox *box = [[NSBox alloc] initWithFrame:NSMakeRect(20, 52, 432, 222)]; [box setTitlePosition:NSNoTitle]; [c addSubview:box];
	NSScrollView *sc = [[NSScrollView alloc] initWithFrame:NSMakeRect(44, 64, 152, 193)]; [sc setBorderType:NSBezelBorder]; tv = [[NSTableView alloc] initWithFrame:[sc bounds]];
	NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"n"]; [col setWidth:150]; [col setEditable:NO]; [tv addTableColumn:col]; [tv setHeaderView:nil]; [tv setRowHeight:19]; [tv setDataSource:self]; [tv setDelegate:self]; [sc setDocumentView:tv]; [c addSubview:sc];
	preview = [[GXGraphView alloc] initWithFrame:NSMakeRect(204, 64, 232, 193)]; [preview setEquations:[NSMutableArray array]]; [preview setScale:32]; [c addSubview:preview];
	NSButton *cancel = [NSButton buttonWithTitle:@"Cancel" target:self action:@selector(cancel:)]; [cancel setFrame:NSMakeRect(290, 12, 80, 28)]; [cancel setKeyEquivalent:@"\033"]; [c addSubview:cancel];
	NSButton *ok = [NSButton buttonWithTitle:@"Choose" target:self action:@selector(choose:)]; [ok setFrame:NSMakeRect(376, 12, 80, 28)]; [ok setKeyEquivalent:@"\r"]; [c addSubview:ok];
	[tv selectRowIndexes:[NSIndexSet indexSetWithIndex:0] byExtendingSelection:NO]; [self tableViewSelectionDidChange:nil];
	[win center]; _result = -1; [NSApp runModalForWindow:win]; [win orderOut:nil]; return _result;
}
- (NSInteger)numberOfRowsInTableView:(NSTableView *)t { return [tabs selectedSegment] == 0 ? 7 : 0; }
- (id)tableView:(NSTableView *)t objectValueForTableColumn:(NSTableColumn *)c row:(NSInteger)r { return kTemplates2D[r]; }
- (void)tableViewSelectionDidChange:(NSNotification *)n { NSInteger r = [tv selectedRow]; if (r >= 0) [preview setStyle:kStyleOf[r]]; [preview setNeedsDisplay:YES]; }
- (void)tabChanged:(id)s { [tv reloadData]; [preview setHidden:[tabs selectedSegment] != 0]; }
- (void)choose:(id)s { NSInteger r = [tv selectedRow]; if (r < 0 || [tabs selectedSegment] != 0) { NSBeep(); return; } _result = kStyleOf[r]; [NSApp stopModal]; }
- (void)cancel:(id)s { _result = -1; [NSApp stopModal]; }
@end

/* ------------------------------------------------------------------ the document window */
@interface GXWindow : NSWindowController <NSTextFieldDelegate>
@property (nonatomic, strong) GXGraphView *graph; @property (nonatomic, strong) NSTextField *field;
@end
@implementation GXWindow
- (instancetype)initWithIndex:(int)idx style:(int)style
{
	NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 640, 480) styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
	self = [super initWithWindow:w]; [w setTitle:idx > 1 ? [NSString stringWithFormat:@"Untitled %d", idx] : @"Untitled"]; [w setReleasedWhenClosed:NO]; [w setMinSize:NSMakeSize(320, 240)];
	NSView *c = [w contentView]; NSRect b = [c bounds];
	_graph = [[GXGraphView alloc] initWithFrame:NSMakeRect(0, 0, b.size.width, b.size.height - 36)]; [_graph setStyle:style]; if (style == 4 || style == 5) { [_graph setScale:80]; [_graph setCx:style == 5 ? 1 : 0]; [_graph setCy:1]; } [_graph setAutoresizingMask:NSViewWidthSizable | NSViewHeightSizable]; [c addSubview:_graph];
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
{ NSMutableArray<GXWindow *> *wins; int count; NSMenuItem *formatItem; }
- (GXWindow *)front { NSWindow *k = [NSApp keyWindow]; for (GXWindow *w in wins) if ([w window] == k) return w; return nil; }
- (void)newDocument:(id)s
{
	if (!wins) wins = [NSMutableArray array]; int st = [[GXChooser new] run]; if (st < 0) return;
	GXWindow *w = [[GXWindow alloc] initWithIndex:++count style:st]; [wins addObject:w]; [w showWindow:nil];
}
- (void)windowFocus:(NSNotification *)n { [self updateFormat]; }
- (void)updateFormat   /* the Format menu is in the menu bar only while a graph window is the key window, as in the original */
{
	NSMenu *bar = [NSApp mainMenu]; BOOL doc = [self front] != nil; NSMenuItem *f = formatItem; if (!f) return;
	if (doc && [bar indexOfItem:f] < 0) [bar insertItem:f atIndex:3]; else if (!doc && [bar indexOfItem:f] >= 0) [bar removeItem:f];
}
- (void)setFormatItem:(NSMenuItem *)i { formatItem = i; }
- (void)showHelp:(id)s { [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"https://support.apple.com/guide/grapher/welcome/mac"]]; }
- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	[[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(windowFocus:) name:NSWindowDidBecomeKeyNotification object:nil]; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(windowFocus:) name:NSWindowDidResignKeyNotification object:nil];
	[NSApp activateIgnoringOtherApps:YES]; [self updateFormat]; [self newDocument:nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return NO; }
/* the New Graph chooser is opened by applicationDidFinishLaunching; without this AppKit also tries an untitled NSDocument (the Info.plist has a document type, no document class) and runs the alert "No document could be created." (seen on the build made on FreeBSD, pearOS ISO 39) */
- (BOOL)applicationShouldOpenUntitledFile:(NSApplication *)a { return NO; }
- (BOOL)validateMenuItem:(NSMenuItem *)mi
{
	SEL a = [mi action]; if (a == @selector(newDocument:) || a == @selector(showHelp:)) return YES;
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
		NSApplication *app = [NSApplication sharedApplication]; [NSWindow setAllowsAutomaticWindowTabbing:NO]; GXApp *d = [GXApp new]; [app setDelegate:d];
		const NSEventModifierFlags CMD = NSEventModifierFlagCommand, SH = NSEventModifierFlagShift, OPT = NSEventModifierFlagOption;
		NSMenu *bar = [[NSMenu alloc] initWithTitle:@"MainMenu"]; NSMenu *m = SUB(bar, @"Grapher");
		M(m, @"About Grapher", @selector(orderFrontStandardAboutPanel:), nil, 0, nil); SEP(m);
		M(m, @"Settings…", nil, @",", CMD, nil); SEP(m);
		NSMenu *sv = SUB(m, @"Services"); [app setServicesMenu:sv]; SEP(m);
		M(m, @"Hide Grapher", @selector(hide:), @"h", CMD, nil); M(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT, nil); M(m, @"Show All", @selector(unhideAllApplications:), nil, 0, nil); SEP(m);
		M(m, @"Quit Grapher", @selector(terminate:), @"q", CMD, nil);
		m = SUB(bar, @"File");
		M(m, @"New…", @selector(newDocument:), @"n", CMD, d); M(m, @"Open…", @selector(openDocument:), @"o", CMD, nil); { NSMenu *rc = SUB(m, @"Open Recent"); M(rc, @"Clear Menu", NULL, nil, 0, nil); } SEP(m);
		M(m, @"Close", @selector(performClose:), @"w", CMD, nil); M(m, @"Save", @selector(saveDocument:), @"s", CMD, nil); M(m, @"Save As…", @selector(saveDocumentAs:), @"S", CMD | SH, nil);
		M(m, @"Save All", @selector(saveAllDocuments:), nil, CMD | OPT, nil); M(m, @"Revert to Saved", @selector(revertDocumentToSaved:), nil, 0, nil); SEP(m);
		M(m, @"Export…", nil, nil, CMD, nil); SEP(m); M(m, @"Print…", @selector(print:), @"p", CMD, nil);
		m = SUB(bar, @"Edit");
		M(m, @"Undo", @selector(undo:), @"z", CMD, nil); M(m, @"Redo", @selector(redo:), @"Z", CMD | SH, nil); SEP(m);
		M(m, @"Cut", @selector(cut:), @"x", CMD, nil); M(m, @"Copy", @selector(copy:), @"c", CMD, nil);
		NSMenu *ca = SUB(m, @"Copy As"); M(ca, @"TIFF", nil, nil, 0, nil); M(ca, @"PDF", nil, nil, 0, nil); M(ca, @"EPS", nil, nil, 0, nil);
		M(m, @"Paste", @selector(paste:), @"v", CMD, nil); M(m, @"Paste and Match Style", @selector(pasteAsPlainText:), @"V", CMD | OPT | SH, nil); SEP(m);
		M(m, @"Duplicate", @selector(duplicate:), @"d", CMD, nil); SEP(m); M(m, @"Select All", @selector(selectAll:), @"a", CMD, nil);
		m = SUB(bar, @"Format"); NSMenuItem *fmtItem = [bar itemWithTitle:@"Format"];
		NSMenu *fo = SUB(m, @"Font"); M(fo, @"Show Fonts", @selector(orderFrontFontPanel:), @"t", CMD, nil); M(fo, @"Bold", nil, @"b", CMD, nil); M(fo, @"Italic", nil, @"i", CMD, nil); M(fo, @"Underline", @selector(underline:), @"u", CMD, nil); SEP(fo);
		NSMenu *k = SUB(fo, @"Kern"); for (NSString *t in @[@"Use Default", @"Use None", @"Tighten", @"Loosen"]) M(k, t, nil, nil, 0, nil);
		NSMenu *li = SUB(fo, @"Ligature"); for (NSString *t in @[@"Use Default", @"Use None", @"Use All"]) M(li, t, nil, nil, 0, nil);
		NSMenu *bl = SUB(fo, @"Baseline"); M(bl, @"Use Default", nil, @"d", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Superscript", nil, @"e", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Subscript", nil, @"s", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Raise", nil, @"+", CMD | OPT | NSEventModifierFlagControl, nil); M(bl, @"Lower", nil, @"-", CMD | OPT | NSEventModifierFlagControl, nil);
		SEP(fo); M(fo, @"Copy Font", @selector(copyFont:), @"C", CMD | OPT, nil); M(fo, @"Paste Font", @selector(pasteFont:), @"V", CMD | OPT, nil);
		NSMenu *tx = SUB(m, @"Text"); M(tx, @"Align Left", @selector(alignLeft:), @"{", CMD, nil); M(tx, @"Center", @selector(alignCenter:), @"|", CMD, nil); M(tx, @"Justify", @selector(alignJustified:), nil, 0, nil); M(tx, @"Align Right", @selector(alignRight:), @"}", CMD, nil);
		SUB(bar, @"Examples");
		m = SUB(bar, @"Window"); [app setWindowsMenu:m];
		M(m, @"Minimize", @selector(performMiniaturize:), @"m", CMD, nil); M(m, @"Zoom", @selector(performZoom:), nil, 0, nil); SEP(m);
		M(m, @"Bring All to Front", @selector(arrangeInFront:), nil, 0, nil);
		m = SUB(bar, @"Help"); [app setHelpMenu:m]; M(m, @"Grapher Help", @selector(showHelp:), @"?", CMD, d);
		[bar removeItem:fmtItem]; [d setFormatItem:fmtItem]; [app setMainMenu:bar]; [app run];
	}
	return 0;
}
