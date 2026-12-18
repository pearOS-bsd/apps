/* screencaptureui ("Screenshot"): the interface of macOS screenshots as `screencapture -U` and Command-Shift-5 show it, measured on the Mac VM
 * (macOS 26.7.2, 2026-12-18):
 *  - a full-screen overlay (layer 24, owner "Screenshot") that dims the screen by 50 % outside a dashed selection rectangle with eight
 *    handles (default: 960 x 600 centred, three quarters of the screen), or tints the window under the pointer (blue, 24 %);
 *  - the toolbar pill (layer 1499, 550 x 50, left edge at the middle of the display): close, entire screen, window, selection, record
 *    entire screen, window, selection, Options, Capture (Record in the recording modes), tooltips (layer 1000) above the buttons;
 *  - the Options menu: Save to (Desktop, Documents, Clipboard, Mail, Preview, Other Location...), Timer (None, 5, 10 Seconds), Options
 *    (Show Floating Thumbnail, Remember Last Selection), Capture (Show Mouse Pointer); the preference keys are those the original wrote
 *    to com.apple.screencapture (location, location-last, target, captureDelay, show-thumbnail, save-selections, showsCursor) and
 *    com.apple.screencaptureui (toolbarOrigin);
 *  - the floating thumbnail at the bottom right (click: the "Screenshot" window; right click: Save to, Open in, Show in Finder, Delete, Markup, Close).
 * All texts come from the system app's own bundle at run time (common/SystemBundle.h).  The picture is taken with the window-list call of
 * CoreGraphics (common/ScreenShotFile.h, shared with /usr/sbin/screencapture) and written with the original's name, type and metadata.
 * Not written: video recording (the record buttons are drawn, Record does nothing), the Markup tools (MarkupUI is a private framework),
 * remembering the selection between runs, the mouse pointer in the picture, the thumbnail's slide-out animation and its stacking.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import <ImageIO/ImageIO.h>
#include <dlfcn.h>
#include <sys/xattr.h>
#include <time.h>
#import "../../common/SystemBundle.h"
#import "../../common/SafeSymbol.h"
#import "../../common/ScreenShotFile.h"

static NSString *T(NSString *key, NSString *fallback) { return PearSystemString(@"screencaptureui", @"Localizable", key, fallback); }
static CFStringRef const kUIDomain = CFSTR("com.apple.screencaptureui");
static void PSet(NSString *k, id v) { CFPreferencesSetAppValue((__bridge CFStringRef)k, (__bridge CFPropertyListRef)v, kDomain); CFPreferencesAppSynchronize(kDomain); }
static BOOL PBool(NSString *k, BOOL def) { id v = pref(k); return v ? [v boolValue] : def; }
static NSString *PTarget(void) { return [pref(@"target") description] ?: @"file"; }
static NSString *PLocation(void) { return [pref(@"location") description] ?: @"~/Desktop/"; }
static BOOL SamePath(NSString *a, NSString *b) { return [a.stringByExpandingTildeInPath.stringByStandardizingPath isEqual: b.stringByExpandingTildeInPath.stringByStandardizingPath]; }

typedef NS_ENUM(NSInteger, SCMode) { SCModeScreen, SCModeWindow, SCModeSelection, SCRecScreen, SCRecWindow, SCRecSelection };
static BOOL IsRec(SCMode m) { return m >= SCRecScreen; }

@class SCOverlay, SCToolbar, SCTip, SCButton;
@interface SCApp : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate>
@property (strong) NSWindow *overlay; @property (strong) SCOverlay *view; @property (strong) SCToolbar *bar; @property (strong) SCTip *tipWin;
@property (strong) NSArray<SCButton *> *modeButtons; @property (strong) SCButton *optionsButton, *goButton; @property (strong) NSVisualEffectView *glass;
@property SCMode mode; @property (strong) NSWindow *thumbWin, *noteWin; @property (copy) NSString *lastPath; @property (strong) NSImage *lastImage;
- (void)tip: (SCButton *)b; - (void)hideTip; - (void)go: (id)s; - (void)markup: (id)s; - (void)thumbMenu: (NSEvent *)e;
@end
static SCApp *gApp;

/* ---- the overlay: dimming, the selection rectangle with its handles, the window highlight ---- */
@interface SCOverlay : NSView
@property SCMode mode; @property NSRect sel; @property int dragKind; /* 0 none, 1 new, 2 move, 3+ resize handle index */
@property (copy) void (^capture)(void); @property (strong) NSDictionary *hover; /* window under the pointer: number, bounds */
@end
@implementation SCOverlay { NSPoint _from; NSRect _orig; }
- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse: (NSEvent *)e { return YES; }
- (void)resetSelection { NSSize s = self.bounds.size; _sel = NSMakeRect(round(s.width * 0.125), round(s.height * 0.125), round(s.width * 0.75), round(s.height * 0.75)); }
- (NSArray<NSValue *> *)handles { NSRect r = _sel; CGFloat x[3] = { NSMinX(r), NSMidX(r), NSMaxX(r) }, y[3] = { NSMinY(r), NSMidY(r), NSMaxY(r) }; NSMutableArray *a = [NSMutableArray array];
	for (int j = 0; j < 3; j++) for (int i = 0; i < 3; i++) if (i != 1 || j != 1) [a addObject: [NSValue valueWithPoint: NSMakePoint(x[i], y[j])]]; return a; }
