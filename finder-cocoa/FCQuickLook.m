/* Quick Look: Space, File > Quick Look (Cmd-Y), File > Slideshow (Opt-Cmd-Y).  Done the way the real Finder does it (docs/development/QUICKLOOK.md has the evidence):
 * Apple's own QLPreviewPanel (QuickLookUI.framework; its UI runs in QuickLookUIService, the panel is the remote's proxy in this process) with the Finder as data source and delegate.
 *   - the responder chain: FIFinderView / the browser controllers answer acceptsPreviewPanelControl: / beginPreviewPanelControl: / endPreviewPanelControl: and hand them to ONE object, TQLPreviewWindowController
 *     (+controller); here FCController does the first and FCQuickLook is the one object;
 *   - numberOfPreviewItemsInPreviewPanel: / previewPanel:previewItemAtIndex: : the selected items (cmdQuickLook: = togglePreviewPanelWithFullScreen:NO: the panel closes when it shows);
 *   - previewPanel:sourceFrameOnScreenForPreviewItem: = the view's globalZoomRectForNode:, previewPanel:transitionImageForPreviewItem:contentRect: = zoomImageForNode:contentRect: (the zoom from and into the icon);
 *   - previewPanel:handleEvent: = quickLookHandleEvent: : a key the panel does not use (the arrows) is sent to the Finder window, which moves its selection; the selection's change updates the panel (updatePreviewPanel).
 * QuickLookUI is loaded by name (dlopen + NSClassFromString): the same source builds on a Mac and on pearOS without the framework's headers. */
#import "FCCommon.h"
#import "FCEntry.h"
#import "FCBrowser.h"
#import <objc/message.h>
#include <dlfcn.h>

/* the panel's methods, declared on NSObject so that no QuickLookUI header is needed */
@interface NSObject (FCQLPanel)
- (void)reloadData;
- (void)refreshCurrentPreviewItem;
- (NSInteger)currentPreviewItemIndex;
- (void)setCurrentPreviewItemIndex:(NSInteger)i;
- (void)setDataSource:(id)d;
- (id)dataSource;
- (void)updateController;
- (id)currentController;
- (BOOL)enterFullScreenMode:(id)screen withOptions:(NSDictionary *)options;
- (void)exitFullScreenModeWithOptions:(NSDictionary *)options;
- (BOOL)isInFullScreenMode;
@end

static NSWindow *FCQLPanel(BOOL create)
{
	static Class C; if (!C) { C = NSClassFromString(@"QLPreviewPanel"); if (!C) { dlopen("/System/Library/Frameworks/QuickLookUI.framework/QuickLookUI", RTLD_NOW); C = NSClassFromString(@"QLPreviewPanel"); } }
	if (!C) return nil;
	if (!create && ![C respondsToSelector: @selector(sharedPreviewPanelExists)] ) return nil;
	if (!create && !((BOOL (*)(id, SEL))objc_msgSend)(C, @selector(sharedPreviewPanelExists))) return nil;
	return ((id (*)(id, SEL))objc_msgSend)(C, @selector(sharedPreviewPanel));
}

void FCShowQuickLook(NSString *path);       /* FCPanels.m: a plain window, for a system without QuickLookUI */

@interface FCQuickLook : NSObject
+ (FCQuickLook *)controller;
- (BOOL)panelIsShowing;
- (BOOL)panelHasControl;
- (void)toggleFullScreen:(BOOL)full;
- (void)updatePreviewPanel;
@end

@implementation FCQuickLook
{ NSWindow *panel; __weak NSWindow *ownerWindow; __weak id<FCContext> owner; NSArray<NSURL *> *items; NSSet<NSString *> *prevSel; NSString *focus; NSString *lastSelection; BOOL controlling; }
+ (FCQuickLook *)controller { static FCQuickLook *c; static dispatch_once_t once; dispatch_once(&once, ^{ c = [FCQuickLook new]; }); return c; }
- (BOOL)panelHasControl { return controlling; }
- (BOOL)panelIsShowing { NSWindow *p = FCQLPanel(NO); return p && p.isVisible; }
/* the Finder window (or the desktop) the panel belongs to: the active view controller of TQLPreviewWindowController.  While the panel is the key window the application's active context is the desktop's (the panel's delegate is not a
 * context), so the one that was active when the panel opened, or the last that was key, is kept */
