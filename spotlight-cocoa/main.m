#include <pthread.h>
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <string.h>
/* Spotlight of pearOS: the search window of macOS 26 (Spotlight.app, /System/Library/CoreServices), drawn with the Mac's own AppKit (loaded at run time, as ControlCenter does).
 * Measured on the Mac VM (macOS 26.7.2, 1280 x 800, research/spotlight/README.md): a capsule of glass 640 wide and 56 high, centred, its top at 14 % of the screen height
 * (y 112), the magnifier at the left, the text from x 60 ("Spotlight Search" in grey when empty); with results the glass grows to 467 high, a thin line under the search row,
 * then rows on a pitch of 57: the chosen one a light rounded rectangle (11 from each side, radius 12), a 32-point icon at x 20, the title at x 71 (15 pt), a grey subtitle
 * under it.  Command-Space (seen with a listen-only event tap, the key the Mac's symbolic hot key 64 gives) shows and hides it; Return opens the chosen item, Escape closes.
 * The results are the applications (LaunchServices' search paths) and the files of the home folder whose name holds what was typed, applications first, the best one on top.
 * Our own code (BSD-2-Clause). */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <ApplicationServices/ApplicationServices.h>
#include <dlfcn.h>
#import "../common/MDSearch.h"

/* what the header tree of the FreeBSD build lacks (Apple's values) */
#ifndef NSDiacriticInsensitiveSearch
#define NSDiacriticInsensitiveSearch 128
#endif
extern uint64_t CGEventGetFlags(CGEventRef event);	/* CGEventFlags */
#define SP_FLAG_COMMAND 0x00100000ULL	/* kCGEventFlagMaskCommand */
#define SP_FLAG_CONTROL 0x00040000ULL	/* kCGEventFlagMaskControl */
#define SP_FLAG_OPTION  0x00080000ULL	/* kCGEventFlagMaskAlternate */

#define MSG(ret, ...) ((ret (*)(__VA_ARGS__))objc_msgSend)
#define CLS(n) NSClassFromString(@n)
#define SEL_(n) sel_registerName(n)

enum { W = 640, CAP = 56, PANEL = 467, PITCH = 57, NROWS = 7, PAD = 11, SM = 32 /* margin around the glass for its own shadow */ };
static id gWin, gGlass, gField, gList, gApp, gText, gPanel;
static CGFloat gScreenW = 1280, gScreenH = 800;
static NSMutableArray<NSDictionary *> *gResults;	/* { name, path, kind (app/file), sub } */
static NSInteger gSel;
/* the applications view (Apps.app: CoreDockSendNotification com.apple.launchpad.toggle, relayed by the Dock): a grid of every application, gTop = first row shown */
enum { COLS = 5, CELLH = 118 };
static BOOL gBrowse; static NSInteger gTop;
#define GRIDROWS ((PANEL - CAP - 8) / CELLH)
static NSArray<NSDictionary *> *gApps;			/* every application: name, path */

static CGRect frameFor(BOOL results)
{
	CGFloat h = results ? PANEL : CAP, top = floor(gScreenH * 0.14);
	/* the window is the glass plus a margin on each side: the glass draws its own shadow there, the window has none (a window shadow follows the window's rectangle, not the capsule: a square outline) */
	return CGRectMake(floor((gScreenW - W) / 2) - SM, gScreenH - top - h - SM, W + 2 * SM, h + 2 * SM);	/* AppKit's coordinates: the origin at the bottom left */
}

/* the applications LaunchServices knows, in the places it looks (its seeding paths) */
static void loadApps(void)
{
	NSMutableArray *a = [NSMutableArray array];
	NSMutableSet *seen = [NSMutableSet set];
	NSArray *roots = @[ @"/System/Applications", @"/System/Applications/Utilities", @"/Applications", @"/Applications/Utilities", [NSHomeDirectory() stringByAppendingPathComponent: @"Applications"], @"/System/Library/CoreServices/Applications" ];
	for (NSString *r in roots) for (NSString *n in [[NSFileManager defaultManager] contentsOfDirectoryAtPath: r error: NULL]) {
		if (![n.pathExtension isEqualToString: @"app"]) continue;
		NSString *p = [r stringByAppendingPathComponent: n];
		NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile: [p stringByAppendingPathComponent: @"Contents/Info.plist"]];
		NSString *bid = info[@"CFBundleIdentifier"] ?: p;
		if ([seen containsObject: bid]) continue;
		[seen addObject: bid];
		NSString *name = info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] ?: n.stringByDeletingPathExtension;
		[a addObject: @{ @"name": name, @"path": p, @"kind": @"app", @"sub": @"" }];
	}
	gApps = a;
}

static void searchFiles(NSString *q);
static void layoutForResults(void);
static void search(NSString *q)
{
	gResults = [NSMutableArray array]; gSel = 0;
	if (!q.length) { searchFiles(nil); return; }
	NSMutableArray *pre = [NSMutableArray array], *mid = [NSMutableArray array];
	for (NSDictionary *a in gApps) {
		NSRange r = [a[@"name"] rangeOfString: q options: NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch];
		if (r.location == 0) [pre addObject: a]; else if (r.location != NSNotFound) [mid addObject: a];
	}
	NSSortDescriptor *byName = [NSSortDescriptor sortDescriptorWithKey: @"name" ascending: YES selector: @selector(localizedCaseInsensitiveCompare:)];
	[gResults addObjectsFromArray: [pre sortedArrayUsingDescriptors: @[ byName ]]];
	[gResults addObjectsFromArray: [mid sortedArrayUsingDescriptors: @[ byName ]]];
	searchFiles(q);
}

/* the files: an MDQuery over the home folder, as the Mac's Spotlight asks mds (names that have a word beginning with the text).  It runs on a queue of its own, one at a
 * time; only the answer to the text that is still in the field is shown, after the applications.  The last answer is kept: AppKit reports the same text again on some
 * keys (Escape), and the rows on screen must not go */