- (void)drawRect: (NSRect)dirty {
	if (_mode == SCModeSelection || _mode == SCRecSelection) {
		NSBezierPath *dim = [NSBezierPath bezierPathWithRect: self.bounds]; [dim appendBezierPath: [NSBezierPath bezierPathWithRect: _sel]]; dim.windingRule = NSWindingRuleEvenOdd;
		[[NSColor colorWithWhite: 0 alpha: 0.5] setFill]; [dim fill];
		NSBezierPath *b = [NSBezierPath bezierPathWithRect: NSInsetRect(_sel, 0.5, 0.5)]; b.lineWidth = 1;
		[[NSColor colorWithWhite: 0.78 alpha: 1] setStroke]; [b stroke];
		CGFloat d[2] = { 4, 4 }; [b setLineDash: d count: 2 phase: 0]; [[NSColor colorWithWhite: 0.1 alpha: 1] setStroke]; [b stroke];
		for (NSValue *v in [self handles]) { NSPoint p = v.pointValue; NSBezierPath *c = [NSBezierPath bezierPathWithOvalInRect: NSMakeRect(p.x - 4, p.y - 4, 8, 8)];
			[[NSColor colorWithWhite: 0.6 alpha: 1] setFill]; [c fill]; [[NSColor whiteColor] setStroke]; c.lineWidth = 1; [c stroke]; }
	} else if ((_mode == SCModeWindow || _mode == SCRecWindow) && _hover) {
		NSRect r = [_hover[@"bounds"] rectValue];
		[[NSColor colorWithRed: 0 green: 0.42 blue: 0.8 alpha: 0.24] setFill]; [[NSBezierPath bezierPathWithRoundedRect: r xRadius: 26 yRadius: 26] fill];
	}
}
- (int)hit: (NSPoint)p { /* 3.. = handle index + 3, 2 = inside, 1 = outside */
	NSArray *h = [self handles]; for (NSUInteger i = 0; i < h.count; i++) { NSPoint q = [h[i] pointValue]; if (fabs(p.x - q.x) <= 6 && fabs(p.y - q.y) <= 6) return (int)i + 3; }
	return NSPointInRect(p, _sel) ? 2 : 1; }
- (void)updateHover: (NSPoint)p {
	if (_mode != SCModeWindow && _mode != SCRecWindow) return;
	NSDictionary *found = nil; CFArrayRef list = CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly | kCGWindowListExcludeDesktopElements, kCGNullWindowID);
	for (NSDictionary *w in CFBridgingRelease(list)) {
		if ([w[(id)kCGWindowLayer] intValue] != 0 || [w[(id)kCGWindowOwnerPID] intValue] == getpid() || [w[(id)kCGWindowAlpha] doubleValue] <= 0) continue;
		CGRect cr; CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)w[(id)kCGWindowBounds], &cr);
		if (CGRectContainsPoint(cr, p)) { found = @{ @"number": w[(id)kCGWindowNumber], @"bounds": [NSValue valueWithRect: NSRectFromCGRect(cr)] }; break; }
	}
	if (![found isEqual: _hover]) { _hover = found; [self setNeedsDisplay: YES]; }
}
- (void)mouseMoved: (NSEvent *)e { [self updateHover: [self convertPoint: e.locationInWindow fromView: nil]]; }
- (void)viewDidMoveToWindow { [self addTrackingArea: [[NSTrackingArea alloc] initWithRect: self.bounds options: NSTrackingMouseMoved | NSTrackingActiveAlways | NSTrackingInVisibleRect owner: self userInfo: nil]]; }
- (void)mouseDown: (NSEvent *)e {
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil];
	if (_mode == SCModeScreen || _mode == SCRecScreen) { if (_capture) _capture(); return; }
	if (_mode == SCModeWindow || _mode == SCRecWindow) { [self updateHover: p]; if (_hover && _capture) _capture(); return; }
	_from = p; _orig = _sel; _dragKind = [self hit: p];
	if (_dragKind == 1) { _sel = NSMakeRect(p.x, p.y, 0, 0); }
}
- (void)mouseDragged: (NSEvent *)e {
	if (_mode != SCModeSelection && _mode != SCRecSelection) return;
	NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSRect r = _orig; CGFloat dx = p.x - _from.x, dy = p.y - _from.y;
	if (_dragKind == 1) r = NSMakeRect(MIN(_from.x, p.x), MIN(_from.y, p.y), fabs(p.x - _from.x), fabs(p.y - _from.y));
	else if (_dragKind == 2) r = NSOffsetRect(_orig, dx, dy);
	else if (_dragKind >= 3) {
		int k = _dragKind - 3; /* index in the 8-handle list: 0 TL 1 T 2 TR 3 L 4 R 5 BL 6 B 7 BR */
		int cx = (k == 0 || k == 3 || k == 5) ? -1 : ((k == 2 || k == 4 || k == 7) ? 1 : 0), cy = (k <= 2) ? -1 : (k >= 5 ? 1 : 0);
		CGFloat l = NSMinX(_orig), t = NSMinY(_orig), rr = NSMaxX(_orig), b = NSMaxY(_orig);
		if (cx < 0) l += dx; if (cx > 0) rr += dx; if (cy < 0) t += dy; if (cy > 0) b += dy;
		r = NSMakeRect(MIN(l, rr), MIN(t, b), fabs(rr - l), fabs(b - t));
	}
	_sel = r; [self setNeedsDisplay: YES];
}
- (void)mouseUp: (NSEvent *)e { _dragKind = 0; }
- (void)keyDown: (NSEvent *)e { if (e.keyCode == 53) [NSApp terminate: nil]; else if (e.keyCode == 36 || e.keyCode == 76) { if (_capture) _capture(); } }
@end