- (id<FCContext>)context       /* owner is weak: this object lives for the whole process, a strong owner kept a closed browser (and its NSWindow) until the next change of context */
{
	NSWindow *k = NSApp.keyWindow; BOOL inPanel = k && (k == panel || [NSStringFromClass([k class]) hasPrefix: @"QL"]);
	if (!inPanel) owner = [FCController shared].activeContext; else if (!owner) owner = FCTheDesktopView(); return owner;
}
/* with several items selected the panel opens on the one that was selected last (measured on the real Finder: click Beta then Cmd-click Alpha shows Alpha, Alpha then Beta shows Beta, AppleScript select {Alpha, Beta} shows Beta); the list is in the view's order */
- (void)trackSelection
{
	NSArray<NSString *> *sel = [[self context] selectedPaths]; NSSet *now = [NSSet setWithArray: sel]; NSString *added = nil;
	for (NSString *p in sel) if (![prevSel containsObject: p]) added = p;
	if (added) focus = added; else if (![now containsObject: focus]) focus = sel.lastObject;
	prevSel = now;
}
- (void)loadItems
{
	NSMutableArray *a = [NSMutableArray array]; for (NSString *p in [[self context] selectedPaths]) [a addObject: [NSURL fileURLWithPath: p]]; items = a;
}
- (NSInteger)focusIndex { for (NSUInteger i = 0; i < items.count; i++) if ([items[i].path isEqualToString: focus]) return (NSInteger)i; return 0; }
/* what the Finder does on Space and Cmd-Y: close the panel when it is open, else open it on the selection (nothing selected: nothing) */
- (void)toggleFullScreen:(BOOL)full
{
	NSWindow *p = FCQLPanel(YES); if (!p) { FCDebug(@"quicklook: QLPreviewPanel is not available: the plain window"); NSArray *sel = [[self context] selectedPaths]; if (sel.count) FCShowQuickLook(sel[0]); return; }
	if (p.isVisible) { if (full && ![p isInFullScreenMode]) { [p enterFullScreenMode: nil withOptions: nil]; return; } if ([p isInFullScreenMode]) [p exitFullScreenModeWithOptions: nil]; [p orderOut: nil]; return; }
	if (![[self context] selectedPaths].count) return;
	[self loadItems]; FCDebug(@"quicklook: opening on %lu items, full screen %d", (unsigned long)items.count, full);
	if (full) [p enterFullScreenMode: nil withOptions: nil]; else [p makeKeyAndOrderFront: nil];
}

/* a diagnostic (/tmp/finder-debug): QuickLookSupport decides "Preview not permitted." from libsystem_sandbox's sandbox_query_approval_policy_for_path (NULL policy or an error = allowed; docs/development/QUICKLOOK.md) */
static void FCQLDiagnose(NSString *path)
{
	if (access("/tmp/finder-debug", F_OK)) return; int (*q)(const char *, const char *, void **) = dlsym(RTLD_DEFAULT, "sandbox_query_approval_policy_for_path"); void *policy = (void *)0x1; int r = q ? q("file-read-data", path.fileSystemRepresentation, &policy) : -99;
	{ Class C = NSClassFromString(@"NSImage"); SEL sel = NSSelectorFromString(@"imageWithSystemSymbolName:accessibilityDescription:"); NSMutableString *r = [NSMutableString string];
		for (NSString *n in @[ @"square.and.arrow.up", @"xmark.circle", @"xmark.circle.fill", @"arrow.up.left.and.arrow.down.right", @"arrow.up.left.and.arrow.down.right.circle", @"arrow.down.right.and.arrow.up.left", @"arrow.backward", @"arrow.forward", @"square.grid.2x2", @"rotate.left", @"lock.doc", @"pencil.tip.crop.circle", @"info.circle.and.sparkles", @"play.fill", @"chevron.backward" ])
			[r appendFormat: @"%@=%d ", n, [C respondsToSelector: sel] && ((id (*)(id, SEL, id, id))objc_msgSend)(C, sel, n, nil) != nil];
		FCDebug(@"quicklook: symbols resolved: %@", r); }
	int (*gp)(int, int) = dlsym(RTLD_DEFAULT, "getiopolicy_np"), (*sp)(int, int, int) = dlsym(RTLD_DEFAULT, "setiopolicy_np");
	if (gp && sp) { int a = gp(3, 1), b = sp(3, 1, 1), c = gp(3, 1), d = sp(3, 1, 0), e = gp(3, 1); FCDebug(@"quicklook: iopolicy (materialize, thread): get %d, set 1 -> %d, get %d, set 0 -> %d, get %d", a, b, c, d, e); }
	FCDebug(@"quicklook: sandbox_query_approval_policy_for_path(%@) = %d, policy %@; main bundle id %@", path, r, policy == (void *)0x1 ? @"(untouched)" : policy ? [NSString stringWithFormat: @"%p: \"%s\"", policy, (const char *)policy] : @"NULL", NSBundle.mainBundle.bundleIdentifier);
}