static void showFiles(NSArray<NSString *> *paths)
{
	NSString *home = NSHomeDirectory();
	for (NSInteger i = (NSInteger)gResults.count - 1; i >= 0; i--) if ([gResults[i][@"kind"] isEqualToString: @"file"]) [gResults removeObjectAtIndex: i];
	for (NSString *p in paths) {
		if (gResults.count >= 32) break;
		if ([p.pathExtension isEqualToString: @"app"]) continue;
		NSString *dir = p.stringByDeletingLastPathComponent;
		[gResults addObject: @{ @"name": p.lastPathComponent, @"path": p, @"kind": @"file", @"sub": [dir isEqualToString: home] ? @"Home" : dir.lastPathComponent }];
	}
}
static void searchFiles(NSString *q)
{
	static dispatch_queue_t queue; static NSString *latest, *answered; static NSArray *files;
	if (!queue) queue = dispatch_queue_create("spotlight.files", NULL);
	latest = [q copy];
	NSString *asked = latest, *home = NSHomeDirectory();
	if (!asked) return;
	if ([asked isEqualToString: answered]) showFiles(files);
	dispatch_async(queue, ^{
		if (asked != latest) return;	/* more was typed meanwhile */
		NSArray *paths = MDSearchPaths([NSString stringWithFormat: @"kMDItemDisplayName == \"%@*\"cdw", MDSearchEscape(asked)], @[ home ], 32);
		if (!paths.count && [asked isEqualToString: answered]) return;
		CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopCommonModes, ^{
			if (asked != latest) return;
			answered = asked; files = paths;
			showFiles(paths);
			layoutForResults();
		});
		CFRunLoopWakeUp(CFRunLoopGetMain());
	});
}

static id font(CGFloat size, BOOL bold) { return MSG(id, Class, SEL, CGFloat)(CLS("NSFont"), bold ? SEL_("boldSystemFontOfSize:") : SEL_("systemFontOfSize:"), size); }
static BOOL gDark = YES;	/* the system appearance, read at every show: the effective appearance of the application (AppKit follows the window server's theme) */
static void readAppearance(void) { id ap = MSG(id, id, SEL)(gApp, SEL_("effectiveAppearance")); id nm = ap ? MSG(id, id, SEL)(ap, SEL_("name")) : nil; gDark = nm && [nm rangeOfString: @"Dark"].length > 0; }
static id white(CGFloat w, CGFloat a);
static id ink(CGFloat a) { return white(gDark ? 1 : 0, a); }	/* the label ink of the appearance: white on the dark glass, black on the light one */
static id gIV, gRim, gShadow; static CGFloat gPanelH = 56;	/* the magnifier's image view */
static id white(CGFloat w, CGFloat a) { return MSG(id, Class, SEL, CGFloat, CGFloat)(CLS("NSColor"), SEL_("colorWithWhite:alpha:"), w, a); }

/* the rows: drawn by a view of a class made here (drawRect: of NSView), flipped: y goes down */
static void gridDraw(void)
{
	id ws = MSG(id, Class, SEL)(CLS("NSWorkspace"), SEL_("sharedWorkspace"));
	CGFloat cw = (W - 2 * PAD) / COLS;
	for (NSInteger i = gTop * COLS; i < (NSInteger)gResults.count && i < (gTop + GRIDROWS) * COLS; i++) {
		CGFloat x = PAD + (i % COLS) * cw, y = 8 + (i / COLS - gTop) * CELLH;
		if (i == gSel) {
			id path = MSG(id, Class, SEL, CGRect, CGFloat, CGFloat)(CLS("NSBezierPath"), SEL_("bezierPathWithRoundedRect:xRadius:yRadius:"), CGRectMake(x + 4, y + 2, cw - 8, CELLH - 4), 12, 12);
			MSG(void, id, SEL)(gDark ? white(1, 0.14) : white(0, 0.08), SEL_("setFill"));
			MSG(void, id, SEL)(path, SEL_("fill"));
		}
		NSDictionary *r = gResults[i];
		id icon = MSG(id, id, SEL, id)(ws, SEL_("iconForFile:"), r[@"path"]);
		MSG(void, id, SEL, CGRect, CGRect, unsigned long, CGFloat, BOOL, id)(icon, SEL_("drawInRect:fromRect:operation:fraction:respectFlipped:hints:"), CGRectMake(x + (cw - 64) / 2, y + 12, 64, 64), CGRectZero, 2, 1.0, YES, nil);
		NSString *name = r[@"name"]; NSDictionary *ta = @{ @"NSFont": font(12, NO), @"NSColor": ink(0.92) };
		CGSize sz = MSG(CGSize, id, SEL, id)(name, SEL_("sizeWithAttributes:"), ta);
		while (sz.width > cw - 10 && name.length > 2) { name = [[name substringToIndex: name.length - 2] stringByAppendingString: @"\u2026"]; sz = MSG(CGSize, id, SEL, id)(name, SEL_("sizeWithAttributes:"), ta); }
		MSG(void, id, SEL, CGPoint, id)(name, SEL_("drawAtPoint:withAttributes:"), CGPointMake(x + (cw - sz.width) / 2, y + 86), ta);
	}
}
/* the selection moves by d; the rows scroll with it */
static void gridSelect(NSInteger d)
{
	NSInteger n = (NSInteger)gResults.count; if (!n) return;
	gSel = MAX(0, MIN(n - 1, gSel + d));
	if (gSel / COLS < gTop) gTop = gSel / COLS;
	if (gSel / COLS >= gTop + GRIDROWS) gTop = gSel / COLS - GRIDROWS + 1;
	MSG(void, id, SEL, BOOL)(gList, SEL_("setNeedsDisplay:"), YES);
}
static void openChosen(void);
static void listDown(id self, SEL _cmd, id ev)
{
	(void)_cmd;
	CGPoint p = MSG(CGPoint, id, SEL, CGPoint, id)(self, SEL_("convertPoint:fromView:"), MSG(CGPoint, id, SEL)(ev, SEL_("locationInWindow")), nil);
	NSInteger i;
	if (gBrowse) i = p.y < 8 || p.x < PAD || p.x >= W - PAD ? -1 : (gTop + (NSInteger)((p.y - 8) / CELLH)) * COLS + (NSInteger)((p.x - PAD) / ((W - 2 * PAD) / COLS));
	else i = p.y < 12 ? -1 : (NSInteger)((p.y - 12) / PITCH);
	if (i < 0 || i >= (NSInteger)gResults.count) return;
	gSel = i; openChosen();
}
static void listScroll(id self, SEL _cmd, id ev)
{
	(void)self; (void)_cmd;
	CGFloat dy = MSG(CGFloat, id, SEL)(ev, SEL_("scrollingDeltaY"));
	if (!gBrowse || dy == 0) return;
	NSInteger max = MAX(0, ((NSInteger)gResults.count + COLS - 1) / COLS - GRIDROWS);
	gTop = MAX(0, MIN(max, gTop + (dy < 0 ? 1 : -1)));
	MSG(void, id, SEL, BOOL)(gList, SEL_("setNeedsDisplay:"), YES);
}
static void listDraw(id self, SEL _cmd, CGRect dirty)
{
	(void)self; (void)_cmd; (void)dirty;
	NSUInteger n = gBrowse ? 0 : MIN(gResults.count, (NSUInteger)NROWS);
	if (gBrowse) gridDraw();
	id ws = MSG(id, Class, SEL)(CLS("NSWorkspace"), SEL_("sharedWorkspace"));
	for (NSUInteger i = 0; i < n; i++) {
		CGFloat y = 12 + i * PITCH;
		if ((NSInteger)i == gSel) {
			id path = MSG(id, Class, SEL, CGRect, CGFloat, CGFloat)(CLS("NSBezierPath"), SEL_("bezierPathWithRoundedRect:xRadius:yRadius:"), CGRectMake(PAD - 3, y - 1, W - 2 * PAD + 6 - 14, PITCH - 2), 12, 12);
			MSG(void, id, SEL)(gDark ? white(1, 0.14) : white(0, 0.08), SEL_("setFill"));
			MSG(void, id, SEL)(path, SEL_("fill"));
		}
		NSDictionary *r = gResults[i];
		id icon = MSG(id, id, SEL, id)(ws, SEL_("iconForFile:"), r[@"path"]);
		MSG(void, id, SEL, CGRect, CGRect, unsigned long, CGFloat, BOOL, id)(icon, SEL_("drawInRect:fromRect:operation:fraction:respectFlipped:hints:"), CGRectMake(20, y + (PITCH - 32) / 2 - 1, 32, 32), CGRectZero, 2 /* source over */, 1.0, YES, nil);
		BOOL sub = [r[@"sub"] length] > 0;
		NSDictionary *ta = @{ @"NSFont": font(15, NO), @"NSColor": ink(0.92) };
		MSG(void, id, SEL, CGPoint, id)(r[@"name"], SEL_("drawAtPoint:withAttributes:"), CGPointMake(71, y + (sub ? 9 : 18)), ta);	/* NSString (NSStringDrawing) of AppKit */
		if (sub) MSG(void, id, SEL, CGPoint, id)(r[@"sub"], SEL_("drawAtPoint:withAttributes:"), CGPointMake(71, y + 29), @{ @"NSFont": font(12, NO), @"NSColor": ink(0.55) });
	}
	/* the line under the search row */
	MSG(void, id, SEL)(ink(0.12), SEL_("setFill"));
	MSG(void, Class, SEL, CGRect)(CLS("NSBezierPath"), SEL_("fillRect:"), CGRectMake(PAD + 5, 0, W - 2 * (PAD + 5), 1));
}
/* the text of the search field, drawn here in colour: the field itself draws with a clear colour (on pearOS the window server does not apply AppKit's
 * text colour to an alpha-only text image yet: the field's own text came out black on the dark glass) */
