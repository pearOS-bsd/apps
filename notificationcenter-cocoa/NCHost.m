#import "NCHost.h"
#import "NCDraw.h"
#import "NCPopup.h"
#import "NCPanel.h"
#include <dlfcn.h>

static BOOL NCDesktopWidgetsHidden(void);
static const NSWindowLevel kWidgetLevel = -2147483601;       /* two above the desktop icons' -2147483603, measured on the Mac */

/* a widget's window never becomes key or main: a click on a widget does not take the focus from the application in front */
@interface NCWidgetWindow : NSWindow @end
@implementation NCWidgetWindow
- (BOOL)canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@implementation NCHost
{ NCStore *_store; NSMutableDictionary<NSString *, NSWindow *> *_windows; NCGallery *_gallery; BOOL _color, _own, _dark, _editing; int _forced; long _minute; NSMutableArray *_tints; BOOL _useDrawnTint; }
@synthesize store = _store, colorStyle = _color, ownMaterial = _own, editing = _editing, drawnTint = _useDrawnTint;

- (void)applicationDidFinishLaunching:(NSNotification *)n
{
	NSRect sf = NSScreen.mainScreen.frame; _store = [[NCStore alloc] initWithVisibleSize: NSMakeSize(sf.size.width, sf.size.height - NCMenuBar)]; [_store load]; _windows = [NSMutableDictionary dictionary];
	const char *st = getenv("NC_STYLE"); _forced = st ? (strcmp(st, "color") == 0 ? 1 : 2) : 0; _color = _forced != 2; _own = NSClassFromString(@"NSGlassEffectView") == Nil;
	[self updateStyle]; [self syncWindows];
	[self clockTick]; [NSTimer scheduledTimerWithTimeInterval: 2 repeats: YES block: ^(NSTimer *t) { [self updateStyle]; [self clockTick]; if (NCDesktopWidgetsHidden() != (_windows.count == 0 && _store.widgets.count > 0)) [self syncWindows]; }];
	if (getenv("NC_OPEN_GALLERY")) [self editWidgets: nil];
	[NCPanel startWithHost: self];       /* the panel of the menu bar's clock */
	/* "Edit Widgets…" of the Finder's desktop menu (the Finder posts this; the Mac's Finder talks to Notification Center by a way we have not seen) */
	[[NSDistributedNotificationCenter defaultCenter] addObserver: self selector: @selector(editWidgets:) name: @"com.wsbsd.widgets.edit" object: nil];
}

/* the clock: the 2 second timer redraws every widget when the minute has changed (the month changes at midnight, the clocks' hands move); a one-shot timer aligned to the minute did not fire on pearOS */
- (void)clockTick
{
	long minute = (long)([[NSDate date] timeIntervalSince1970] / 60); if (minute == _minute) return;
	if (_minute) { if (getenv("NC_DEBUG")) NSLog(@"NC: minute tick"); [self redrawAll]; } _minute = minute;
}
- (void)redrawAll
{
	for (NSWindow *w in _windows.allValues) for (NSView *g in [w.contentView subviews]) if (![g isKindOfClass: [NCWidgetView class]]) g.hidden = _color;       /* the glass and the tint under the drawing: only in the monochrome style */
	for (NSView *t in _tints) [self paintTint: t];
	for (NSWindow *w in _windows.allValues) [w.contentView setNeedsDisplay: YES]; for (NSWindow *w in _windows.allValues) for (NSView *v in [w.contentView subviews]) [v setNeedsDisplay: YES];
}
/* the tint of the monochrome glass as a layer with a background colour (a layer without contents) */
- (void)paintTint:(NSView *)t
{
	CGColorRef c = NCGlassTintColor(); id layer = NC_MSG(id)(t, sel_registerName("layer")); if (layer) NC_MSG(void, CGColorRef)(layer, sel_registerName("setBackgroundColor:"), c); CGColorRelease(c);
}

/* is a normal window (level 0) on screen: the window server's on-screen list through SkyLight (CGWindowListCopyWindowInfo gives nothing on pearOS yet).  The owner of a window of another process cannot be told
 * (SLSConnectionGetPID answers -1 for it), so any application window counts: with the Finder in front that is the Finder's. */