/* ---- the panel's controller (the object that has the responder chain's answer) ---- */
/* a debugging aid (/tmp/finder-debug): what AppKit and the window server each say about the panel, written whenever one of them changes */
static void FCQLWatch(NSWindow *w)
{
	if (access("/tmp/finder-debug", F_OK)) return; __weak NSWindow *ww = w; __block NSString *last = @""; __block int n = 0;
	[NSTimer scheduledTimerWithTimeInterval: 0.1 repeats: YES block: ^(NSTimer *t) {
		NSWindow *x = ww; if (!x || ++n > 600) { [t invalidate]; return; }
		int (*main_)(void) = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); int (*isin)(int, uint32_t, uint8_t *) = dlsym(RTLD_DEFAULT, "SLSWindowIsOrderedIn"); uint8_t in = 9; long wn = [[x valueForKey: @"windowNumber"] longValue];
		if (main_ && isin) isin(main_(), (uint32_t)wn, &in);
		NSString *now = [NSString stringWithFormat: @"visible %d, window server ordered in %d, occlusion %@, alpha %.2f", (int)x.isVisible, in, [x valueForKey: @"occlusionState"], [[x valueForKey: @"alphaValue"] doubleValue]];
		if (![now isEqualToString: last]) { FCDebug(@"quicklook: watch %d (0.1 s ticks): panel %ld %@", n, wn, now); last = now; }
	}];
}

- (void)beginPreviewPanelControl:(NSWindow *)p
{
	FCQLWatch(p);
	if ([[[self context] selectedPaths] count]) FCQLDiagnose([[self context] selectedPaths][0]); ownerWindow = [self contextWindow]; panel = p; controlling = YES; [self trackSelection]; [self loadItems]; p.delegate = (id)self; [p setDataSource: self]; FCDebug(@"quicklook: beginPreviewPanelControl, %lu items, current %ld", (unsigned long)items.count, (long)[self focusIndex]);
	[p reloadData]; if (items.count) [p setCurrentPreviewItemIndex: [self focusIndex]];
}
- (void)endPreviewPanelControl:(NSWindow *)p
{
	FCDebug(@"quicklook: endPreviewPanelControl, panel visible %d", (int)p.isVisible); controlling = NO; if (panel == p) panel = nil; items = nil; owner = nil;
	/* the panel ends the control when it closes (QLPreviewPanel's closing block: willClose -> endPreviewPanelControl:, then -[NSWindow close] = orderOut:).  On pearOS the window server was seen to keep the
	 * panel on the screen after AppKit had counted it as hidden (isVisible NO, the window server's SLSWindowIsOrderedIn still 1: AppKit sent no order-out for it, docs/development/QUICKLOOK.md): once the close
	 * had its time the window server's answer is compared with AppKit's and a window that AppKit hides but the window server shows is ordered out through SkyLight (never needed on the Mac). */
	__weak NSWindow *wp = p; __weak NSWindow *ow = ownerWindow; dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		NSWindow *w = wp; if (!w || [[FCQuickLook controller] panelHasControl]) return;
		/* the window that had the key before the panel goes back to being the key window (AppKit does it on the Mac when the panel closes); without it Cmd-Y of the menu bar has no target */
		{ NSWindow *k = NSApp.keyWindow; FCDebug(@"quicklook: after the close the key window is %@, the window of the selection %@", k, ow); if ((!k || [NSStringFromClass([k class]) hasPrefix: @"QL"]) && ow) [ow makeKeyWindow]; }
		if (w.isVisible) return;
		int (*main_)(void) = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); int (*isin)(int, uint32_t, uint8_t *) = dlsym(RTLD_DEFAULT, "SLSWindowIsOrderedIn"); int (*order)(int, uint32_t, int, uint32_t) = dlsym(RTLD_DEFAULT, "SLSOrderWindow");
		long wn = [[w valueForKey: @"windowNumber"] longValue]; uint8_t in = 0; if (!main_ || !isin || !order || wn <= 0 || isin(main_(), (uint32_t)wn, &in) != 0 || !in) return;
		int rc = order(main_(), (uint32_t)wn, 0, 0); FCDebug(@"quicklook: window %ld is hidden for AppKit but ordered in at the window server: SLSOrderWindow out = %d", wn, rc);
	});
}
/* the selection changed (or the key window): the panel shows the new selection, on the item that is the first of it */
- (void)updatePreviewPanel
{
	[self trackSelection];
	if (!controlling || !panel || ![self panelIsShowing]) return;
	NSArray *old = items; [self loadItems]; if ([old isEqualToArray: items]) return;
	[panel reloadData]; if (items.count) [panel setCurrentPreviewItemIndex: [self focusIndex]];
}