static void textDraw(id self, SEL _cmd, CGRect dirty)
{
	(void)self; (void)_cmd; (void)dirty;
	NSString *t = MSG(id, id, SEL)(gField, SEL_("stringValue"));
	id f = font(26, NO);
	if (!t.length) MSG(void, id, SEL, CGPoint, id)(@"Spotlight Search", SEL_("drawAtPoint:withAttributes:"), CGPointMake(2, 1), @{ @"NSFont": f, @"NSColor": ink(gDark ? 0.78 : 0.55) });
	else MSG(void, id, SEL, CGPoint, id)(t, SEL_("drawAtPoint:withAttributes:"), CGPointMake(2, 1), @{ @"NSFont": f, @"NSColor": ink(0.95) });
	CGSize sz = t.length ? MSG(CGSize, id, SEL, id)(t, SEL_("sizeWithAttributes:"), @{ @"NSFont": f }) : CGSizeZero;
	/* the caret is the field's own (its insertion point colour is set in show) */
}

/* the rings of the Mac's capsule, measured at x 700 on the Mac VM 26.7.2 (Light and Dark, the same picture without Spotlight subtracted; research/spotlight/README.md): a black ring of one pixel just outside the glass
 * (alpha 0.87 Dark, 0.30 Light), then white ones on the first two rows of the glass.  The glass shader of the window server darkens those two rows (the pixels there are 0..40 before the ring), so the alphas that
 * give the Mac's final pixels are higher than the Mac's own ring: 0.69 / 0.98 on the first row, 0.12 / 0.90 on the second (Dark / Light), measured on the GPU VM against the Mac, rows 111..113 and 166..168 within 5 levels.
 * A view one point larger than the panel on every side, drawn above the glass; it takes no mouse */
static void rimDraw(id self, SEL _cmd, CGRect dirty)
{
	(void)self; (void)_cmd; (void)dirty; CGRect b = CGRectMake(0, 0, W, gPanelH); CGFloat any = gPanelH > CAP + 1 ? 26 : CAP / 2.0;
	CGRect o = CGRectMake(0.5, 0.5, b.size.width + 1, b.size.height + 1), i = CGRectMake(1.5, 1.5, b.size.width - 1, b.size.height - 1), i2 = CGRectMake(2.5, 2.5, b.size.width - 3, b.size.height - 3);
	id po = MSG(id, Class, SEL, CGRect, CGFloat, CGFloat)(CLS("NSBezierPath"), SEL_("bezierPathWithRoundedRect:xRadius:yRadius:"), o, any + 0.5, any + 0.5), pi = MSG(id, Class, SEL, CGRect, CGFloat, CGFloat)(CLS("NSBezierPath"), SEL_("bezierPathWithRoundedRect:xRadius:yRadius:"), i, any - 0.5, any - 0.5), p2 = MSG(id, Class, SEL, CGRect, CGFloat, CGFloat)(CLS("NSBezierPath"), SEL_("bezierPathWithRoundedRect:xRadius:yRadius:"), i2, any - 1.5, any - 1.5);
	MSG(void, id, SEL)(white(0, gDark ? 0.87 : 0.30), SEL_("setStroke")); MSG(void, id, SEL, CGFloat)(po, SEL_("setLineWidth:"), 1); MSG(void, id, SEL)(po, SEL_("stroke"));
	MSG(void, id, SEL)(white(1, gDark ? 0.69 : 0.98), SEL_("setStroke")); MSG(void, id, SEL, CGFloat)(pi, SEL_("setLineWidth:"), 1); MSG(void, id, SEL)(pi, SEL_("stroke"));
	MSG(void, id, SEL)(white(1, gDark ? 0.12 : 0.90), SEL_("setStroke")); MSG(void, id, SEL, CGFloat)(p2, SEL_("setLineWidth:"), 1); MSG(void, id, SEL)(p2, SEL_("stroke"));
}