static BOOL NCNormalWindowOnScreen(void)
{
	static int (*mainc)(void), (*onscreen)(int, int, int, uint32_t *, int *), (*level)(int, uint32_t, int *); static dispatch_once_t once;
	dispatch_once(&once, ^{ void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); if (!sl) return; mainc = dlsym(sl, "SLSMainConnectionID"); onscreen = dlsym(sl, "SLSGetOnScreenWindowList"); level = dlsym(sl, "SLSGetWindowLevel"); });
	if (!mainc || !onscreen || !level) return NO;
	int cid = mainc(), n = 0; uint32_t ids[512]; if (onscreen(cid, 0, 512, ids, &n) != 0) return NO;
	for (int i = 0; i < n && i < 512; i++) { int lv = -1; if (level(cid, ids[i], &lv) == 0 && lv == 0) return YES; }
	return NO;
}

/* "Automatic" widget style of the Mac: colour while the desktop is in front (the Finder is the active application), monochrome while another application is */
- (void)updateStyle
{
	BOOL dark = YES; NSString *an = nil; @try { an = [NSApp valueForKeyPath: @"effectiveAppearance.name"]; dark = !an || [an rangeOfString: @"Dark"].length > 0; } @catch (id e) {} if (getenv("NC_DEBUG")) NSLog(@"NC: appearance %@ date %@ front %@", an, [NSDate date], [[NSWorkspace sharedWorkspace] valueForKeyPath: @"frontmostApplication.bundleIdentifier"]);
	NCSetDarkAppearance(dark); if (dark != _dark) { _dark = dark; [self redrawAll]; }
	NSString *front = nil; @try { front = [[NSWorkspace sharedWorkspace] valueForKeyPath: @"frontmostApplication.bundleIdentifier"]; } @catch (id e) {}
	BOOL desk = front == nil || [front isEqual: NSBundle.mainBundle.bundleIdentifier] || [front hasPrefix: @"com.apple.Spotlight"] || [front hasPrefix: @"com.pearos.spotlight"];
	if ([front isEqual: @"com.apple.finder"]) desk = !NCNormalWindowOnScreen();       /* the Finder in front with a window open is "an application in front": the glass (measured on the Mac VM 26.7.2) */
	int forced = _forced; { char b[16] = { 0 }; FILE *f = fopen("/tmp/nc-style", "r"); if (f) { if (fgets(b, sizeof b, f)) forced = strncmp(b, "color", 5) == 0 ? 1 : strncmp(b, "mono", 4) == 0 ? 2 : forced; fclose(f); } }	/* test aid: /tmp/nc-style holds color or mono (the style by hand, for the glass captures) */
	BOOL color = forced ? forced == 1 : desk; if (color != _color) { _color = color; [self redrawAll]; }
}

