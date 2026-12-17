/* Chess (com.apple.Chess) on the Mac's AppKit: a board window, a game against our own engine (src/engine.c), pieces drawn by us as paths.
 * Menus, window and preference keys follow the original measured on the Mac VM (docs/development/apps/chess.md). */
#import <Cocoa/Cocoa.h>
#include "engine.h"

static const char *kNames[] = {"", "Pawn", "Knight", "Bishop", "Rook", "Queen", "King"};

/* A piece as a filled path inside a unit square: base, body by type, head; own drawing. */
static NSBezierPath *PiecePath(int t, NSRect r) {
	NSBezierPath *p = [NSBezierPath bezierPath]; CGFloat w = r.size.width, x0 = r.origin.x, y0 = r.origin.y;
#define PT(x, y) NSMakePoint(x0 + (x) * w, y0 + (y) * w)
	[p appendBezierPath: [NSBezierPath bezierPathWithRoundedRect: NSMakeRect(x0 + .20 * w, y0 + .10 * w, .60 * w, .09 * w) xRadius: .03 * w yRadius: .03 * w]];
	switch (t) {
	case 1: [p appendBezierPath: [NSBezierPath bezierPathWithOvalInRect: NSMakeRect(x0 + .36 * w, y0 + .52 * w, .28 * w, .28 * w)]];
		[p moveToPoint: PT(.28, .19)]; [p curveToPoint: PT(.42, .55) controlPoint1: PT(.30, .35) controlPoint2: PT(.40, .45)]; [p lineToPoint: PT(.58, .55)]; [p curveToPoint: PT(.72, .19) controlPoint1: PT(.60, .45) controlPoint2: PT(.70, .35)]; [p closePath]; break;
	case 2: [p moveToPoint: PT(.24, .19)]; [p curveToPoint: PT(.46, .62) controlPoint1: PT(.24, .40) controlPoint2: PT(.50, .45)]; [p lineToPoint: PT(.34, .62)]; [p lineToPoint: PT(.26, .56)];
		[p lineToPoint: PT(.30, .70)]; [p lineToPoint: PT(.40, .84)]; [p lineToPoint: PT(.50, .80)]; [p lineToPoint: PT(.62, .84)]; [p curveToPoint: PT(.78, .19) controlPoint1: PT(.78, .62) controlPoint2: PT(.78, .40)]; [p closePath]; break;
	case 3: [p moveToPoint: PT(.26, .19)]; [p curveToPoint: PT(.42, .50) controlPoint1: PT(.30, .34) controlPoint2: PT(.40, .42)];
		[p curveToPoint: PT(.50, .86) controlPoint1: PT(.30, .58) controlPoint2: PT(.38, .74)]; [p curveToPoint: PT(.58, .50) controlPoint1: PT(.62, .74) controlPoint2: PT(.70, .58)]; [p curveToPoint: PT(.74, .19) controlPoint1: PT(.60, .42) controlPoint2: PT(.70, .34)]; [p closePath]; break;
	case 4: [p appendBezierPath: [NSBezierPath bezierPathWithRect: NSMakeRect(x0 + .30 * w, y0 + .19 * w, .40 * w, .42 * w)]];
		for (int i = 0; i < 3; i++) [p appendBezierPath: [NSBezierPath bezierPathWithRect: NSMakeRect(x0 + (.26 + .16 * i) * w, y0 + .61 * w, .12 * w, .20 * w)]];
		[p appendBezierPath: [NSBezierPath bezierPathWithRect: NSMakeRect(x0 + .26 * w, y0 + .61 * w, .48 * w, .08 * w)]]; break;
	case 5: [p moveToPoint: PT(.24, .19)]; [p lineToPoint: PT(.18, .70)]; [p lineToPoint: PT(.34, .50)]; [p lineToPoint: PT(.50, .78)]; [p lineToPoint: PT(.66, .50)]; [p lineToPoint: PT(.82, .70)]; [p lineToPoint: PT(.76, .19)]; [p closePath];
		for (int i = 0; i < 5; i++) [p appendBezierPath: [NSBezierPath bezierPathWithOvalInRect: NSMakeRect(x0 + (.12 + .19 * i) * w, y0 + (i % 2 ? .80 : .68) * w, .10 * w, .10 * w)]]; break;
	case 6: [p moveToPoint: PT(.24, .19)]; [p curveToPoint: PT(.30, .52) controlPoint1: PT(.24, .34) controlPoint2: PT(.26, .44)]; [p lineToPoint: PT(.70, .52)]; [p curveToPoint: PT(.76, .19) controlPoint1: PT(.74, .44) controlPoint2: PT(.76, .34)]; [p closePath];
		[p appendBezierPath: [NSBezierPath bezierPathWithRoundedRect: NSMakeRect(x0 + .44 * w, y0 + .52 * w, .12 * w, .34 * w) xRadius: .02 * w yRadius: .02 * w]];
		[p appendBezierPath: [NSBezierPath bezierPathWithRect: NSMakeRect(x0 + .34 * w, y0 + .68 * w, .32 * w, .09 * w)]]; break;
	}
	p.windingRule = NSWindingRuleNonZero; return p;
}