/* The soft shadow under the capsule, in a view of its own BELOW the glass (a layer shadow on the panel's layer moved the capsule: an extension block layer in ca_scene.c).  Measured on the Mac (same profile as the rings):
 * the darkening below the capsule's edge is 0.15 of the picture at 1 pixel, 0.083 at 7, 0.035 at 12, 0.01 at 17, none at 22; above the top edge 0.06 at 1 pixel, 0.03 at 4.  The window server's glass shader already
 * gives a symmetrical shadow of about 0.08 (12 levels under and 11 above), so this bitmap adds what is missing: a Gaussian of sigma 7 pixels, the capsule moved 6 pixels down, peak 0.09 in Light and 0.17 in Dark.
 * One bitmap per height and appearance, with the shape of the capsule cut out so that the glass does not blur the shadow into its own colour. */
static CGImageRef gShadowImg[4]; static int gShadowW[4], gShadowH[4]; static BOOL gShadowDark[4];
static CGImageRef shadowImage(int w, int h, BOOL dark)
{
	for (int k = 0; k < 4; k++) if (gShadowImg[k] && gShadowW[k] == w && gShadowH[k] == h && gShadowDark[k] == dark) return gShadowImg[k];
	int ph = h - 2 * SM; double r = ph > CAP + 1 ? 26 : CAP / 2.0, A = dark ? 0.17 : 0.09, sig = 7, oy = 6, hw = W / 2.0, hh = ph / 2.0, cx = SM + hw, cy = SM + hh;
	uint8_t *px = calloc((size_t)w * h, 4); if (!px) return NULL;
	for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
		double dx = fabs(x + 0.5 - cx) - (hw - r), dy = fabs(y + 0.5 - cy) - (hh - r), ex = fabs(x + 0.5 - cx) - (hw - r), ey = fabs(y + 0.5 - cy - oy) - (hh - r);
		double sd = (dx > 0 && dy > 0 ? hypot(dx, dy) : MAX(dx, dy)) - r;		/* signed distance to the capsule (negative inside) */
		double sd2 = (ex > 0 && ey > 0 ? hypot(ex, ey) : MAX(ex, ey)) - r;		/* ... to the capsule moved down */
		double a = A * 0.5 * erfc(sd2 / (sig * M_SQRT2)); a *= fmin(1, fmax(0, sd + 0.5));
		uint8_t *p = px + ((size_t)y * w + x) * 4; p[3] = (uint8_t)lround(a * 255);		/* premultiplied black */
	}
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(px, w, h, 8, (size_t)w * 4, cs, kCGImageAlphaPremultipliedLast); CGImageRef im = c ? CGBitmapContextCreateImage(c) : NULL;
	CGContextRelease(c); CGColorSpaceRelease(cs); free(px);
	int slot = 0; for (int k = 0; k < 4; k++) if (!gShadowImg[k]) { slot = k; break; }
	if (gShadowImg[slot]) CGImageRelease(gShadowImg[slot]); gShadowImg[slot] = im; gShadowW[slot] = w; gShadowH[slot] = h; gShadowDark[slot] = dark; return im;
}
static void shadowDraw(id self, SEL _cmd, CGRect dirty)
{
	(void)self; (void)_cmd; (void)dirty; int w = W + 2 * SM, h = (int)gPanelH + 2 * SM;
	CGImageRef im = shadowImage(w, h, gDark); id gc = MSG(id, Class, SEL)(CLS("NSGraphicsContext"), SEL_("currentContext")); if (!im || !gc) return;
	CGContextRef c = (CGContextRef)MSG(void *, id, SEL)(gc, SEL_("CGContext"));
	CGContextSaveGState(c); CGContextTranslateCTM(c, 0, h); CGContextScaleCTM(c, 1, -1);		/* the view is flipped: the image is upright in an unflipped space */
	CGContextDrawImage(c, CGRectMake(0, 0, w, h), im); CGContextRestoreGState(c);
}
static id hitNo(id self, SEL _cmd, CGPoint p) { (void)self; (void)_cmd; (void)p; return nil; }
static BOOL yes(id self, SEL _cmd) { (void)self; (void)_cmd; return YES; }

static void show(BOOL on);
static void layoutForResults(void)
{
	BOOL any = gResults.count > 0;
	CGRect f = frameFor(any);
	MSG(void, id, SEL, CGRect, BOOL)(gWin, SEL_("setFrame:display:"), f, YES);
	MSG(void, id, SEL, CGRect)(gPanel, SEL_("setFrame:"), CGRectMake(SM, SM, W, f.size.height - 2 * SM));
	MSG(void, id, SEL, CGRect)(gGlass, SEL_("setFrame:"), CGRectMake(0, 0, W, f.size.height - 2 * SM));
	gPanelH = f.size.height - 2 * SM;
	if (gRim) MSG(void, id, SEL, CGRect)(gRim, SEL_("setFrame:"), CGRectMake(SM - 1, SM - 1, W + 2, f.size.height - 2 * SM + 2));
	if (gShadow) { MSG(void, id, SEL, CGRect)(gShadow, SEL_("setFrame:"), CGRectMake(0, 0, f.size.width, f.size.height)); MSG(void, id, SEL, BOOL)(gShadow, SEL_("setNeedsDisplay:"), YES); }
	MSG(void, id, SEL, CGFloat)(gGlass, SEL_("setCornerRadius:"), any ? 26 : CAP / 2.0);
	MSG(void, id, SEL, CGRect)(gField, SEL_("setFrame:"), CGRectMake(60, 14, W - 80, 28));	/* the root is flipped: from the top */
	MSG(void, id, SEL, CGRect)(gText, SEL_("setFrame:"), CGRectMake(58, 12, W - 76, 32));
	MSG(void, id, SEL, BOOL)(gText, SEL_("setNeedsDisplay:"), YES);
	MSG(void, id, SEL, CGRect)(gList, SEL_("setFrame:"), CGRectMake(0, CAP, W, f.size.height - 2 * SM - CAP));
	MSG(void, id, SEL, BOOL)(gList, SEL_("setHidden:"), !any);
	MSG(void, id, SEL, BOOL)(gList, SEL_("setNeedsDisplay:"), YES);
}