@interface SCOverlayWindow : NSWindow @end
@implementation SCOverlayWindow - (BOOL)canBecomeKeyWindow { return YES; } @end

/* ---- tooltips, the glass pill and its buttons ---- */
@interface SCTip : NSPanel @property (strong) NSTextField *label; @end
@implementation SCTip
- (instancetype)init {
	if (!(self = [super initWithContentRect: NSMakeRect(0, 0, 160, 18) styleMask: NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing: NSBackingStoreBuffered defer: NO])) return nil;
	self.opaque = NO; self.backgroundColor = NSColor.clearColor; self.hasShadow = NO; self.level = 1000; self.ignoresMouseEvents = YES;
	NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 160, 18)]; v.material = NSVisualEffectMaterialToolTip; v.state = NSVisualEffectStateActive; v.wantsLayer = YES; v.layer.cornerRadius = 7; v.layer.masksToBounds = YES;
	_label = [NSTextField labelWithString: @""]; _label.font = [NSFont systemFontOfSize: 11]; _label.textColor = [NSColor colorWithWhite: 0.3 alpha: 1]; _label.alignment = NSTextAlignmentCenter; _label.frame = NSMakeRect(0, 1, 160, 14); [v addSubview: _label];
	self.contentView = v; return self;
}
- (void)showText: (NSString *)s above: (NSRect)screenRect { /* screenRect in AppKit coordinates */
	_label.stringValue = s; CGFloat w = ceil([s sizeWithAttributes: @{ NSFontAttributeName: _label.font }].width) + 20;
	[self setFrame: NSMakeRect(NSMidX(screenRect) - w / 2, NSMaxY(screenRect) + 19, w, 18) display: NO]; _label.frame = NSMakeRect(0, 1, w, 14); self.contentView.frame = NSMakeRect(0, 0, w, 18); [self orderFrontRegardless];
}
@end

@interface SCButton : NSButton @property (copy) NSString *tip; @property (nonatomic) BOOL on; @property NSInteger kind; @end
@implementation SCButton
- (void)setOn: (BOOL)on { _on = on; self.wantsLayer = YES; self.layer.cornerRadius = 14; self.layer.backgroundColor = on ? [NSColor colorWithWhite: 0 alpha: 0.1].CGColor : NULL; }
- (void)updateTrackingAreas { [super updateTrackingAreas]; for (NSTrackingArea *a in self.trackingAreas) [self removeTrackingArea: a]; [self addTrackingArea: [[NSTrackingArea alloc] initWithRect: self.bounds options: NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways owner: self userInfo: nil]]; }
- (void)mouseEntered: (NSEvent *)e { if (_tip) [gApp performSelector: @selector(tip:) withObject: self afterDelay: 0.4]; }
- (void)mouseExited: (NSEvent *)e { [NSObject cancelPreviousPerformRequestsWithTarget: gApp selector: @selector(tip:) object: self]; [gApp performSelector: @selector(hideTip)]; }
@end

@interface SCToolbar : NSPanel @end
@implementation SCToolbar
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)keyDown: (NSEvent *)e { if (e.keyCode == 53) [NSApp terminate: nil]; else if (e.keyCode == 36) [gApp performSelector: @selector(go:) withObject: nil]; else [super keyDown: e]; }
@end

/* ---- the thumbnail ---- */
@interface SCThumb : NSView @property (strong) NSImage *image; @property (copy) NSString *path; @end
@implementation SCThumb
- (void)drawRect: (NSRect)r {
	NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect: NSInsetRect(self.bounds, 2, 2) xRadius: 8 yRadius: 8]; [[NSColor colorWithWhite: 0.97 alpha: 1] setFill]; [p fill];
	NSRect in = NSInsetRect(self.bounds, 6, 6); [[NSBezierPath bezierPathWithRoundedRect: in xRadius: 4 yRadius: 4] addClip];
	[_image drawInRect: in fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1];
}
- (void)mouseDown: (NSEvent *)e { [gApp performSelector: @selector(markup:) withObject: nil]; }
- (void)rightMouseDown: (NSEvent *)e { [gApp performSelector: @selector(thumbMenu:) withObject: e]; }
@end

@implementation SCApp
- (NSSize)screen { return NSScreen.mainScreen.frame.size; }
- (NSRect)appKitRect: (NSRect)top { return NSMakeRect(top.origin.x, [self screen].height - NSMaxY(top), top.size.width, top.size.height); }