/* ---- QLPreviewPanelDataSource ---- */
- (NSInteger)numberOfPreviewItemsInPreviewPanel:(id)p { return (NSInteger)items.count; }
- (id)previewPanel:(id)p previewItemAtIndex:(NSInteger)i { return i >= 0 && i < (NSInteger)items.count ? items[i] : nil; }

/* ---- QLPreviewPanelDelegate ---- */
- (BOOL)previewPanel:(id)p handleEvent:(NSEvent *)e
{
	/* TQLPreviewWindowController: a key down with Command held is checked first (FUN_1004e8294: the panel's own shortcuts), the rest goes to the view controller's quickLookHandleEvent:, which sends it to the window */
	if (e.type != NSEventTypeKeyDown || (e.modifierFlags & NSEventModifierFlagCommand)) return NO;
	NSWindow *w = [self contextWindow]; if (!w) return NO; FCDebug(@"quicklook: handleEvent key %@ -> %@", e.charactersIgnoringModifiers, w); [w sendEvent: e]; return YES;
}
- (NSWindow *)contextWindow
{
	id<FCContext> c = [self context]; if ([c respondsToSelector: @selector(quickLookWindow)]) return [c quickLookWindow]; return nil;
}
- (NSRect)previewPanel:(id)p sourceFrameOnScreenForPreviewItem:(id)item
{
	id<FCContext> c = [self context]; NSString *path = [item respondsToSelector: @selector(path)] ? [item path] : nil;
	if (!path || ![c respondsToSelector: @selector(quickLookScreenFrameForPath:)]) return NSZeroRect;
	NSRect r = [c quickLookScreenFrameForPath: path]; FCDebug(@"quicklook: source frame of %@ = %@", path.lastPathComponent, NSStringFromRect(r)); return r;
}
- (id)previewPanel:(id)p transitionImageForPreviewItem:(id)item contentRect:(NSRect *)cr
{
	id<FCContext> c = [self context]; NSString *path = [item respondsToSelector: @selector(path)] ? [item path] : nil; if (!path) return nil;
	NSImage *im = [c respondsToSelector: @selector(quickLookImageForPath:)] ? [c quickLookImageForPath: path] : nil; if (!im) im = [[NSWorkspace sharedWorkspace] iconForFile: path];
	if (cr && im) *cr = NSMakeRect(0, 0, im.size.width, im.size.height); return im;
}
@end

/* ---- what the application calls ---- */
BOOL FCQuickLookShowing(void) { return [[FCQuickLook controller] panelIsShowing]; }
void FCQuickLookToggle(BOOL fullScreen) { [[FCQuickLook controller] toggleFullScreen: fullScreen]; }
void FCQuickLookUpdate(void) { [[FCQuickLook controller] updatePreviewPanel]; }
BOOL FCQuickLookAccepts(void) { return YES; }
void FCQuickLookBegin(id panel) { [[FCQuickLook controller] beginPreviewPanelControl: panel]; }
void FCQuickLookEnd(id panel) { [[FCQuickLook controller] endPreviewPanelControl: panel]; }

/* Space opens and closes the panel from the Finder's windows and the desktop (the Finder's views do it in keyDown:; one monitor does it for every view here).  With the panel key, Space and Esc are the panel's own. */
void FCQuickLookInstallSpaceKey(void)
{
	[NSEvent addLocalMonitorForEventsMatchingMask: NSEventMaskKeyDown handler: ^NSEvent *(NSEvent *e) {
		if (e.isARepeat || (e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption | NSEventModifierFlagShift))) return e;
		if (![e.charactersIgnoringModifiers isEqualToString: @" "]) return e;
		NSWindow *k = NSApp.keyWindow; if (!k || [NSStringFromClass([k class]) hasPrefix: @"QL"]) return e;
		if ([k.firstResponder isKindOfClass: [NSText class]]) return e;       /* typing a name or a search */
		if (![k.delegate conformsToProtocol: @protocol(FCContext)] && k != FCTheDesktopView().window) return e;
		FCDebug(@"quicklook: Space in %@", k); FCQuickLookToggle(NO); return nil;
	}];
}
id<FCContext> FCQuickLookContext(void) { return [[FCQuickLook controller] panelIsShowing] ? [[FCQuickLook controller] context] : nil; }