/* the field's delegate: text changes and the keys that move or open */
static void textChanged(id self, SEL _cmd, id note)
{
	(void)self; (void)_cmd; (void)note;
	if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight: text \"%s\"\n", [MSG(id, id, SEL)(gField, SEL_("stringValue")) UTF8String]);
	/* "crashlog": the rescue console at once, no Return and no Launch Services (a machine where Spotlight lists but cannot open anything still gets it): the name is written to the trigger FIFO of the
	 * rescue service (iso/overlay/etc-rc.d-wsbsd_rescue), which moves the screen to its text menu.  Nothing is opened through NSWorkspace. */
	{ NSString *typed = [MSG(id, id, SEL)(gField, SEL_("stringValue")) lowercaseString];
	  if ([[typed stringByTrimmingCharactersInSet: [NSCharacterSet whitespaceCharacterSet]] isEqualToString: @"crashlog"]) {
		int fd = open("/var/run/pearos-rescue.trigger", O_WRONLY | O_NONBLOCK);
		if (fd >= 0) { (void)!write(fd, "rescue\n", 7); close(fd); }
		else fprintf(stderr, "Spotlight: crashlog: cannot open the rescue trigger: %s\n", strerror(errno));
		MSG(void, id, SEL, id)(gField, SEL_("setStringValue:"), @"");
		show(NO);
		return;
	} }
	gBrowse = NO; gTop = 0;
	search(MSG(id, id, SEL)(gField, SEL_("stringValue")));
	layoutForResults();
	MSG(void, id, SEL, BOOL)(gText, SEL_("setNeedsDisplay:"), YES);
}
static void openChosen(void)
{
	if (gSel < 0 || gSel >= (NSInteger)gResults.count) return;
	id ws = MSG(id, Class, SEL)(CLS("NSWorkspace"), SEL_("sharedWorkspace"));
	MSG(BOOL, id, SEL, id)(ws, SEL_("openURL:"), [NSURL fileURLWithPath: gResults[gSel][@"path"]]);
	show(NO);
}
static BOOL doCommand(id self, SEL _cmd, id control, id textView, SEL cmd)
{
	(void)self; (void)_cmd; (void)control; (void)textView;
	if (gBrowse) {
		if (cmd == SEL_("moveDown:")) { gridSelect(COLS); return YES; }
		if (cmd == SEL_("moveUp:")) { gridSelect(-COLS); return YES; }
		if (cmd == SEL_("moveRight:")) { gridSelect(1); return YES; }
		if (cmd == SEL_("moveLeft:")) { gridSelect(-1); return YES; }
	}
	if (cmd == SEL_("moveDown:")) { if (gSel + 1 < (NSInteger)MIN(gResults.count, (NSUInteger)NROWS)) gSel++; MSG(void, id, SEL, BOOL)(gList, SEL_("setNeedsDisplay:"), YES); return YES; }
	if (cmd == SEL_("moveUp:")) { if (gSel > 0) gSel--; MSG(void, id, SEL, BOOL)(gList, SEL_("setNeedsDisplay:"), YES); return YES; }
	if (cmd == SEL_("insertNewline:")) { openChosen(); return YES; }
	if (cmd == SEL_("cancelOperation:")) { show(NO); return YES; }
	return NO;
}
/* the panel resigned key: it goes away when Spotlight is no longer the active application (a click in another one, as on the Mac).  On pearOS the panel also resigns key
 * when it grows for the results of the first letter (AppKit, no event of the window server): it takes the key back and the text goes on */
static void resigned(id self, SEL _cmd, id note)
{
	(void)self; (void)_cmd; (void)note;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
		BOOL active = MSG(BOOL, id, SEL)(gApp, SEL_("isActive")), visible = MSG(BOOL, id, SEL)(gWin, SEL_("isVisible")), key = MSG(BOOL, id, SEL)(gWin, SEL_("isKeyWindow"));
		if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight: resigned key: active %d visible %d key %d\n", active, visible, key);
		if (key) return;
		if (active && visible) {
			MSG(void, id, SEL)(gWin, SEL_("makeKeyWindow"));
			/* the field lost its field editor with the key: it edits again, the caret at the end of the text (becoming first responder selects all of it: the next key replaced it) */
			id fr = MSG(id, id, SEL)(gWin, SEL_("firstResponder"));
			if (!fr || ![fr isKindOfClass: CLS("NSTextView")]) {
				MSG(BOOL, id, SEL, id)(gWin, SEL_("makeFirstResponder:"), gField);
				id ed = MSG(id, id, SEL)(gField, SEL_("currentEditor"));
				NSUInteger n = [MSG(id, id, SEL)(gField, SEL_("stringValue")) length];
				if (ed) MSG(void, id, SEL, NSRange)(ed, SEL_("setSelectedRange:"), NSMakeRange(n, 0));
			}
			return;
		}
		show(NO);
	});
}