- (SCButton *)button: (NSString *)symbol kind: (NSInteger)kind tip: (NSString *)tip center: (CGFloat)cx w: (CGFloat)w h: (CGFloat)h {
	SCButton *b = [[SCButton alloc] initWithFrame: NSMakeRect(cx - w / 2, (50 - h) / 2, w, h)]; b.bordered = NO; b.kind = kind; b.tip = tip; b.target = self; b.action = @selector(pick:); b.title = @"";
	NSImage *i = [NSImage pearSymbol: symbol accessibilityDescription: tip]; i = [i imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightLight]] ?: i; b.image = i; b.imageScaling = NSImageScaleProportionallyDown; b.contentTintColor = [NSColor colorWithWhite: 0.3 alpha: 1];
	return b;
}
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	gApp = self; NSSize s = [self screen]; _mode = SCModeSelection;
	_overlay = [[SCOverlayWindow alloc] initWithContentRect: NSMakeRect(0, 0, s.width, s.height) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	_overlay.opaque = NO; _overlay.backgroundColor = NSColor.clearColor; _overlay.hasShadow = NO; _overlay.level = NSMainMenuWindowLevel; _overlay.acceptsMouseMovedEvents = YES; _overlay.releasedWhenClosed = NO;
	_view = [[SCOverlay alloc] initWithFrame: NSMakeRect(0, 0, s.width, s.height)]; [_view resetSelection]; _view.mode = _mode; __weak SCApp *w = self; _view.capture = ^{ [w go: nil]; };
	_overlay.contentView = _view; [_overlay makeKeyAndOrderFront: nil]; [_overlay makeFirstResponder: _view];
	_tipWin = [SCTip new]; [self buildToolbar]; [NSApp activateIgnoringOtherApps: YES];
}
- (void)buildToolbar {
	CGFloat W = 550, H = 50; NSSize s = [self screen];
	NSPoint o = NSPointFromString([(__bridge_transfer id)CFPreferencesCopyAppValue(CFSTR("toolbarOrigin"), kUIDomain) description] ?: @"");
	if (NSEqualPoints(o, NSZeroPoint)) o = NSMakePoint(round(s.width / 2), 59);       /* the original: the window's left edge at the middle of the display, 59 points above the bottom */
	_bar = [[SCToolbar alloc] initWithContentRect: NSMakeRect(o.x, o.y, W, H) styleMask: NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel backing: NSBackingStoreBuffered defer: NO];
	_bar.opaque = NO; _bar.backgroundColor = NSColor.clearColor; _bar.hasShadow = YES; _bar.level = 1499; _bar.releasedWhenClosed = NO; _bar.movableByWindowBackground = YES; _bar.delegate = self;
	Class glass = NSClassFromString(@"NSGlassEffectView"); NSView *host;
	if (glass) { host = [[glass alloc] initWithFrame: NSMakeRect(0, 0, W, H)]; [host setValue: @(25) forKey: @"cornerRadius"]; }
	else { NSVisualEffectView *v = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, W, H)]; v.material = NSVisualEffectMaterialHUDWindow; v.state = NSVisualEffectStateActive; v.blendingMode = NSVisualEffectBlendingModeBehindWindow; v.wantsLayer = YES; v.layer.cornerRadius = 25; v.layer.masksToBounds = YES; host = v; }
	NSView *c = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, W, H)];
	SCButton *close = [self button: @"xmark.circle.fill" kind: -1 tip: nil center: 22 w: 22 h: 22]; close.contentTintColor = [NSColor colorWithWhite: 0.3 alpha: 1]; close.action = @selector(closeUI:);
	close.image = [close.image imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: 16 weight: NSFontWeightRegular]] ?: close.image;
	SCButton *b1 = [self button: @"inset.filled.bottomthird.rectangle" kind: SCModeScreen tip: T(@"CAPTURESCREEN", @"Capture Entire Screen") center: 63 w: 44 h: 36];
	SCButton *b2 = [self button: @"macwindow" kind: SCModeWindow tip: T(@"CAPTUREWINDOW", @"Capture Selected Window") center: 111 w: 44 h: 36];
	SCButton *b3 = [self button: @"rectangle.dashed" kind: SCModeSelection tip: T(@"CAPTURESELECTION", @"Capture Selected Portion") center: 159 w: 44 h: 36];
	SCButton *b4 = [self button: @"menubar.dock.rectangle.badge.record" kind: SCRecScreen tip: T(@"VIDEOSCREEN", @"Record Entire Screen") center: 229 w: 44 h: 36];
	SCButton *b5 = [self button: @"macwindow" kind: SCRecWindow tip: T(@"VIDEOWINDOW", @"Record Selected Window") center: 286 w: 44 h: 36];
	{ /* the symbol catalog has no window with a record badge: the window with a badge drawn over it */
		NSImage *base = [NSImage pearSymbol: @"macwindow" accessibilityDescription: nil]; base = [base imageWithSymbolConfiguration: [NSImageSymbolConfiguration configurationWithPointSize: 22 weight: NSFontWeightLight]] ?: base; NSSize bs = base.size;
		NSImage *comp = [NSImage imageWithSize: NSMakeSize(bs.width + 4, bs.height + 2) flipped: NO drawingHandler: ^BOOL(NSRect r) {
			[base drawAtPoint: NSMakePoint(0, 2) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1];
			[[NSColor colorWithWhite: 0 alpha: 1] set]; NSBezierPath *o = [NSBezierPath bezierPathWithOvalInRect: NSMakeRect(r.size.width - 9.5, 0.5, 9, 9)]; o.lineWidth = 1.5; [o stroke];
			[[NSBezierPath bezierPathWithOvalInRect: NSMakeRect(r.size.width - 7, 3, 4, 4)] fill]; return YES; }];
		comp.template = YES; b5.image = comp;
	}
	SCButton *b6 = [self button: @"rectangle.dashed.badge.record" kind: SCRecSelection tip: T(@"VIDEOSELECTION", @"Record Selected Portion") center: 343 w: 44 h: 36];
	_modeButtons = @[b1, b2, b3, b4, b5, b6];
	for (NSNumber *x in @[@189, @370]) { NSView *sep = [[NSView alloc] initWithFrame: NSMakeRect(x.doubleValue, 14, 1, 22)]; sep.wantsLayer = YES; sep.layer.backgroundColor = [NSColor colorWithWhite: 0 alpha: 0.12].CGColor; [c addSubview: sep]; }
	_optionsButton = [[SCButton alloc] initWithFrame: NSMakeRect(382, 7, 78, 36)]; _optionsButton.bordered = NO; _optionsButton.target = self; _optionsButton.action = @selector(options:);
	_optionsButton.attributedTitle = [[NSAttributedString alloc] initWithString: [T(@"Options", @"Options") stringByAppendingString: @" ⌄"] attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13], NSForegroundColorAttributeName: [NSColor colorWithWhite: 0.3 alpha: 1] }];
	_goButton = [[SCButton alloc] initWithFrame: NSMakeRect(465, 7, 79, 36)]; _goButton.bordered = NO; _goButton.target = self; _goButton.action = @selector(go:); _goButton.wantsLayer = YES; _goButton.layer.cornerRadius = 18; _goButton.layer.backgroundColor = [NSColor colorWithRed: 0 green: 0.4 blue: 0.85 alpha: 1].CGColor;
	for (NSView *v in @[close, b1, b2, b3, b4, b5, b6, _optionsButton, _goButton]) [c addSubview: v];
	if (glass) [host setValue: c forKey: @"contentView"]; else [host addSubview: c];
	_bar.contentView = host; _glass = nil; [self refreshToolbar]; [_bar makeKeyAndOrderFront: nil]; [self windowDidMove: nil];       /* the original writes toolbarOrigin at start */
}
- (void)refreshToolbar {
	for (SCButton *b in _modeButtons) b.on = (b.kind == _mode);
	NSInteger delay = [pref(@"captureDelay") integerValue]; NSString *base = T(IsRec(_mode) ? @"Record" : @"Capture", IsRec(_mode) ? @"Record" : @"Capture");
	NSString *t = delay > 0 ? [NSString stringWithFormat: @"%@  ⏱ %lds", base, (long)delay] : base; CGFloat w = delay > 0 ? 113 : 79; if (IsRec(_mode)) w = delay > 0 ? 113 : 77;
	_goButton.frame = NSMakeRect(465, 7, w, 36);
	_goButton.attributedTitle = [[NSAttributedString alloc] initWithString: t attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 13 weight: NSFontWeightSemibold], NSForegroundColorAttributeName: NSColor.whiteColor }];
	NSRect f = _bar.frame; CGFloat tw = 465 + w + 6; [_bar setFrame: NSMakeRect(f.origin.x, f.origin.y, tw, 50) display: YES];
	_bar.contentView.frame = NSMakeRect(0, 0, tw, 50);
}
- (void)pick: (SCButton *)b { _mode = (SCMode)b.kind; _view.mode = _mode; _view.hover = nil; [_view setNeedsDisplay: YES]; [self refreshToolbar]; }
- (void)closeUI: (id)s { [NSApp terminate: nil]; }
- (void)tip: (SCButton *)b { NSRect r = [b convertRect: b.bounds toView: nil]; [_tipWin showText: b.tip above: [_bar convertRectToScreen: r]]; }
- (void)hideTip { [_tipWin orderOut: nil]; }
- (void)windowDidMove: (NSNotification *)n { CFPreferencesSetAppValue(CFSTR("toolbarOrigin"), (__bridge CFStringRef)NSStringFromPoint(_bar.frame.origin), kUIDomain); CFPreferencesAppSynchronize(kUIDomain); }