@interface BoardView : NSView
@property (assign) Position pos;
@property (assign) int sel, dragFrom, humanSide;                 /* selected square, -1 none; human plays this side (1 white, -1 black) */
@property (assign) Move last; @property (assign) BOOL hasLast, reversed, showLast, showCoords;
@property (assign) NSPoint dragPt;
@property (copy) void (^onMove)(Move);
@property (strong) NSMutableArray<NSNumber *> *targets;
@end
@implementation BoardView

- (CGFloat)cell { CGFloat m = MIN(self.bounds.size.width, self.bounds.size.height); return floor(m / 8.8); }
- (NSRect)boardRect { CGFloat c = self.cell, s = c * 8; return NSMakeRect(floor((self.bounds.size.width - s) / 2), floor((self.bounds.size.height - s) / 2), s, s); }
- (NSRect)rectForSquare: (int)sq { NSRect b = self.boardRect; CGFloat c = self.cell; int f = sq & 7, r = sq >> 3; if (self.reversed) { f = 7 - f; r = 7 - r; } return NSMakeRect(b.origin.x + f * c, b.origin.y + r * c, c, c); }
- (int)squareAt: (NSPoint)p { NSRect b = self.boardRect; CGFloat c = self.cell; int f = (int)floor((p.x - b.origin.x) / c), r = (int)floor((p.y - b.origin.y) / c); if (f < 0 || f > 7 || r < 0 || r > 7) return -1; if (self.reversed) { f = 7 - f; r = 7 - r; } return r * 8 + f; }
- (void)drawRect: (NSRect)dirty {
	NSRect b = self.boardRect; CGFloat c = self.cell;
	[[NSColor colorWithCalibratedRed: .30 green: .20 blue: .12 alpha: 1] setFill]; NSRectFill(NSInsetRect(b, -c * .18, -c * .18));      /* frame */
	for (int sq = 0; sq < 64; sq++) {
		NSRect r = [self rectForSquare: sq]; BOOL dark = ((sq & 7) + (sq >> 3)) % 2 == 0;
		[(dark ? [NSColor colorWithCalibratedRed: .55 green: .38 blue: .24 alpha: 1] : [NSColor colorWithCalibratedRed: .90 green: .80 blue: .62 alpha: 1]) setFill]; NSRectFill(r);
		if (self.showLast && self.hasLast && (sq == self.last.from || sq == self.last.to)) { [[NSColor colorWithCalibratedRed: 1 green: .9 blue: .2 alpha: .35] setFill]; NSRectFillUsingOperation(r, NSCompositingOperationSourceOver); }
		if (sq == self.sel) { [[NSColor colorWithCalibratedRed: .2 green: .6 blue: 1 alpha: .5] setFill]; NSRectFillUsingOperation(r, NSCompositingOperationSourceOver); }
	}
	if (self.showCoords) { NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: c * .16], NSForegroundColorAttributeName: [NSColor colorWithCalibratedWhite: .92 alpha: 1] };
		for (int i = 0; i < 8; i++) { int f = self.reversed ? 7 - i : i; NSString *l = [NSString stringWithFormat: @"%c", 'a' + f]; [l drawAtPoint: NSMakePoint(b.origin.x + i * c + c * .42, b.origin.y - c * .17) withAttributes: a];
			NSString *n = [NSString stringWithFormat: @"%d", (self.reversed ? 7 - i : i) + 1]; [n drawAtPoint: NSMakePoint(b.origin.x - c * .14, b.origin.y + i * c + c * .38) withAttributes: a]; } }
	for (NSNumber *t in self.targets) { NSRect r = [self rectForSquare: t.intValue]; [[NSColor colorWithCalibratedWhite: 0 alpha: .25] setFill]; [[NSBezierPath bezierPathWithOvalInRect: NSInsetRect(r, c * .38, c * .38)] fill]; }
	Position p = self.pos;
	for (int sq = 0; sq < 64; sq++) { int v = p.sq[sq]; if (!v || (self.dragFrom == sq)) continue; [self drawPiece: v in: NSInsetRect([self rectForSquare: sq], c * .04, c * .04)]; }
	if (self.dragFrom >= 0) [self drawPiece: p.sq[self.dragFrom] in: NSMakeRect(self.dragPt.x - c / 2, self.dragPt.y - c / 2, c, c)];
}
- (void)drawPiece: (int)v in: (NSRect)r {
	NSBezierPath *path = PiecePath(abs(v), r);
	[NSGraphicsContext saveGraphicsState]; NSShadow *sh = [NSShadow new]; sh.shadowColor = [NSColor colorWithCalibratedWhite: 0 alpha: .45]; sh.shadowOffset = NSMakeSize(0, -r.size.width * .03); sh.shadowBlurRadius = r.size.width * .05; [sh set];
	[(v > 0 ? [NSColor colorWithCalibratedWhite: .97 alpha: 1] : [NSColor colorWithCalibratedWhite: .16 alpha: 1]) setFill]; [path fill]; [NSGraphicsContext restoreGraphicsState];
	[(v > 0 ? [NSColor colorWithCalibratedWhite: .25 alpha: 1] : [NSColor colorWithCalibratedWhite: .75 alpha: 1]) setStroke]; path.lineWidth = MAX(1, r.size.width * .018); [path stroke];
}
- (void)mouseDown: (NSEvent *)e {
	NSPoint pt = [self convertPoint: e.locationInWindow fromView: nil]; int sq = [self squareAt: pt]; if (sq < 0) { self.sel = -1; self.targets = nil; [self setNeedsDisplay: YES]; return; }
	Position p = self.pos; Move l[256]; int n = pos_gen_legal(&p, l);
	if (self.sel >= 0 && self.sel != sq) for (int i = 0; i < n; i++) if (l[i].from == self.sel && l[i].to == sq) { [self commit: l[i]]; return; }
	int v = p.sq[sq];
	if (v && (v > 0) == (p.side > 0) && p.side == self.humanSide) { self.sel = sq; self.dragFrom = sq; self.dragPt = pt; self.targets = [NSMutableArray array]; for (int i = 0; i < n; i++) if (l[i].from == sq) [self.targets addObject: @(l[i].to)]; }
	else { self.sel = -1; self.targets = nil; }
	[self setNeedsDisplay: YES];
}
- (void)mouseDragged: (NSEvent *)e { if (self.dragFrom >= 0) { self.dragPt = [self convertPoint: e.locationInWindow fromView: nil]; [self setNeedsDisplay: YES]; } }
- (void)mouseUp: (NSEvent *)e {
	if (self.dragFrom < 0) return; int from = self.dragFrom; self.dragFrom = -1; int sq = [self squareAt: [self convertPoint: e.locationInWindow fromView: nil]];
	if (sq >= 0 && sq != from) { Position p = self.pos; Move l[256]; int n = pos_gen_legal(&p, l); for (int i = 0; i < n; i++) if (l[i].from == from && l[i].to == sq) { [self commit: l[i]]; return; } self.sel = -1; self.targets = nil; }
	[self setNeedsDisplay: YES];
}
- (void)commit: (Move)m { self.sel = -1; self.dragFrom = -1; self.targets = nil; [self setNeedsDisplay: YES]; if (self.onMove) self.onMove(m); }
@end