static void applyInk(void)
{
	id mag = MSG(id, Class, SEL, id, id)(CLS("NSImage"), SEL_("imageWithSystemSymbolName:accessibilityDescription:"), @"magnifyingglass", nil);
	if (mag && gIV) {
		id cfg = MSG(id, Class, SEL, CGFloat, CGFloat)(CLS("NSImageSymbolConfiguration"), SEL_("configurationWithPointSize:weight:"), 24, 0.23);
		id pal = MSG(id, Class, SEL, id)(CLS("NSImageSymbolConfiguration"), SEL_("configurationWithHierarchicalColor:"), ink(0.8));
		if (pal) cfg = MSG(id, id, SEL, id)(cfg, SEL_("configurationByApplyingConfiguration:"), pal);
		id img = MSG(id, id, SEL, id)(mag, SEL_("imageWithSymbolConfiguration:"), cfg); MSG(void, id, SEL, id)(gIV, SEL_("setImage:"), img ?: mag);
		MSG(void, id, SEL, id)(gIV, SEL_("setContentTintColor:"), ink(0.8));
	}
	if (gRim) MSG(void, id, SEL, BOOL)(gRim, SEL_("setNeedsDisplay:"), YES);
	if (gShadow) MSG(void, id, SEL, BOOL)(gShadow, SEL_("setNeedsDisplay:"), YES);
}
static void show(BOOL on)
{
	if (on) { readAppearance(); applyInk(); }
	if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight: show %d\n", (int)on);
	if (on) {
		gBrowse = NO; gTop = 0;
		MSG(void, id, SEL, id)(gField, SEL_("setStringValue:"), @"");
		search(@""); layoutForResults();
		if (!getenv("SPOTLIGHT_NO_ACTIVATE")) MSG(void, id, SEL, BOOL)(gApp, SEL_("activateIgnoringOtherApps:"), YES);
		if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight:   activated\n");
		MSG(void, id, SEL, id)(gWin, SEL_("makeKeyAndOrderFront:"), nil);
		if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight:   ordered front\n");
		MSG(BOOL, id, SEL, id)(gWin, SEL_("makeFirstResponder:"), gField);
		{ id ed = MSG(id, id, SEL)(gField, SEL_("currentEditor")); if (ed) MSG(void, id, SEL, id)(ed, SEL_("setInsertionPointColor:"), gDark ? MSG(id, Class, SEL, CGFloat, CGFloat, CGFloat, CGFloat)(CLS("NSColor"), SEL_("colorWithSRGBRed:green:blue:alpha:"), 0.83, 0.91, 1.0, 1.0) : white(0, 0.85)); }
	} else
		MSG(void, id, SEL, id)(gWin, SEL_("orderOut:"), nil);
}
static BOOL shown(void) { return MSG(BOOL, id, SEL)(gWin, SEL_("isVisible")); }
static void launchpadToggled(id self, SEL _cmd, id note)
{
	(void)self; (void)_cmd; (void)note;
	if (shown() && gBrowse) { show(NO); return; }
	show(YES);
	loadApps();
	gBrowse = YES; gTop = 0; gSel = 0;
	gResults = [[gApps sortedArrayUsingDescriptors: @[ [NSSortDescriptor sortDescriptorWithKey: @"name" ascending: YES selector: @selector(localizedCaseInsensitiveCompare:)] ]] mutableCopy];
	layoutForResults();
}
static void itemClicked(id self, SEL _cmd, id sender) { (void)self; (void)_cmd; (void)sender; show(!shown()); }

/* Command-Space: a listen-only tap of the session (the Mac's Spotlight gets its symbolic hot key from the window server; pearOS' window server gives taps the same keys) */
static CGEventRef onKey(CGEventTapProxy p, CGEventType t, CGEventRef e, void *ref)
{
	(void)p; (void)ref;
	if (getenv("SPOTLIGHT_TRACE")) fprintf(stderr, "Spotlight: key event type %d code %lld flags 0x%llx, window visible %d\n", (int)t, (long long)CGEventGetIntegerValueField(e, kCGKeyboardEventKeycode), (unsigned long long)CGEventGetFlags(e), (int)shown());
	if (getenv("SPOTLIGHT_TRACE")) { id kw = MSG(id, id, SEL)(gApp, SEL_("keyWindow")); id fr = MSG(id, id, SEL)(gWin, SEL_("firstResponder")); fprintf(stderr, "Spotlight:   active %d, key window %s (ours %d), first responder %s\n", (int)MSG(BOOL, id, SEL)(gApp, SEL_("isActive")), kw ? object_getClassName(kw) : "nil", kw == gWin, fr ? object_getClassName(fr) : "nil"); }
	if (t == kCGEventKeyDown && CGEventGetIntegerValueField(e, kCGKeyboardEventKeycode) == 49 && (CGEventGetFlags(e) & SP_FLAG_COMMAND) && !(CGEventGetFlags(e) & (SP_FLAG_CONTROL | SP_FLAG_OPTION)))
		show(!shown());	/* the tap's source is on the main run loop: at once (the main queue was drained only at the next event on pearOS: Spotlight opened late or not at all) */
	/* Escape closes the window.  It is taken here: on pearOS the field editor does not send it to the delegate as cancelOperation: */
	if (t == kCGEventKeyDown && CGEventGetIntegerValueField(e, kCGKeyboardEventKeycode) == 53 && shown()) show(NO);
	return e;
}

extern void *os_log_set_hook(uint8_t level, void (^hook)(uint8_t type, void *msg));
extern char *os_log_copy_message_string(void *msg);

extern int backtrace(void **, int); extern void backtrace_symbols_fd(void *const *, int, int);
static pthread_t gMainThread;
static void dumpstack(int sig) { if (!pthread_equal(pthread_self(), gMainThread)) { pthread_kill(gMainThread, sig); return; } void *f[64]; int n = backtrace(f, 64); fprintf(stderr, "Spotlight: main thread (run loop mode %s):\n", [(__bridge_transfer NSString *)CFRunLoopCopyCurrentMode(CFRunLoopGetMain()) UTF8String] ?: "none"); backtrace_symbols_fd(f, n, 2); }	/* SPOTLIGHT_TRACE: kill -USR1 shows where the main thread is */
static void crashed(int sig) { void *f[64]; int n = backtrace(f, 64); fprintf(stderr, "Spotlight: signal %d, backtrace:\n", sig); backtrace_symbols_fd(f, n, 2); signal(sig, SIG_DFL); raise(sig); }	/* SPOTLIGHT_TRACE: where a crash happens (pearOS keeps no crash reports) */