/* ---- the Options menu ---- */
- (NSMenuItem *)item: (NSString *)title sel: (SEL)sel on: (BOOL)on tag: (NSInteger)tag { NSMenuItem *i = [[NSMenuItem alloc] initWithTitle: title action: sel keyEquivalent: @""]; i.target = self; i.state = on ? NSControlStateValueOn : NSControlStateValueOff; i.tag = tag; return i; }
- (void)options: (id)s {
	NSMenu *m = [NSMenu new]; m.autoenablesItems = NO; NSString *tg = PTarget(), *loc = PLocation(); BOOL file = [tg isEqual: @"file"], rec = IsRec(_mode);
	BOOL desk = file && SamePath(loc, @"~/Desktop"), docs = file && SamePath(loc, @"~/Documents");
	[m addItem: [NSMenuItem sectionHeaderWithTitle: T(@"Save to", @"Save to")]];
	[m addItem: [self item: T(@"Desktop", @"Desktop") sel: @selector(saveTo:) on: desk tag: 0]];
	[m addItem: [self item: T(@"Documents", @"Documents") sel: @selector(saveTo:) on: docs tag: 1]];
	if (!rec) [m addItem: [self item: T(@"Clipboard", @"Clipboard") sel: @selector(saveTo:) on: [tg isEqual: @"clipboard"] tag: 2]];
	[m addItem: [self item: T(@"Mail", @"Mail") sel: @selector(saveTo:) on: [tg isEqual: @"mail"] tag: 3]];
	[m addItem: [self item: rec ? T(@"QuickTime Player", @"QuickTime Player") : T(@"Preview", @"Preview") sel: @selector(saveTo:) on: [tg isEqual: @"preview"] tag: 4]];
	[m addItem: [self item: T(@"Other Location…", @"Other Location…") sel: @selector(saveTo:) on: file && !desk && !docs tag: 5]];
	[m addItem: NSMenuItem.separatorItem]; [m addItem: [NSMenuItem sectionHeaderWithTitle: T(@"Timer", @"Timer")]];
	NSInteger d = [pref(@"captureDelay") integerValue];
	[m addItem: [self item: T(@"None", @"None") sel: @selector(timer:) on: d == 0 tag: 0]];
	[m addItem: [self item: [NSString stringWithFormat: T(@"%d Seconds", @"%d Seconds"), 5] sel: @selector(timer:) on: d == 5 tag: 5]];
	[m addItem: [self item: [NSString stringWithFormat: T(@"%d Seconds", @"%d Seconds"), 10] sel: @selector(timer:) on: d == 10 tag: 10]];
	[m addItem: NSMenuItem.separatorItem]; [m addItem: [NSMenuItem sectionHeaderWithTitle: T(@"Options", @"Options")]];
	[m addItem: [self item: T(@"Show Floating Thumbnail", @"Show Floating Thumbnail") sel: @selector(toggle:) on: PBool(@"show-thumbnail", YES) tag: 0]];
	[m addItem: [self item: T(@"Remember Last Selection", @"Remember Last Selection") sel: @selector(toggle:) on: PBool(@"save-selections", YES) tag: 1]];
	[m addItem: NSMenuItem.separatorItem]; [m addItem: [NSMenuItem sectionHeaderWithTitle: T(@"Capture", @"Capture")]];
	if (rec) [m addItem: [self item: T(@"Show Mouse Clicks", @"Show Mouse Clicks") sel: @selector(toggle:) on: PBool(@"showClicks", NO) tag: 3]];
	else [m addItem: [self item: T(@"Show Mouse Pointer", @"Show Mouse Pointer") sel: @selector(toggle:) on: PBool(@"showsCursor", NO) tag: 2]];
	[m popUpMenuPositioningItem: nil atLocation: NSMakePoint(NSMinX(_optionsButton.bounds) - 2, NSMinY(_optionsButton.bounds) + 21) inView: _optionsButton];
}
- (void)saveTo: (NSMenuItem *)i {
	switch (i.tag) {
		case 0: PSet(@"location", @"~/Desktop/"); PSet(@"location-last", @"~/Desktop/"); PSet(@"target", @"file"); break;
		case 1: PSet(@"location", @"~/Documents/"); PSet(@"location-last", @"~/Documents/"); PSet(@"target", @"file"); break;
		case 2: PSet(@"target", @"clipboard"); break;
		case 3: PSet(@"target", @"mail"); break;
		case 4: PSet(@"target", @"preview"); break;
		case 5: { NSOpenPanel *p = [NSOpenPanel openPanel]; p.canChooseDirectories = YES; p.canChooseFiles = NO; p.canCreateDirectories = YES; p.prompt = T(@"Choose", @"Choose");
			if ([p runModal] == NSModalResponseOK) { NSString *d = [p.URL.path stringByAbbreviatingWithTildeInPath]; PSet(@"location", d); PSet(@"location-last", d); PSet(@"target", @"file"); } break; }
	}
}
- (void)timer: (NSMenuItem *)i { PSet(@"captureDelay", @(i.tag)); [self refreshToolbar]; }
- (void)toggle: (NSMenuItem *)i { NSString *k = @[@"show-thumbnail", @"save-selections", @"showsCursor", @"showClicks"][i.tag]; BOOL def = i.tag < 2; PSet(k, @(!PBool(k, def))); }