/* The game: position history (to take moves back), SAN list, who plays what; saved as a property list. */
@interface ChessApp : NSObject <NSApplicationDelegate, NSWindowDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (strong) NSWindow *win; @property (strong) BoardView *board; @property (strong) NSTextField *status;
@property (strong) NSMutableArray<NSData *> *hist; @property (strong) NSMutableArray<NSString *> *sans; @property (strong) NSMutableArray<NSData *> *moves;
@property (assign) int humanSide, level; @property (assign) BOOL thinking, twoPlayers;
@property (copy) NSString *path; @property (strong) NSWindow *prefs; @property (assign) int gameNo;
@end
@implementation ChessApp
static Position PosOf(NSData *d) { Position p; [d getBytes: &p length: sizeof p]; return p; }
static NSData *DataOf(Position p) { return [NSData dataWithBytes: &p length: sizeof p]; }
- (NSUserDefaults *)d { return NSUserDefaults.standardUserDefaults; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	[self buildMenus];
	NSRect f = NSMakeRect(0, 0, 971, 668);
	self.win = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Game 1"; self.win.frameAutosaveName = @"MBCMainWindowFrame"; self.win.delegate = self; self.win.releasedWhenClosed = NO; self.win.restorable = NO; self.win.minSize = NSMakeSize(360, 400); self.win.restorable = NO;
	self.win.backgroundColor = [NSColor colorWithCalibratedWhite: .32 alpha: 1]; self.board = [[BoardView alloc] initWithFrame: [self.win.contentView bounds]]; self.board.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	self.board.showCoords = YES; self.board.showLast = YES; self.board.sel = -1; self.board.dragFrom = -1;
	__weak ChessApp *w = self; self.board.onMove = ^(Move m) { [w play: m byHuman: YES]; };
	[self.win.contentView addSubview: self.board];
	self.status = [NSTextField labelWithString: @""]; self.status.frame = NSMakeRect(0, 4, f.size.width, 18); self.status.alignment = NSTextAlignmentCenter; self.status.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; self.status.textColor = NSColor.secondaryLabelColor; self.status.font = [NSFont systemFontOfSize: 11];
	[self.win.contentView addSubview: self.status];
	self.level = (int)[[self d] integerForKey: @"pearLevel"] ?: 3;
	[self newGameAs: 1]; [self.win center]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
	if (self.path) [self openPath: self.path];
	const char *tm = getenv("CHESS_TEST_MOVES");      /* test hook: moves of the human side, e.g. "e2e4 g1f3" */
	if (tm) for (NSString *m in [@(tm) componentsSeparatedByString: @" "]) { Move mv; Position p = self.cur; if (move_parse(&p, m.UTF8String, &mv)) [self play: mv byHuman: YES]; }
}
- (BOOL)application: (NSApplication *)a openFile: (NSString *)f { if (self.win) [self openPath: f]; else self.path = f; return YES; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (Position)cur { return PosOf(self.hist.lastObject); }
- (void)newGameAs: (int)side {
	Position p; pos_start(&p); self.hist = [NSMutableArray arrayWithObject: DataOf(p)]; self.sans = [NSMutableArray array]; self.moves = [NSMutableArray array];
	self.humanSide = side; self.board.humanSide = self.twoPlayers ? 0 : side; self.board.reversed = side < 0 && !self.twoPlayers; self.board.hasLast = NO; self.path = nil; [self sync];
	if (!self.twoPlayers && side < 0) [self engineMove];
}
- (void)sync {
	Position p = self.cur; self.board.pos = p; if (self.twoPlayers) self.board.humanSide = p.side; [self.board setNeedsDisplay: YES];
	int st = pos_status(&p); NSString *s;
	if (st == 1) s = [NSString stringWithFormat: @"Checkmate. %@ wins.", p.side > 0 ? @"Black" : @"White"]; else if (st == 2) s = @"Stalemate: draw."; else if (st == 3) s = @"Draw by the fifty-move rule."; else if (st == 4) s = @"Draw: not enough material.";
	else s = [NSString stringWithFormat: @"%@ to move%@", p.side > 0 ? @"White" : @"Black", pos_in_check(&p) ? @" (check)" : @""];
	self.status.stringValue = self.thinking ? @"Thinking..." : s; if (!self.path) self.win.title = [NSString stringWithFormat: @"Game 1 | %@ - Computer   (%@ to Move)", NSFullUserName(), p.side > 0 ? @"White" : @"Black"]; self.win.documentEdited = self.moves.count > 0;
}
- (void)play: (Move)m byHuman: (BOOL)h {
	Position p = self.cur; char san[16]; move_san(&p, m, san, 16); pos_make(&p, m);
	[self.hist addObject: DataOf(p)]; [self.sans addObject: @(san)]; [self.moves addObject: [NSData dataWithBytes: &m length: sizeof m]]; self.board.last = m; self.board.hasLast = YES; [self sync];
	if (h && !self.twoPlayers && !pos_status(&p)) [self engineMove];
}
- (void)engineMove {
	Position p = self.cur; if (self.thinking || pos_status(&p)) return; self.thinking = YES; [self sync]; int depth = self.level;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ int sc, found; Move m = engine_best(&p, depth, &sc, &found);
		dispatch_async(dispatch_get_main_queue(), ^{ self.thinking = NO; if (found) [self play: m byHuman: NO]; else [self sync]; }); });
}
- (void)hint: (id)s { Position p = self.cur; if (pos_status(&p) || self.thinking) return; int sc, f; Move m = engine_best(&p, self.level, &sc, &f); if (!f) return; self.board.sel = m.from; self.board.targets = [NSMutableArray arrayWithObject: @(m.to)]; [self.board setNeedsDisplay: YES]; }
- (void)moveNow: (id)s { [self engineMove]; }
- (void)takeBack: (id)s {
	if (self.thinking || self.hist.count < 2) return; int n = (!self.twoPlayers && self.hist.count > 2 && self.cur.side == self.humanSide) ? 2 : 1;
	for (int i = 0; i < n && self.hist.count > 1; i++) { [self.hist removeLastObject]; [self.sans removeLastObject]; [self.moves removeLastObject]; }
	self.board.hasLast = self.moves.count > 0; if (self.board.hasLast) { Move m; [self.moves.lastObject getBytes: &m length: sizeof m]; self.board.last = m; } [self sync];
}
- (void)newGame: (id)s { self.twoPlayers = NO; [self newGameAs: 1]; }
- (void)newGameBlack: (id)s { self.twoPlayers = NO; [self newGameAs: -1]; }
- (void)newTwoPlayers: (id)s { self.twoPlayers = YES; [self newGameAs: 1]; }
- (void)chooseLevel: (NSMenuItem *)i { self.level = (int)i.tag; [[self d] setInteger: self.level forKey: @"pearLevel"]; }
- (void)toggleLast: (NSMenuItem *)i { self.board.showLast = !self.board.showLast; [self.board setNeedsDisplay: YES]; }
- (void)toggleCoords: (NSMenuItem *)i { self.board.showCoords = !self.board.showCoords; [self.board setNeedsDisplay: YES]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	if (i.action == @selector(chooseLevel:)) i.state = i.tag == self.level; if (i.action == @selector(toggleLast:)) i.state = self.board.showLast; if (i.action == @selector(toggleCoords:)) i.state = self.board.showCoords;
	if (i.action == @selector(takeBack:)) return self.moves.count > 0 && !self.thinking; return YES;
}
/* Game files: a property list with the starting FEN, the moves in coordinate form and who plays. */
- (NSDictionary *)gameDict {
	NSMutableArray *mv = [NSMutableArray array]; for (NSData *d in self.moves) { Move m; [d getBytes: &m length: sizeof m]; [mv addObject: [NSString stringWithFormat: @"%c%c%c%c%@", 'a' + (m.from & 7), '1' + (m.from >> 3), 'a' + (m.to & 7), '1' + (m.to >> 3), m.promo ? @[@"", @"p", @"n", @"b", @"r", @"q"][m.promo] : @""]]; }
	return @{ @"Moves": mv, @"HumanSide": @(self.twoPlayers ? 0 : self.humanSide), @"Level": @(self.level) };
}
- (void)openPath: (NSString *)f {
	NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile: f]; if (![d isKindOfClass: NSDictionary.class]) { NSBeep(); return; }
	int hs = [d[@"HumanSide"] intValue]; self.twoPlayers = hs == 0; [self newGameAs: hs ?: 1]; self.thinking = NO;
	for (NSString *s in d[@"Moves"]) { Move m; Position p = self.cur; if (!move_parse(&p, s.UTF8String, &m)) break; [self play: m byHuman: NO]; }
	self.path = f; self.win.title = f.lastPathComponent.stringByDeletingPathExtension; self.win.representedFilename = f;
}
- (void)open: (id)s { NSOpenPanel *o = [NSOpenPanel openPanel]; o.allowedFileTypes = @[@"game"]; if ([o runModal] == NSModalResponseOK) [self openPath: o.URL.path]; }
- (void)save: (id)s { if (!self.path) [self saveAs: s]; else [[self gameDict] writeToFile: self.path atomically: YES]; }
- (void)saveAs: (id)s { NSSavePanel *o = [NSSavePanel savePanel]; o.allowedFileTypes = @[@"game"]; o.nameFieldStringValue = @"Chess Game.game"; if ([o runModal] == NSModalResponseOK) { self.path = o.URL.path; [[self gameDict] writeToFile: self.path atomically: YES]; self.win.title = o.URL.lastPathComponent.stringByDeletingPathExtension; } }
- (void)copyMoves: (id)s { NSMutableString *t = [NSMutableString string]; for (NSUInteger i = 0; i < self.sans.count; i++) [t appendFormat: @"%@%@ ", i % 2 ? @"" : [NSString stringWithFormat: @"%lu. ", i / 2 + 1], self.sans[i]]; [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString: t forType: NSPasteboardTypeString]; }
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	#define ITEM(menu, title, sel, key, tgt) ({ NSMenuItem *_i = [menu addItemWithTitle: title action: sel keyEquivalent: key]; _i.target = tgt; _i; })
	NSEventModifierFlags cmd = NSEventModifierFlagCommand, opt = NSEventModifierFlagCommand | NSEventModifierFlagOption, sh = NSEventModifierFlagCommand | NSEventModifierFlagShift;
	NSMenu *app = [self sub: @"Chess" of: bar];
	ITEM(app, @"About Chess", @selector(orderFrontStandardAboutPanel:), @"", NSApp); [app addItem: NSMenuItem.separatorItem]; ITEM(app, @"Settings…", @selector(showSettings:), @",", self); [app addItem: NSMenuItem.separatorItem];
	NSMenu *sv = [NSMenu new]; NSMenuItem *si = ITEM(app, @"Services", nil, @"", nil); si.submenu = sv; NSApp.servicesMenu = sv; [app addItem: NSMenuItem.separatorItem];
	ITEM(app, @"Hide Chess", @selector(hide:), @"h", NSApp); ITEM(app, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp).keyEquivalentModifierMask = opt; ITEM(app, @"Show All", @selector(unhideAllApplications:), @"", NSApp);
	[app addItem: NSMenuItem.separatorItem]; ITEM(app, @"Quit Chess", @selector(terminate:), @"q", NSApp);
	NSMenu *g = [self sub: @"Game" of: bar];
	ITEM(g, @"New…", @selector(newGame:), @"n", self); ITEM(g, @"Open…", @selector(open:), @"o", self); NSMenu *rc = [NSMenu new]; ITEM(g, @"Open Recent", nil, @"", nil).submenu = rc; [g addItem: NSMenuItem.separatorItem];
	ITEM(g, @"Close", @selector(performClose:), @"w", nil); ITEM(g, @"Close All", @selector(closeAll:), @"w", self).keyEquivalentModifierMask = opt; ITEM(g, @"Save…", @selector(save:), @"s", self); ITEM(g, @"Save As…", @selector(saveAs:), @"s", self).keyEquivalentModifierMask = sh;
	ITEM(g, @"Duplicate", @selector(duplicateGame:), @"", self); ITEM(g, @"Rename…", @selector(rename:), @"", self); ITEM(g, @"Move To…", @selector(saveAs:), @"", self); [g addItem: NSMenuItem.separatorItem]; ITEM(g, @"Share", @selector(copyMoves:), @"", self);
	NSMenu *e = [self sub: @"Edit" of: bar]; ITEM(e, @"Undo", @selector(undo:), @"z", nil); ITEM(e, @"Redo", @selector(redo:), @"Z", nil); [e addItem: NSMenuItem.separatorItem]; ITEM(e, @"Cut", @selector(cut:), @"x", nil); ITEM(e, @"Copy", @selector(copy:), @"c", nil); ITEM(e, @"Paste", @selector(paste:), @"v", nil); ITEM(e, @"Delete", @selector(delete:), @"", nil); ITEM(e, @"Select All", @selector(selectAll:), @"a", nil);
	NSMenu *m = [self sub: @"Moves" of: bar]; ITEM(m, @"Take Back Move", @selector(takeBack:), @"z", self).keyEquivalentModifierMask = sh; [m addItem: NSMenuItem.separatorItem]; ITEM(m, @"Show Hint", @selector(hint:), @"]", self); ITEM(m, @"Show Last Move", @selector(toggleLast:), @"[", self); [m addItem: NSMenuItem.separatorItem]; ITEM(m, @"Game Log", @selector(copyMoves:), @"l", self); (void)cmd;
	NSMenu *w = [self sub: @"Window" of: bar]; ITEM(w, @"Close", @selector(performClose:), @"w", nil); ITEM(w, @"Minimize", @selector(performMiniaturize:), @"m", nil); ITEM(w, @"Zoom", @selector(performZoom:), @"", nil); [w addItem: NSMenuItem.separatorItem]; ITEM(w, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl; [w addItem: NSMenuItem.separatorItem]; ITEM(w, @"Bring All to Front", @selector(arrangeInFront:), @"", NSApp); NSApp.windowsMenu = w;
	NSMenu *h = [self sub: @"Help" of: bar]; NSApp.helpMenu = h; ITEM(h, @"Chess Help", @selector(showHelp:), @"?", NSApp);
}
- (void)closeAll: (id)s { [NSApp terminate: nil]; }
- (void)duplicateGame: (id)s { [self save: nil]; }
- (void)rename: (id)s { NSBeep(); }
- (void)showSettings: (id)s {
	if (!self.prefs) { NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(353, 400, 705, 307) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"Chess Settings"; w.releasedWhenClosed = NO;
		NSTextField *l = [NSTextField labelWithString: @"Computer skill:"]; l.frame = NSMakeRect(60, 220, 120, 20); [w.contentView addSubview: l];
		NSSlider *sl = [NSSlider sliderWithValue: self.level minValue: 1 maxValue: 5 target: self action: @selector(skill:)]; sl.numberOfTickMarks = 5; sl.allowsTickMarkValuesOnly = YES; sl.frame = NSMakeRect(190, 218, 300, 24); [w.contentView addSubview: sl];
		NSButton *b = [NSButton checkboxWithTitle: @"Show last move" target: self action: @selector(toggleLast:)]; b.state = self.board.showLast; b.frame = NSMakeRect(190, 160, 200, 22); [w.contentView addSubview: b];
		NSButton *c = [NSButton checkboxWithTitle: @"Show coordinates" target: self action: @selector(toggleCoords:)]; c.state = self.board.showCoords; c.frame = NSMakeRect(190, 130, 200, 22); [w.contentView addSubview: c]; self.prefs = w; }
	[self.prefs makeKeyAndOrderFront: nil];
}
- (void)skill: (NSSlider *)s { self.level = (int)s.integerValue; [[self d] setInteger: self.level forKey: @"pearLevel"]; }
- (NSMenu *)sub: (NSString *)t of: (NSMenu *)bar { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
@end

int main(int argc, const char **argv) { @autoreleasepool { NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; ChessApp *d = [ChessApp new]; a.delegate = d; [a run]; } return 0; }