int main(void)
{
	@autoreleasepool {
		if (getenv("SPOTLIGHT_OSLOG")) os_log_set_hook(2, ^(uint8_t t, void *m) { char *x = os_log_copy_message_string(m); if (x) { fprintf(stderr, "oslog[%u]: %s\n", t, x); free(x); } });	/* pearOS has no logd */
		if (!CLS("NSApplication")) dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY | RTLD_GLOBAL);
		if (!CLS("NSApplication") || !CLS("NSGlassEffectView")) { fprintf(stderr, "Spotlight: AppKit of macOS 26 is needed\n"); return 1; }
		gApp = MSG(id, Class, SEL)(CLS("NSApplication"), SEL_("sharedApplication"));
		MSG(BOOL, id, SEL, long)(gApp, SEL_("setActivationPolicy:"), 1 /* accessory */);
		CGRect sb = CGDisplayBounds(CGMainDisplayID()); if (sb.size.width > 0) { gScreenW = sb.size.width; gScreenH = sb.size.height; }
		gMainThread = pthread_self();
		if (getenv("SPOTLIGHT_TRACE")) { signal(SIGUSR1, dumpstack); signal(SIGBUS, crashed); signal(SIGSEGV, crashed); signal(SIGILL, crashed); }
		loadApps();
		if (getenv("SPOTLIGHT_TRACE")) MSG(id, Class, SEL, unsigned long long, id)(CLS("NSEvent"), SEL_("addLocalMonitorForEventsMatchingMask:handler:"), (1ULL << 10) | (1ULL << 11), ^id(id ev) {	/* the key events that reach NSApplication (the tap sees them earlier) */
			fprintf(stderr, "Spotlight: NSApp event type %d chars \"%s\" window %ld\n", (int)MSG(long, id, SEL)(ev, SEL_("type")), [MSG(id, id, SEL)(ev, SEL_("characters")) UTF8String] ?: "", (long)MSG(long, id, SEL)(ev, SEL_("windowNumber"))); return ev; });

		Class KW = objc_allocateClassPair(CLS("NSWindow"), "SPWindow", 0);		/* a borderless window that takes the keyboard */
		class_addMethod(KW, SEL_("canBecomeKeyWindow"), (IMP)yes, "c@:"); class_addMethod(KW, SEL_("canBecomeMainWindow"), (IMP)yes, "c@:");
		objc_registerClassPair(KW);
		Class LV = objc_allocateClassPair(CLS("NSView"), "SPList", 0);
		class_addMethod(LV, SEL_("drawRect:"), (IMP)listDraw, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}"); class_addMethod(LV, SEL_("isFlipped"), (IMP)yes, "c@:");
		class_addMethod(LV, SEL_("mouseDown:"), (IMP)listDown, "v@:@"); class_addMethod(LV, SEL_("scrollWheel:"), (IMP)listScroll, "v@:@");
		objc_registerClassPair(LV);
		/* the root view is flipped: the search row is measured from the top, so it stays there when the panel grows for the results (on pearOS the layers of a non-flipped
		 * root came out upside down once the panel was taller than the search row: the row at the bottom, the results above it) */
		Class RV = objc_allocateClassPair(CLS("NSView"), "SPRoot", 0);
		class_addMethod(RV, SEL_("isFlipped"), (IMP)yes, "c@:");
		objc_registerClassPair(RV);
		Class RM = objc_allocateClassPair(CLS("NSView"), "SPRim", 0);
		class_addMethod(RM, SEL_("drawRect:"), (IMP)rimDraw, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}"); class_addMethod(RM, SEL_("hitTest:"), (IMP)hitNo, "@@:{CGPoint=dd}"); class_addMethod(RM, SEL_("isFlipped"), (IMP)yes, "c@:");
		objc_registerClassPair(RM);
		Class SH = objc_allocateClassPair(CLS("NSView"), "SPShadow", 0);
		class_addMethod(SH, SEL_("drawRect:"), (IMP)shadowDraw, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}"); class_addMethod(SH, SEL_("hitTest:"), (IMP)hitNo, "@@:{CGPoint=dd}"); class_addMethod(SH, SEL_("isFlipped"), (IMP)yes, "c@:");
		objc_registerClassPair(SH);
		Class TV = objc_allocateClassPair(CLS("NSView"), "SPText", 0);
		class_addMethod(TV, SEL_("drawRect:"), (IMP)textDraw, "v@:{CGRect={CGPoint=dd}{CGSize=dd}}"); class_addMethod(TV, SEL_("isFlipped"), (IMP)yes, "c@:");
		objc_registerClassPair(TV);
		Class DL = objc_allocateClassPair([NSObject class], "SPDelegate", 0);
		class_addMethod(DL, SEL_("controlTextDidChange:"), (IMP)textChanged, "v@:@");
		class_addMethod(DL, SEL_("control:textView:doCommandBySelector:"), (IMP)doCommand, "c@:@@:");
		class_addMethod(DL, SEL_("resigned:"), (IMP)resigned, "v@:@");
		class_addMethod(DL, SEL_("itemClicked:"), (IMP)itemClicked, "v@:@");
		class_addMethod(DL, SEL_("launchpadToggled:"), (IMP)launchpadToggled, "v@:@");
		objc_registerClassPair(DL);
		id del = [DL new];

		CGRect f = frameFor(NO);
		gWin = MSG(id, id, SEL, CGRect, unsigned long, unsigned long, BOOL)([KW alloc], SEL_("initWithContentRect:styleMask:backing:defer:"), f, 0, 2, NO);
		MSG(void, id, SEL, BOOL)(gWin, SEL_("setReleasedWhenClosed:"), NO);
		MSG(void, id, SEL, BOOL)(gWin, SEL_("setOpaque:"), NO);
		MSG(void, id, SEL, BOOL)(gWin, SEL_("setHasShadow:"), NO);
		MSG(void, id, SEL, long)(gWin, SEL_("setLevel:"), 8 /* kCGModalPanelWindowLevel */);
		MSG(void, id, SEL, unsigned long)(gWin, SEL_("setCollectionBehavior:"), (1 << 0) | (1 << 8));
		MSG(void, id, SEL, id)(gWin, SEL_("setBackgroundColor:"), MSG(id, Class, SEL)(CLS("NSColor"), SEL_("clearColor")));
		id outer = MSG(id, id, SEL, CGRect)([RV alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, W + 2 * SM, CAP + 2 * SM));
		MSG(void, id, SEL, BOOL)(outer, SEL_("setWantsLayer:"), YES);
		MSG(void, id, SEL, id)(gWin, SEL_("setContentView:"), outer);
		gShadow = MSG(id, id, SEL, CGRect)([SH alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, W + 2 * SM, CAP + 2 * SM));
		MSG(void, id, SEL, id)(outer, SEL_("addSubview:"), gShadow);
		id root = gPanel = MSG(id, id, SEL, CGRect)([RV alloc], SEL_("initWithFrame:"), CGRectMake(SM, SM, W, CAP));
		MSG(void, id, SEL, BOOL)(root, SEL_("setWantsLayer:"), YES);
		MSG(void, id, SEL, id)(outer, SEL_("addSubview:"), root);
		gGlass = MSG(id, id, SEL, CGRect)([CLS("NSGlassEffectView") alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, W, CAP));
		MSG(void, id, SEL, CGFloat)(gGlass, SEL_("setCornerRadius:"), CAP / 2.0);
		MSG(void, id, SEL, id)(root, SEL_("addSubview:"), gGlass);
		/* the magnifier: the SF Symbol of the search field */
		id mag = MSG(id, Class, SEL, id, id)(CLS("NSImage"), SEL_("imageWithSystemSymbolName:accessibilityDescription:"), @"magnifyingglass", nil);
		id iv = MSG(id, id, SEL, CGRect)([CLS("NSImageView") alloc], SEL_("initWithFrame:"), CGRectMake(20, 15, 26, 26));
		if (mag) { MSG(void, id, SEL, id)(iv, SEL_("setImage:"), mag); MSG(void, id, SEL, id)(iv, SEL_("setSymbolConfiguration:"), MSG(id, Class, SEL, CGFloat, CGFloat)(CLS("NSImageSymbolConfiguration"), SEL_("configurationWithPointSize:weight:"), 19, 0)); }
		gIV = iv; MSG(void, id, SEL, id)(iv, SEL_("setContentTintColor:"), ink(0.65));
		MSG(void, id, SEL, id)(root, SEL_("addSubview:"), iv);
		gField = MSG(id, id, SEL, CGRect)([CLS("NSTextField") alloc], SEL_("initWithFrame:"), CGRectMake(60, 14, W - 80, 28));
		MSG(void, id, SEL, BOOL)(gField, SEL_("setBordered:"), NO);
		MSG(void, id, SEL, BOOL)(gField, SEL_("setDrawsBackground:"), NO);
		MSG(void, id, SEL, long)(gField, SEL_("setFocusRingType:"), 1 /* none */);
		MSG(void, id, SEL, id)(gField, SEL_("setFont:"), font(26, NO));
		MSG(void, id, SEL, id)(gField, SEL_("setTextColor:"), MSG(id, Class, SEL)(CLS("NSColor"), SEL_("clearColor")));	/* drawn by SPText */
		MSG(void, id, SEL, id)(gField, SEL_("setDelegate:"), del);
		MSG(void, id, SEL, id)(root, SEL_("addSubview:"), gField);
		gText = MSG(id, id, SEL, CGRect)([TV alloc], SEL_("initWithFrame:"), CGRectMake(58, 12, W - 76, 32));
		MSG(void, id, SEL, id)(root, SEL_("addSubview:"), gText);
		gList = MSG(id, id, SEL, CGRect)([LV alloc], SEL_("initWithFrame:"), CGRectZero);
		MSG(void, id, SEL, id)(root, SEL_("addSubview:"), gList);
		gRim = MSG(id, id, SEL, CGRect)([RM alloc], SEL_("initWithFrame:"), CGRectMake(SM - 1, SM - 1, W + 2, CAP + 2));
		MSG(void, id, SEL, id)(outer, SEL_("addSubview:"), gRim);
		[[NSNotificationCenter defaultCenter] addObserver: del selector: SEL_("resigned:") name: @"NSWindowDidResignKeyNotification" object: gWin];

		[[NSDistributedNotificationCenter defaultCenter] addObserver: del selector: SEL_("launchpadToggled:") name: @"com.apple.launchpad.toggle" object: nil suspensionBehavior: 4 /* deliver immediately */];
		/* the magnifier of the menu bar is Spotlight's own status item on macOS 26 (Spotlight.app: an NSStatusItem, hosted by ControlCenter like every application's): a click shows or hides the window */
		if (getenv("SPOTLIGHT_ITEM")) {	/* off by default: hosting another process's item still blocks this program at its start (and ControlCenter on the lab VM), 2026-11-29 */
			id item = MSG(id, id, SEL, CGFloat)(MSG(id, Class, SEL)(CLS("NSStatusBar"), SEL_("systemStatusBar")), SEL_("statusItemWithLength:"), -2 /* NSSquareStatusItemLength */);
			id button = MSG(id, id, SEL)(item, SEL_("button"));
			id img = MSG(id, Class, SEL, id, id)(CLS("NSImage"), SEL_("imageWithSystemSymbolName:accessibilityDescription:"), @"magnifyingglass", @"Spotlight");
			if (img) { MSG(void, id, SEL, BOOL)(img, SEL_("setTemplate:"), YES); MSG(void, id, SEL, id)(button, SEL_("setImage:"), img); }
			MSG(void, id, SEL, id)(button, SEL_("setTarget:"), del); MSG(void, id, SEL, SEL)(button, SEL_("setAction:"), SEL_("itemClicked:"));
			MSG(void, id, SEL, id)(item, SEL_("setAutosaveName:"), @"com.apple.Spotlight");
			objc_setAssociatedObject(del, "item", item, OBJC_ASSOCIATION_RETAIN);
		}
		CFMachPortRef tap = CGEventTapCreate(kCGSessionEventTap, kCGHeadInsertEventTap, kCGEventTapOptionListenOnly, CGEventMaskBit(kCGEventKeyDown), onKey, NULL);
		if (tap) CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(NULL, tap, 0), kCFRunLoopCommonModes);
		else fprintf(stderr, "Spotlight: no event tap: Command-Space does not reach this program\n");
		if (getenv("SPOTLIGHT_TOGGLE_TEST")) [NSTimer scheduledTimerWithTimeInterval: atof(getenv("SPOTLIGHT_TOGGLE_TEST")) repeats: YES block: ^(NSTimer *t) { (void)t; show(!shown()); }];	/* debug: show and hide in turn */
		if (getenv("SPOTLIGHT_SHOW")) dispatch_async(dispatch_get_main_queue(), ^{ show(YES); if (getenv("SPOTLIGHT_TYPE")) { MSG(void, id, SEL, id)(gField, SEL_("setStringValue:"), @(getenv("SPOTLIGHT_TYPE"))); textChanged(nil, NULL, nil); } });
		MSG(void, id, SEL)(gApp, SEL_("run"));
	}
	return 0;
}