/* ---- capture ---- */
- (void)go: (id)s {
	if (IsRec(_mode)) { NSBeep(); return; }       /* video recording is not written */
	NSInteger delay = [pref(@"captureDelay") integerValue]; SCMode m = _mode; NSRect sel = _view.sel; NSDictionary *hover = _view.hover;
	[_bar orderOut: nil]; [_overlay orderOut: nil]; [self hideTip];
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((delay > 0 ? delay : 0.3) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [self take: m selection: sel window: hover]; });
}
- (void)take: (SCMode)m selection: (NSRect)sel window: (NSDictionary *)hover {
	CGRect rect; CGImageRef img = NULL; NSString *kind;
	if (m == SCModeScreen) { rect = CGDisplayBounds(CGMainDisplayID()); kind = @"display"; img = grab(rect, kCGWindowListOptionOnScreenOnly, kCGNullWindowID, kCGWindowImageDefault); }
	else if (m == SCModeWindow) { rect = NSRectToCGRect([hover[@"bounds"] rectValue]); kind = @"window"; img = grab(CGRectNull, kCGWindowListOptionIncludingWindow, [hover[@"number"] unsignedIntValue], kCGWindowImageDefault); }
	else { rect = NSRectToCGRect(sel); kind = @"selection"; img = grab(rect, kCGWindowListOptionOnScreenOnly, kCGNullWindowID, kCGWindowImageDefault); }
	if (!img) { NSLog(@"screencaptureui: the window server gave no picture"); [NSApp terminate: nil]; return; }
	NSString *tg = PTarget(); NSString *type = [pref(@"type") description] ?: @"png"; NSString *ext = [type isEqual: @"jpeg"] ? @"jpg" : type;
	double dpi = 72.0 * CGImageGetWidth(img) / MAX(1.0, rect.size.width); NSImage *ni = [[NSImage alloc] initWithCGImage: img size: NSMakeSize(rect.size.width, rect.size.height)];
	NSString *path = nil;
	if ([tg isEqual: @"clipboard"]) { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard writeObjects: @[ni]]; }
	else {
		path = [tg isEqual: @"file"] ? defaultPath(ext, nil) : [NSTemporaryDirectory() stringByAppendingPathComponent: [defaultPath(ext, nil) lastPathComponent]];
		if (!save(img, path, uti(type), dpi)) { NSLog(@"screencaptureui: cannot write %@", path); [NSApp terminate: nil]; return; }
		mark(path, kind, rect);
		if ([tg isEqual: @"preview"]) [NSWorkspace.sharedWorkspace openURLs: @[[NSURL fileURLWithPath: path]] withApplicationAtURL: [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier: @"com.apple.Preview"] configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: nil];
		if ([tg isEqual: @"mail"]) [[NSSharingService sharingServiceNamed: NSSharingServiceNameComposeEmail] performWithItems: @[[NSURL fileURLWithPath: path]]];
	}
	CGImageRelease(img); _lastPath = path; _lastImage = ni;
	if (PBool(@"show-thumbnail", YES)) [self showThumb]; else [self finishSoon];
}
- (void)finishSoon { dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ if (!self.noteWin.visible && !self.thumbWin.visible) [NSApp terminate: nil]; }); }