/* ---- windows */
- (NSString *)titleFor:(NCWidget *)w
{
	NSString *d = w.info.drawer;
	if ([d isEqual: @"weather"]) return @"com.apple.weather::com.apple.weather.widget:com.apple.weather";       /* what the Mac's window list shows */
	if ([d isEqual: @"photos"]) return @"Featured";
	return w.info.name ?: w.extension;
}
- (id)newGlassWithFrame:(NSRect)f
{
	Class G = NSClassFromString(@"NSGlassEffectView"); if (!G || getenv("NC_NOGLASS")) return nil;
	id g = NC_MSG(id, NSRect)([G alloc], sel_registerName("initWithFrame:"), f);
	NC_MSG(void, CGFloat)(g, sel_registerName("setCornerRadius:"), NCCardRadius);
	/* the glass of the widgets: SwiftUI's Material._GlassVariant list is regular, clear, dock, appIcons, widgets ... and NSGlassEffectView._variant counts it from 1 (controlCenter, the ninth, is variant 9).  On the window server of pearOS (2026-12-07, a scan of 1..12 in Light and Dark): 11 is the one with the blur and no tint of its own (45, 89, 135 over a 46, 92, 141 picture), 1 and 12 bright frosted in Light, 2 3 7 8 9 10 frosted (+47), 4 5 6 no glass at all; the Mac's tint and rim come from NCFillGlassTint */
	long variant = getenv("NC_VARIANT") ? atol(getenv("NC_VARIANT")) : 11;
	{ static int nth; FILE *vf = fopen("/tmp/nc-variant", "r"); if (vf) { char b[64] = { 0 }; if (fgets(b, sizeof b, vf)) { long v[16]; int n = 0; char *q = b; while (n < 16 && *q) { char *e; long x = strtol(q, &e, 10); if (e == q) break; v[n++] = x; q = e; } if (n) variant = v[nth++ % n]; } fclose(vf); }	/* test aid: /tmp/nc-variant "5 6 7": the glass variant of the 1st, 2nd, 3rd widget window made */
	  FILE *tf = fopen("/tmp/nc-tint", "r"); if (tf) { double r, gg, bb, a; if (fscanf(tf, "%lf %lf %lf %lf", &r, &gg, &bb, &a) == 4 && [g respondsToSelector: sel_registerName("setTintColor:")]) NC_MSG(void, id)(g, sel_registerName("setTintColor:"), [NSColor colorWithSRGBRed: r green: gg blue: bb alpha: a]); fclose(tf); } }	/* test aid: /tmp/nc-tint "r g b a" (0..1) */
	if ([g respondsToSelector: sel_registerName("set_variant:")]) NC_MSG(void, long)(g, sel_registerName("set_variant:"), variant);
	return g;
}
- (NSRect)appKitFrameOf:(NCWidget *)w
{
	NSRect f = w.frame, sf = NSScreen.mainScreen.frame; return NSMakeRect(f.origin.x, sf.size.height - NCMenuBar - f.origin.y - f.size.height, f.size.width, f.size.height);       /* the placement counts from the top left below the menu bar */
}
- (NSWindow *)makeWindowFor:(NCWidget *)w
{
	NSRect fr = [self appKitFrameOf: w];
	NSWindow *win = [[NCWidgetWindow alloc] initWithContentRect: fr styleMask: NSWindowStyleMaskBorderless backing: NSBackingStoreBuffered defer: NO screen: NSScreen.mainScreen];
	win.level = kWidgetLevel; win.opaque = NO; win.backgroundColor = NSColor.clearColor; win.hasShadow = NO; win.releasedWhenClosed = NO; win.title = [self titleFor: w];
	win.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
	/* the content is a plain view holding the glass and the drawing: a visual effect view as the content view of this window leaves it unplaced (level 0, centred) on pearOS */
	NSView *box = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, fr.size.width, fr.size.height)];
	id glass = [self newGlassWithFrame: NSInsetRect(box.bounds, NCCardInset, NCCardInset)]; if (glass) { [box addSubview: glass]; ((NSView *)glass).hidden = _color; }
	{ const char *om = getenv("NC_OVERLAY") ?: "below"; char fb[16] = { 0 }; FILE *of = fopen("/tmp/nc-ovmode", "r"); if (of) { if (fgets(fb, sizeof fb, of)) om = fb; fclose(of); }        /* test aid (the file or NC_OVERLAY): below the glass (default: the glass passes the tint on with its blur), layer (above the glass: not painted), draw (in the widget's view: the glass under it turned bright in Dark) */
	  if (glass && !(om && strncmp(om, "draw", 4) == 0)) {
		NSView *t = [[NSView alloc] initWithFrame: NSInsetRect(box.bounds, NCCardInset, NCCardInset)]; NC_MSG(void, BOOL)(t, sel_registerName("setWantsLayer:"), YES);
		id layer = NC_MSG(id)(t, sel_registerName("layer")); if (layer) NC_MSG(void, CGFloat)(layer, sel_registerName("setCornerRadius:"), NCCardRadius);
		if (om && strncmp(om, "below", 5) == 0) NC_MSG(void, id, long, id)(box, sel_registerName("addSubview:positioned:relativeTo:"), t, -1, glass); else [box addSubview: t];
		if (!_tints) _tints = [NSMutableArray array]; [_tints addObject: t]; t.hidden = _color; [self paintTint: t]; _useDrawnTint = NO; } else _useDrawnTint = YES; }
	NCWidgetView *v = [[NCWidgetView alloc] initWithFrame: box.bounds]; v->widget = w; v->host = self; v.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [box addSubview: v];
	win.contentView = box; [win orderFront: nil]; return win;
}
/* System Settings > Desktop & Dock > "Show Widgets: On Desktop" off = com.apple.WindowManager StandardHideWidgets (Stage Manager off; with it on the key is StageManagerHideWidgets) */
static BOOL NCDesktopWidgetsHidden(void)
{
	CFPreferencesAppSynchronize(CFSTR("com.apple.WindowManager")); Boolean ok = false; Boolean v = CFPreferencesGetAppBooleanValue(CFSTR("StandardHideWidgets"), CFSTR("com.apple.WindowManager"), &ok); return ok && v;
}
- (void)syncWindows
{
	NSMutableSet *live = [NSMutableSet set]; BOOL hide = NCDesktopWidgetsHidden() && !_editing; for (NCWidget *w in _store.widgets) if (!hide) [live addObject: w.uuid];
	for (NSString *u in [_windows.allKeys copy]) if (![live containsObject: u]) { NSWindow *win = _windows[u]; [win orderOut: nil]; [win close]; [_windows removeObjectForKey: u]; }
	for (NCWidget *w in _store.widgets) {
		if (hide) continue;
		NSWindow *win = _windows[w.uuid]; NSRect fr = [self appKitFrameOf: w];
		if (win && (fabs(win.frame.size.width - fr.size.width) > 0.5 || fabs(win.frame.size.height - fr.size.height) > 0.5)) { [win orderOut: nil]; [win close]; [_windows removeObjectForKey: w.uuid]; win = nil; }       /* another size: a new window */
		if (!win) _windows[w.uuid] = [self makeWindowFor: w]; else if (!NSEqualRects(win.frame, fr)) [win setFrame: fr display: YES];
	}
}