/* ---- the floating thumbnail and what it opens ---- */
- (void)showThumb {
	NSSize s = [self screen]; SCThumb *v = [[SCThumb alloc] initWithFrame: NSMakeRect(0, 0, 136, 88)]; v.image = _lastImage; v.path = _lastPath;
	_thumbWin = [[NSWindow alloc] initWithContentRect: NSMakeRect(s.width - 148, 83, 136, 88) styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO];
	_thumbWin.opaque = NO; _thumbWin.backgroundColor = NSColor.clearColor; _thumbWin.hasShadow = YES; _thumbWin.level = NSFloatingWindowLevel; _thumbWin.releasedWhenClosed = NO; _thumbWin.contentView = v; [_thumbWin orderFrontRegardless];
	[self scheduleThumbDismiss];
}
- (void)scheduleThumbDismiss {       /* five seconds; the pointer over the thumbnail keeps it */
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
		if (!self.thumbWin.visible) return;
		if (NSMouseInRect([NSEvent mouseLocation], self.thumbWin.frame, NO)) { [self scheduleThumbDismiss]; return; }
		[self.thumbWin orderOut: nil]; [self finishSoon]; });
}
- (void)thumbMenu: (NSEvent *)e {
	NSMenu *m = [NSMenu new]; m.autoenablesItems = NO; BOOL file = _lastPath != nil;
	NSArray *rows = @[ @[T(@"Save to Desktop", @"Save to Desktop"), @"mvDesktop:"], @[T(@"Save to Documents", @"Save to Documents"), @"mvDocuments:"], @[T(@"Save to Clipboard", @"Save to Clipboard"), @"toClip:"], @"-",
		@[T(@"Open in Mail", @"Open in Mail"), @"openMail:"], @[T(@"Open in Preview", @"Open in Preview"), @"openPreview:"], @[T(@"Open in Photos", @"Open in Photos"), @"openPhotos:"], @"-",
		@[T(@"Show in Finder", @"Show in Finder"), @"showFinder:"], @[T(@"Delete", @"Delete"), @"trash:"], @"-", @[T(@"Markup", @"Markup"), @"markup:"], @[T(@"Close", @"Close"), @"closeThumb:"] ];
	for (id r in rows) { if ([r isKindOfClass: NSString.class]) { [m addItem: NSMenuItem.separatorItem]; continue; } NSMenuItem *i = [[NSMenuItem alloc] initWithTitle: r[0] action: NSSelectorFromString(r[1]) keyEquivalent: @""]; i.target = self; i.enabled = file || [r[1] isEqual: @"toClip:"] || [r[1] isEqual: @"closeThumb:"] || [r[1] isEqual: @"markup:"]; [m addItem: i]; }
	[NSMenu popUpContextMenu: m withEvent: e forView: _thumbWin.contentView];
}
- (void)move: (NSString *)dir { if (!_lastPath) return; NSString *to = [[dir stringByExpandingTildeInPath] stringByAppendingPathComponent: _lastPath.lastPathComponent]; if ([NSFileManager.defaultManager moveItemAtPath: _lastPath toPath: to error: NULL]) _lastPath = to; }
- (void)mvDesktop: (id)s { [self move: @"~/Desktop"]; [self closeThumb: nil]; }
- (void)mvDocuments: (id)s { [self move: @"~/Documents"]; [self closeThumb: nil]; }
- (void)toClip: (id)s { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard writeObjects: @[_lastImage]]; [self closeThumb: nil]; }
- (void)openWith: (NSString *)bid { if (!_lastPath) return; NSURL *app = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier: bid]; if (app) [NSWorkspace.sharedWorkspace openURLs: @[[NSURL fileURLWithPath: _lastPath]] withApplicationAtURL: app configuration: [NSWorkspaceOpenConfiguration configuration] completionHandler: nil]; [self closeThumb: nil]; }
- (void)openMail: (id)s { [self openWith: @"com.apple.mail"]; }
- (void)openPreview: (id)s { [self openWith: @"com.apple.Preview"]; }
- (void)openPhotos: (id)s { [self openWith: @"com.apple.Photos"]; }
- (void)showFinder: (id)s { if (_lastPath) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs: @[[NSURL fileURLWithPath: _lastPath]]]; [self closeThumb: nil]; }
- (void)trash: (id)s { if (_lastPath) [NSFileManager.defaultManager trashItemAtURL: [NSURL fileURLWithPath: _lastPath] resultingItemURL: NULL error: NULL]; _lastPath = nil; [self closeThumb: nil]; [_noteWin close]; [self finishSoon]; }
- (void)closeThumb: (id)s { [_thumbWin orderOut: nil]; [self finishSoon]; }

/* the "Screenshot" window: 960 x 600 at (160, 80), layer 3; the picture in a scroll area, Markup / Delete / Share / Done in the title bar */
- (void)markup: (id)s {
	[_thumbWin orderOut: nil]; if (_noteWin) { [_noteWin makeKeyAndOrderFront: nil]; return; }
	NSSize sc = [self screen]; _noteWin = [[NSWindow alloc] initWithContentRect: NSMakeRect(160, sc.height - 80 - 600, 960, 600) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView backing: NSBackingStoreBuffered defer: NO];
	_noteWin.title = T(@"Screenshot", @"Screenshot"); _noteWin.titlebarAppearsTransparent = YES; _noteWin.level = NSFloatingWindowLevel; _noteWin.releasedWhenClosed = NO; _noteWin.delegate = self; _noteWin.titleVisibility = NSWindowTitleVisible;
	NSView *c = _noteWin.contentView; NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(4, 4, 952, 556)]; sv.hasVerticalScroller = YES; sv.hasHorizontalScroller = YES; sv.drawsBackground = NO; sv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	CGFloat fit = MIN(1.0, MIN(952.0 / _lastImage.size.width, 556.0 / _lastImage.size.height));       /* the picture is shown fitted into the scroll area */
	NSImageView *iv = [NSImageView imageViewWithImage: _lastImage]; iv.imageScaling = NSImageScaleProportionallyUpOrDown; iv.frame = NSMakeRect(0, 0, _lastImage.size.width * fit, _lastImage.size.height * fit); sv.documentView = iv; sv.hasVerticalScroller = NO; sv.hasHorizontalScroller = NO; [c addSubview: sv];
	[_noteWin standardWindowButton: NSWindowMiniaturizeButton].hidden = YES; [_noteWin standardWindowButton: NSWindowZoomButton].hidden = YES;
	NSArray *bs = @[@[@"pencil.tip.crop.circle", @"markup", @771], @[@"trash", @"delete", @813], @[@"square.and.arrow.up", @"share", @855]];
	for (NSArray *b in bs) { NSButton *x = [NSButton buttonWithImage: [NSImage pearSymbol: b[0] accessibilityDescription: b[1]] target: self action: NSSelectorFromString([b[1] stringByAppendingString: @":"])]; x.bordered = NO; x.frame = NSMakeRect([b[2] doubleValue], 600 - 8 - 24, 36, 24); x.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; if ([b[1] isEqual: @"markup"]) x.enabled = NO; [c addSubview: x]; }
	NSButton *done = [NSButton buttonWithTitle: T(@"DONE", @"Done") target: self action: @selector(done:)]; done.bezelStyle = NSBezelStyleRounded; done.frame = NSMakeRect(897, 600 - 8 - 24, 48, 22); done.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin; [c addSubview: done];
	[_noteWin makeKeyAndOrderFront: nil];
}
- (void)delete: (id)s { [self trash: nil]; }
- (void)share: (NSButton *)b { if (!_lastPath) return; NSSharingServicePicker *p = [[NSSharingServicePicker alloc] initWithItems: @[[NSURL fileURLWithPath: _lastPath]]]; [p showRelativeToRect: b.bounds ofView: b preferredEdge: NSRectEdgeMinY]; }
- (void)done: (id)s { [_noteWin close]; }
- (void)windowWillClose: (NSNotification *)n { if (n.object == _noteWin) { _noteWin = nil; [self finishSoon]; } }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return NO; }
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) {
			for (NSString *k in @[@"CAPTURESCREEN", @"CAPTUREWINDOW", @"CAPTURESELECTION", @"VIDEOSCREEN", @"VIDEOWINDOW", @"VIDEOSELECTION", @"Options", @"Capture", @"Record", @"Save to", @"Timer", @"Show Floating Thumbnail"]) printf("%s = %s\n", k.UTF8String, T(k, @"(missing)").UTF8String);
			printf("target = %s\nlocation = %s\nfile = %s\n", PTarget().UTF8String, PLocation().UTF8String, defaultPath(@"png", nil).UTF8String); return 0;
		}
		NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyAccessory; SCApp *d = [SCApp new]; a.delegate = d; [a run];
	}
	return 0;
}