/* ---- the menu of a widget */
- (NSMenu *)menuForWidget:(NCWidget *)w
{
	NSMenu *m = [[NSMenu alloc] initWithTitle: @""]; m.autoenablesItems = NO;
	for (NCSize s = NCSizeSmall; s <= NCSizeLarge; s++) {
		if (w.info && ![w.info supports: s]) continue;
		NSMenuItem *it = [[NSMenuItem alloc] initWithTitle: NCSizeTitle(s) action: @selector(chooseSize:) keyEquivalent: @""]; it.target = self; it.representedObject = w; it.tag = s; it.state = w.size == s ? NSControlStateValueOn : NSControlStateValueOff; [m addItem: it];
	}
	[m addItem: [NSMenuItem separatorItem]];
	NSMenuItem *rm = [[NSMenuItem alloc] initWithTitle: @"Remove Widget" action: @selector(removeWidget:) keyEquivalent: @""]; rm.target = self; rm.representedObject = w; [m addItem: rm];
	NSMenuItem *ed = [[NSMenuItem alloc] initWithTitle: @"Edit Widgets…" action: @selector(editWidgets:) keyEquivalent: @""]; ed.target = self; [m addItem: ed];
	return m;
}
- (void)showMenuForWidget:(NCWidget *)w atPoint:(NSPoint)at
{
	NSMutableArray *items = [NSMutableArray array];
	for (NCSize s = NCSizeSmall; s <= NCSizeLarge; s++) {
		if (w.info && ![w.info supports: s]) continue; NCSize sz = s;
		[items addObject: @{ @"title": NCSizeTitle(s), @"checked": @(w.size == s), @"action": ^{ [self applySize: sz to: w]; } }];
	}
	[items addObject: @{ @"separator": @YES }];
	[items addObject: @{ @"title": @"Remove Widget", @"action": ^{ [self removeWidgetObject: w]; } }];
	[items addObject: @{ @"title": @"Edit Widgets\u2026", @"action": ^{ [self editWidgets: nil]; } }];
	[NCPopup showItems: items atPoint: at];
}
- (void)applySize:(NCSize)s to:(NCWidget *)w { if ([_store resize: w to: s]) { [_store save]; [self syncWindows]; } else NSBeep(); }
- (void)removeWidgetObject:(NCWidget *)w { [_store remove: w]; [_store save]; [self syncWindows]; }
- (void)chooseSize:(NSMenuItem *)it { NCWidget *w = it.representedObject; if ([_store resize: w to: (NCSize)it.tag]) { [_store save]; [self syncWindows]; } else NSBeep(); }
- (void)removeWidget:(NSMenuItem *)it { [_store remove: it.representedObject]; [_store save]; [self syncWindows]; }
- (void)editWidgets:(id)sender { if (!_gallery) _gallery = [[NCGallery alloc] initWithHost: self]; _editing = YES; [self redrawAll]; [_gallery show]; }
- (void)endEditing { _editing = NO; [self redrawAll]; }

/* ---- moving and adding */
- (void)widget:(NCWidget *)w droppedAtPoint:(NSPoint)p
{
	[_store move: w toPoint: p]; [_store save]; NSWindow *win = _windows[w.uuid]; if (win) [win setFrame: [self appKitFrameOf: w] display: YES];       /* snaps to the nearest free cell, back to the old one when nothing is free */
}
- (NCWidget *)addKind:(NCKind *)k size:(NCSize)s { NCWidget *w = [_store addKind: k size: s]; if (w) { [_store save]; [self syncWindows]; } return w; }
@end
