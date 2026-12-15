#import "CCControls.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <spawn.h>
#import <ImageIO/ImageIO.h>
#import <crt_externs.h>
#import "CCDraw.h"
#import "CCPlatform.h"
#include "CCAudio.h"
#import "CCBento.h"
#import "CCChrono.h"
#import "CCPassword.h"

/* ---- catalog (the gallery of the real Edit Controls: categories and suggestions seen on 26.7.2; the sets inside a category are partly guessed) ---- */
static const CCCatalogEntry kCatalog[] = {
	{ CCWifi, "wifi", "Wi-Fi", "Connectivity", "wifi", 2, 1, 0 }, { CCBluetooth, "bluetooth", "Bluetooth", "Connectivity", "bluetooth", 2, 1, 0 }, { CCAirDrop, "airdrop", "AirDrop", "Connectivity", "airdrop", 2, 1, 0 },
	{ CCNowPlaying, "nowplaying", "Now Playing", "Now Playing", "play", 2, 2, 1 }, { CCStageManager, "stage", "Stage Manager", "Desktop & Finder", "stage", 1, 1, 2 },
	{ CCScreenMirroring, "mirror", "Screen Mirroring", "Display & Brightness", "mirror", 1, 1, 3 }, { CCDarkMode, "dark", "Dark Mode", "Display & Brightness", "dark", 1, 1, 3 },
	{ CCScreenshot, "screenshot", "Screenshot", "Screenshot", "camera", 1, 1, 4 }, { CCFocus, "focus", "Focus", "Focus", "moon", 2, 1, 5 },
	{ CCDisplay, "display", "Display", "Display & Brightness", "sun.max", 4, 1, 3 }, { CCSound, "sound", "Sound", "Sounds", "speaker.wave", 4, 1, 6 },
	{ CCAlarm, "alarm", "Alarm", "Clock", "alarm", 1, 1, 7 }, { CCStopwatch, "stopwatch", "Stopwatch", "Clock", "stopwatch", 1, 1, 7 }, { CCTimer, "timer", "Timer", "Clock", "timer", 1, 1, 7 },
	{ CCScene, "scene", "Scene or Accessory", "Home", "lightbulb", 2, 2, 8 }, { CCTileWindows, "tile", "Tile Windows Left & Right", "Desktop & Finder", "tile", 2, 1, 2 },
	{ CCRunShortcut, "shortcut", "Run Shortcut", "Shortcuts", "shortcut", 2, 1, 9 }, { CCVoiceMemo, "voicememo", "Voice Memo", "Voice Memos", "waveform", 1, 1, 10 },
	{ CCQuickNote, "quicknote", "Quick Note", "Notes", "note", 1, 1, 11 }, { CCRecognizeMusic, "shazam", "Recognize Music", "Utilities", "shazam", 2, 1, 12 },
	{ CCScreenSaver, "screensaver", "Start Screen Saver", "Lock Screen", "screensaver", 2, 2, 13 }, { CCKeyboardBrightness, "kbdbright", "Keyboard Brightness", "Keyboards", "keyboard", 4, 1, 3 },
	{ CCLockScreen, "lockscreen", "Lock Screen", "Lock Screen", "lock", 1, 1, 13 }, { CCFastUserSwitching, "fus", "Fast User Switching", "Fast User Switching", "person", 1, 1, 14 },
	{ CCBattery, "battery", "Battery", "Battery", "battery", 2, 1, 15 }, { CCClockMenu, "clock", "Clock", "Clock", "clock", 1, 1, 7 },
	{ CCZoom, "zoom", "Zoom", "Zoom", "zoom", 2, 2, 3 }, { CCTrueTone, "truetone", "True Tone", "Display & Brightness", "truetone", 1, 1, 3 }, { CCNightShift, "nightshift", "Night Shift", "Display & Brightness", "nightshift", 1, 1, 3 },
};
/* the kinds of the descriptors of chronod's database that the catalog above stands for (the others of the database become entries of their own); fallback: offered even without the database (the extensions of ControlCenter itself) */
static const struct { CCKind k; const char *chrono; int fallback; } kChronoOf[] = {
	{ CCAlarm, "com.apple.mobiletimer.control.alarm", 0 }, { CCStopwatch, "com.apple.mobiletimer.control.stopwatch", 0 }, { CCTimer, "com.apple.mobiletimer.control.timer", 0 }, { CCScene, "com.apple.Home.TileControl", 0 },
	{ CCTileWindows, "com.apple.windowmanager.tileTwoUpButton", 1 }, { CCRunShortcut, "ShortcutsControl", 0 }, { CCVoiceMemo, "com.apple.VoiceMemos.RecordWidget.startRecording.button", 0 }, { CCQuickNote, "com.apple.notes.widgetextension.quicknotecontrol", 0 },
	{ CCScreenshot, "com.apple.controls.screenshot.capture-screen", 0 }, { CCScreenSaver, "com.apple.controls.display.screen-saver", 1 }, { CCDarkMode, "com.apple.controls.display.dark-mode", 1 }, { CCTrueTone, "com.apple.controls.display.true-tone", 1 },
	{ CCNightShift, "com.apple.controls.display.night-shift", 1 }, { CCStageManager, "com.apple.windowmanager.stagemanager", 1 }, { CCLockScreen, "com.apple.controls.display.lock", 1 },
};
static CCCatalogEntry *gAllEntries; static size_t gAllN; static CCCatalogEntry *gShown; static size_t gShownN;
static void buildCatalog(void)
{
	if (gAllEntries) return; size_t ns = sizeof kCatalog / sizeof *kCatalog, nd = CCChronoCount();
	gAllEntries = calloc(ns + nd + 1, sizeof *gAllEntries); gShown = calloc(ns + nd + 1, sizeof *gShown); memcpy(gAllEntries, kCatalog, ns * sizeof *kCatalog); gAllN = ns;
	BOOL have = CCChronoAvailable(), fallbackAll = getenv("CC_CHRONO_ALL") != NULL;
	for (size_t i = 0; i < ns; i++) {
		CCCatalogEntry *e = &gAllEntries[i]; int fb = 0; for (size_t q = 0; q < sizeof kChronoOf / sizeof *kChronoOf; q++) if (kChronoOf[q].k == e->kind) { e->chrono = kChronoOf[q].chrono; fb = kChronoOf[q].fallback; }
		BOOL show = !e->chrono || (have ? CCChronoFind(e->chrono) != NULL : fb || fallbackAll); if (show) gShown[gShownN++] = *e;
	}
	for (size_t i = 0; i < nd; i++) {                                                   /* the controls of the database that the catalog does not know: an entry of their own, a button or a toggle of one cell */
		const CCChronoControl *c = CCChronoAt(i); BOOL known = NO; for (size_t q = 0; q < sizeof kChronoOf / sizeof *kChronoOf; q++) if (!strcmp(kChronoOf[q].chrono, c->kind)) known = YES; if (known) continue;
		CCCatalogEntry e = { (CCKind)(CCKindCount + (int)i), c->kind, c->name, strdup([CCChronoCategory(c) UTF8String]), "square.grid.2x2", 1, 1, 0, c->kind };
		gAllEntries[gAllN++] = e; gShown[gShownN++] = e;
	}
}
const CCCatalogEntry *CCCatalog(size_t *n) { buildCatalog(); if (n) *n = gShownN; return gShown; }
const CCCatalogEntry *CCCatalogFor(CCKind k) { buildCatalog(); for (size_t i = 0; i < gAllN; i++) if (gAllEntries[i].kind == k) return &gAllEntries[i]; return NULL; }
const CCCatalogEntry *CCCatalogByChrono(const char *kind) { buildCatalog(); for (size_t i = 0; i < gAllN; i++) if (gAllEntries[i].chrono && !strcmp(gAllEntries[i].chrono, kind)) return &gAllEntries[i]; return NULL; }
BOOL CCCatalogVisible(CCKind k) { buildCatalog(); for (size_t i = 0; i < gShownN; i++) if (gShown[i].kind == k) return YES; return NO; }
/* the groups of the sidebar: the order of the real one, only those that have a control here, then the others */
NSArray<NSString *> *CCCategories(void)
{
	static NSArray *cached; if (cached) return cached; size_t n; const CCCatalogEntry *cat = CCCatalog(&n);
	NSArray *order = @[ @"Battery", @"Clock", @"Connectivity", @"Desktop & Finder", @"Display & Brightness", @"Fast User Switching", @"Focus", @"Home", @"Keyboards", @"Lock Screen", @"Notes", @"Now Playing", @"Screenshot", @"Shortcuts", @"Sounds", @"Utilities", @"Voice Memos", @"Zoom" ];
	NSMutableArray *out = [NSMutableArray arrayWithObject: @"All Controls"]; NSMutableSet *have = [NSMutableSet set]; for (size_t i = 0; i < n; i++) [have addObject: @(cat[i].category)];
	for (NSString *c in order) if ([have containsObject: c]) { [out addObject: c]; [have removeObject: c]; }
	for (NSString *c in [[have allObjects] sortedArrayUsingSelector: @selector(compare:)]) [out addObject: c];
	return cached = out;
}

/* ---- grid: 4 columns, pitch measured on the real panel (x 974 1050 1127 1203, rows every 76, cell 63) ---- */
#define kX0 (974 + CCDX())
static const CGFloat kY0 = 42, kPitchX = 76.33, kPitchY = 76, kCell = 63;
int CCMaxRows(void) { return 8; }
/* the sizes of the controls in the real Edit Controls (the resize handle of a tile snaps between them): toggles are a round button or a pill, sliders half or full width, Now Playing and the big tiles a square */
const CCSize *CCSizesFor(CCKind k, int *n)
{
	static const CCSize display[] = { {1,1}, {2,1}, {4,1} }, toggle[] = { {1,1}, {2,1} }, slider[] = { {2,1}, {4,1} }, square[] = { {1,1}, {2,1}, {2,2} }, fixed[] = { {2,2} }, scene[] = { {1,1}, {2,2} };
	switch (k) {
	case CCDisplay: *n = 3; return display;
	case CCSound: case CCKeyboardBrightness: *n = 2; return slider;
	case CCScreenSaver: *n = 3; return square;
	case CCScene: *n = 2; return scene;
	case CCNowPlaying: case CCZoom: *n = 1; return fixed;
	default: *n = 2; return toggle;
	}
}
CGRect CCCellRect(int col, int row, int w, int h) { return CGRectMake(round(kX0 + col * kPitchX), kY0 + row * kPitchY, round(w * kCell + (w - 1) * (kPitchX - kCell)), h * kCell + (h - 1) * (kPitchY - kCell)); }

@implementation CCControl
- (const CCCatalogEntry *)entry { return CCCatalogFor(_kind); }
- (int)cw { return _w ?: [self entry]->w; }
- (int)ch { return _h ?: [self entry]->h; }
- (CGRect)frame { return CCCellRect(_col, _row, [self cw], [self ch]); }
@end

@implementation CCLayout
{ CCBento *bento; }
+ (instancetype)shared { static CCLayout *l; if (!l) { l = [CCLayout new]; [l load]; } return l; }
- (void)resetDefaults
{
	_controls = [NSMutableArray array];
	static const struct { CCKind k; int c, r; } d[] = { {CCWifi,0,0}, {CCBluetooth,0,1}, {CCAirDrop,0,2}, {CCNowPlaying,2,0}, {CCStageManager,2,2}, {CCScreenMirroring,3,2}, {CCDarkMode,0,3}, {CCScreenshot,1,3}, {CCFocus,2,3}, {CCDisplay,0,4}, {CCSound,0,5} };
	for (size_t i = 0; i < sizeof d / sizeof *d; i++) { CCControl *c = [CCControl new]; c.kind = d[i].k; c.col = d[i].c; c.row = d[i].r; [_controls addObject: c]; }
	if (getenv("CC_LAYOUT") && !strcmp(getenv("CC_LAYOUT"), "real")) {       /* the layout of the real panel captured on the Mac (Solarium captures/27.0-arm64-cc-real), for the side-by-side: kinds the catalog lacks are replaced by the nearest */
		static const struct { CCKind k; int c, r, w, h; } t[] = { {CCWifi,0,0,1,1}, {CCBluetooth,1,0,1,1}, {CCNowPlaying,2,0,2,2}, {CCDarkMode,0,1,1,1}, {CCAlarm,1,1,1,1}, {CCAirDrop,0,2,2,1}, {CCStageManager,2,2,1,1}, {CCScreenMirroring,3,2,1,1},
			{CCStopwatch,0,3,1,1}, {CCScreenshot,1,3,1,1}, {CCFocus,2,3,2,1}, {CCSound,0,4,4,1}, {CCDisplay,1,5,2,1}, {CCScreenSaver,0,6,2,2}, {CCKeyboardBrightness,2,6,2,1}, {CCBattery,2,7,2,1} };
		_controls = [NSMutableArray array];
		for (size_t i = 0; i < sizeof t / sizeof *t; i++) { CCControl *c = [CCControl new]; c.kind = t[i].k; c.col = t[i].c; c.row = t[i].r; const CCCatalogEntry *e = CCCatalogFor(t[i].k); c.w = t[i].w == e->w ? 0 : t[i].w; c.h = t[i].h == e->h ? 0 : t[i].h; [_controls addObject: c]; }
	}
}
- (void)load
{
	[self resetDefaults];
	CCBento *real = getenv("CC_LAYOUT") ? nil : [CCBento load];                    /* the layout of the real Control Center (CC_LAYOUT=real: the test layout below) */
	if (real && real.controls.count) { bento = real; _controls = [real.controls mutableCopy]; return; }
}
- (void)save
{
	if (!bento && !getenv("CC_LAYOUT")) bento = [CCBento blank];       /* a new account: the first change creates the file of the real format */
	if (bento) { [bento saveControls: _controls]; return; }
}
- (int)rows { int m = 0; for (CCControl *c in _controls) m = MAX(m, c.row + [c ch]); return m; }
- (CCControl *)controlAtPoint:(CGPoint)p { for (CCControl *c in _controls) if (CGRectContainsPoint([c frame], p)) return c; return nil; }
- (BOOL)contains:(CCKind)k { for (CCControl *c in _controls) if (c.kind == k) return YES; return NO; }
- (BOOL)fits:(int)col row:(int)row w:(int)w h:(int)h ignoring:(CCControl *)ig
{
	if (col < 0 || row < 0 || col + w > 4 || row + h > CCMaxRows()) return NO;
	for (CCControl *c in _controls) { if (c == ig) continue; if (col < c.col + [c cw] && c.col < col + w && row < c.row + [c ch] && c.row < row + h) return NO; }
	return YES;
}
- (BOOL)add:(CCKind)k atCol:(int)col row:(int)row               /* dropped from the gallery on a cell: the catalog size if it fits there, else the largest size the control offers that does */
{
	const CCCatalogEntry *e = CCCatalogFor(k); if (!e || [self contains: k]) return NO; int n; const CCSize *s = CCSizesFor(k, &n); int w = e->w, h = e->h; BOOL ok = [self fits: col row: row w: w h: h ignoring: nil];
	for (int i = n - 1; !ok && i >= 0; i--) if ([self fits: col row: row w: s[i].w h: s[i].h ignoring: nil]) { w = s[i].w; h = s[i].h; ok = YES; }
	if (!ok) return NO; CCControl *c = [CCControl new]; c.kind = k; c.col = col; c.row = row; c.w = (w == e->w && h == e->h) ? 0 : w; c.h = (w == e->w && h == e->h) ? 0 : h; [_controls addObject: c]; [self save]; return YES;
}
- (BOOL)add:(CCKind)k
{
	const CCCatalogEntry *e = CCCatalogFor(k); if (!e || [self contains: k]) return NO;
	for (int r = 0; r + e->h <= CCMaxRows(); r++) for (int c = 0; c + e->w <= 4; c++) if ([self fits: c row: r w: e->w h: e->h ignoring: nil]) { CCControl *n = [CCControl new]; n.kind = k; n.col = c; n.row = r; [_controls addObject: n]; [self save]; return YES; }
	return NO;
}
- (void)remove:(CCControl *)c { [_controls removeObject: c]; [self save]; }
- (BOOL)moveControl:(CCControl *)c toCol:(int)col row:(int)row
{
	if (![self fits: col row: row w: [c cw] h: [c ch] ignoring: c]) return NO;
	c.col = col; c.row = row; [self save]; return YES;
}
- (BOOL)resizeControl:(CCControl *)c toW:(int)w h:(int)h
{
	int n; const CCSize *s = CCSizesFor(c.kind, &n); BOOL ok = NO; for (int i = 0; i < n; i++) if (s[i].w == w && s[i].h == h) ok = YES;
	if (!ok || ![self fits: c.col row: c.row w: w h: h ignoring: c]) return NO;
	const CCCatalogEntry *e = [c entry]; c.w = (w == e->w && h == e->h) ? 0 : w; c.h = (w == e->w && h == e->h) ? 0 : h; return YES;
}
- (void)commit { [self save]; }
@end

/* the track: measured on the real panel (a full-width Sound: 34..216; Display / Keyboard 36..254; the half-width ones: 38 to 18 before the right end) */
void CCSliderRange(CCControl *c, CGFloat *x0, CGFloat *x1)
{
	CGRect r = [c frame]; BOOL disp = c.kind != CCSound;
	if ([c cw] == 4) { *x0 = r.origin.x + (disp ? 36 : 34); *x1 = r.origin.x + (disp ? 254 : 216); } else { *x0 = r.origin.x + 40; *x1 = r.origin.x + r.size.width - 18; }
}

/* ---- actions ---- */
static void spawn(const char *path, const char *a1, const char *a2, const char *a3) { const char *argv[] = { path, a1, a2, a3, NULL }; pid_t pid; posix_spawn(&pid, path, NULL, NULL, (char *const *)argv, *_NSGetEnviron()); }
static void openApp(const char *name) { spawn("/usr/bin/open", "-a", name, NULL); }
/* CC_NO_SYSTEM_SERVICES=1 (pearOS: the daemons behind CoreWLAN, IOBluetooth, MediaRemote ... do not exist yet, and a call into them never returns while holding dyld's lock): the system frameworks are not loaded and the FreeBSD bindings of CCPlatform answer */
static void *lib(const char *p) { if (getenv("CC_NO_SYSTEM_SERVICES")) return NULL; return dlopen(p, RTLD_LAZY); }
static BOOL prefBool(CFStringRef key, CFStringRef app) { CFPropertyListRef v = CFPreferencesCopyAppValue(key, app); BOOL b = v && CFGetTypeID(v) == CFBooleanGetTypeID() && CFBooleanGetValue(v); if (v) CFRelease(v); return b; }
static void setPrefBool(CFStringRef key, CFStringRef app, BOOL b) { CFPreferencesSetAppValue(key, b ? kCFBooleanTrue : kCFBooleanFalse, app); CFPreferencesAppSynchronize(app); }

/* Focus: the DoNotDisturb framework (private; needs the com.apple.private.donotdisturb.* entitlements of the real ControlCenter, listed in docs/development/CONTROLCENTER-REPLACEMENT.md; without them the XPC call fails with BSServiceConnectionErrorDomain 3).
 * Checked on the Mac VM with a probe signed with those entitlements: take / read / invalidate an assertion works. Client identifier: com.apple.controlcenter.dnd (the real one's, Info.plist DNDClientIdentifier). */
static id dndService(void)
{
	static id svc; if (svc) return svc; lib("/System/Library/PrivateFrameworks/DoNotDisturb.framework/DoNotDisturb"); Class C = NSClassFromString(@"DNDModeAssertionService");
	if (C) svc = ((id (*)(Class, SEL, id))objc_msgSend)(C, sel_registerName("serviceForClientIdentifier:"), @"com.apple.controlcenter.dnd"); return svc;
}
/* pearOS: no DoNotDisturb framework; Focus lives in usernoted (d/bsd/usernoted, protocol WSUserNotificationRequests: setFocus: / focusWithReply:), reached over NSXPC as the earlier Control Center did.  Only one mode (on / off). */
@protocol CCUserNotifications <NSObject>
- (void)registerClientWithInfo:(NSDictionary *)info reply:(void (^)(BOOL ok))reply;
- (void)setFocus:(BOOL)on;
- (void)focusWithReply:(void (^)(BOOL on))reply;
@end
static NSXPCConnection *unConn; static BOOL unFocus;
static id<CCUserNotifications> unDaemon(void)
{
	if (!unConn) {
		unConn = [[NSXPCConnection alloc] initWithMachServiceName: @"com.apple.usernoted" options: 0]; unConn.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol: @protocol(CCUserNotifications)];
		unConn.invalidationHandler = ^{ unConn = nil; }; unConn.interruptionHandler = ^{ unConn = nil; }; [unConn resume];
		[[unConn remoteObjectProxy] registerClientWithInfo: @{ @"bundle": @"com.apple.controlcenter", @"name": @"Control Center", @"role": @"shell" } reply: ^(BOOL ok) { (void)ok; }];
	}
	return [unConn remoteObjectProxyWithErrorHandler: ^(NSError *e) { (void)e; unConn = nil; }];
}
static BOOL haveDND(void) { return dndService() != nil; }
NSString *CCFocusActiveMode(void)           /* the mode identifier of the active assertion, nil when no Focus is on */
{
	if (!haveDND()) {                       /* the question goes to usernoted from a background queue, at most every 2 s and never two at once: the main thread (the panel is drawn on it) must not wait for a daemon that may not run */
		static double last; static BOOL busy; double now = CFAbsoluteTimeGetCurrent();
		if (!busy && now - last > 2) { busy = YES; last = now; dispatch_async(dispatch_get_global_queue(0, 0), ^{ [unDaemon() focusWithReply: ^(BOOL on) { unFocus = on; busy = NO; }]; }); }
		return unFocus ? @"com.apple.donotdisturb.mode.default" : nil;
	}
	id s = dndService(); NSError *e = nil;
	id a = ((id (*)(id, SEL, NSError **))objc_msgSend)(s, sel_registerName("activeModeAssertionWithError:"), &e); if (!a) return nil;
	id d = ((id (*)(id, SEL))objc_msgSend)(a, sel_registerName("details")); return d ? ((id (*)(id, SEL))objc_msgSend)(d, sel_registerName("modeIdentifier")) : nil;
}
void CCFocusSet(NSString *mode)             /* mode nil: turn the active Focus off */
{
	if (!haveDND()) { unFocus = mode != nil; [unDaemon() setFocus: unFocus]; return; }
	id s = dndService(); NSError *e = nil;
	if (!mode) { ((id (*)(id, SEL, NSError **))objc_msgSend)(s, sel_registerName("invalidateActiveModeAssertionWithError:"), &e); return; }
	id life = ((id (*)(Class, SEL))objc_msgSend)(NSClassFromString(@"DNDModeAssertionLifetime"), sel_registerName("lifetimeForUserRequest"));
	id d = ((id (*)(Class, SEL, id, id, id))objc_msgSend)(NSClassFromString(@"DNDModeAssertionDetails"), sel_registerName("userRequestedAssertionDetailsWithIdentifier:modeIdentifier:lifetime:"), @"com.apple.controlcenter.dnd", mode, life);
	((id (*)(id, SEL, id, NSError **))objc_msgSend)(s, sel_registerName("takeModeAssertionWithDetails:error:"), d, &e);
}
NSString *CCFocusName(NSString *mode)
{
	static NSDictionary *n; if (!n) n = @{ @"com.apple.donotdisturb.mode.default": @"Do Not Disturb", @"com.apple.sleep.sleep-mode": @"Sleep", @"com.apple.focus.personal-time": @"Personal", @"com.apple.focus.work": @"Work", @"com.apple.donotdisturb.mode.driving": @"Driving", @"com.apple.focus.reading": @"Reading", @"com.apple.focus.gaming": @"Gaming", @"com.apple.focus.mindfulness": @"Mindfulness", @"com.apple.focus.fitness": @"Fitness" };
	return n[mode] ?: mode;
}
/* Wi-Fi: CoreWLAN (CWWiFiClient.sharedWiFiClient.interface.powerOn / setPower:error:); nil interface on a machine without a Wi-Fi card */
static id wifiInterface(void) { lib("/System/Library/Frameworks/CoreWLAN.framework/CoreWLAN"); Class C = NSClassFromString(@"CWWiFiClient"); id cl = C ? ((id (*)(Class, SEL))objc_msgSend)(C, sel_registerName("sharedWiFiClient")) : nil; return cl ? ((id (*)(id, SEL))objc_msgSend)(cl, sel_registerName("interface")) : nil; }
/* the menu-bar Wi-Fi item's state: connected to a network (CoreWLAN: an SSID; FreeBSD: the wlan interface is up) */
BOOL CCWiFiConnected(void)
{
	id i = wifiInterface(); if (i) return ((id (*)(id, SEL))objc_msgSend)(i, sel_registerName("ssid")) != nil;
	return ccp_wifi_power() == 1;
}
/* Bluetooth: IOBluetooth's preference functions (IOBluetoothPreferenceGetControllerPowerState / ...Set...) */
static int btGet(void) { void *h = lib("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"); int (*f)(void) = h ? dlsym(h, "IOBluetoothPreferenceGetControllerPowerState") : NULL; if (f) return f(); int p = ccp_bluetooth_power(); return p > 0; }
static void btSet(int on) { void *h = lib("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"); void (*f)(int) = h ? dlsym(h, "IOBluetoothPreferenceSetControllerPowerState") : NULL; if (f) f(on); else ccp_bluetooth_set(on); }
/* MediaRemote */
void CCMediaCommand(int cmd) { void *h = lib("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"); int (*f)(int, id) = h ? dlsym(h, "MRMediaRemoteSendCommand") : NULL; if (f) f(cmd, nil); }
static NSString *npTitle, *npArtist; static CGImageRef npArt; static BOOL npPlaying;
NSString *CCNowPlayingTitle(void) { return npTitle; }
NSString *CCNowPlayingArtist(void) { return npArtist; }
CGImageRef CCNowPlayingArtwork(void) { return npArt; }
BOOL CCNowPlayingIsPlaying(void) { return npPlaying; }
void CCNowPlayingStart(void)
{
	void *h = lib("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"); if (!h) return;
	void (*info)(dispatch_queue_t, void (^)(CFDictionaryRef)) = dlsym(h, "MRMediaRemoteGetNowPlayingInfo");
	void (*playing)(dispatch_queue_t, void (^)(Boolean)) = dlsym(h, "MRMediaRemoteGetNowPlayingApplicationIsPlaying");
	if (!info) return;
	[NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) { (void)t;
		info(dispatch_get_main_queue(), ^(CFDictionaryRef d) {
			NSDictionary *n = (__bridge NSDictionary *)d; npTitle = n[@"kMRMediaRemoteNowPlayingInfoTitle"]; npArtist = n[@"kMRMediaRemoteNowPlayingInfoArtist"];
			NSData *art = n[@"kMRMediaRemoteNowPlayingInfoArtworkData"]; if (npArt) { CGImageRelease(npArt); npArt = NULL; }
			if (art) { CGImageSourceRef s = CGImageSourceCreateWithData((__bridge CFDataRef)art, NULL); if (s) { npArt = CGImageSourceCreateImageAtIndex(s, 0, NULL); CFRelease(s); } }
		});
		if (playing) playing(dispatch_get_main_queue(), ^(Boolean p) { npPlaying = p; });
	}];
}
/* brightness: DisplayServices; volume: CoreAudio default output device */
static double sliderGetSlow(CCKind k)
{
	if (k == CCDisplay) { void *h = lib("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"); int (*f)(uint32_t, float *) = h ? dlsym(h, "DisplayServicesGetBrightness") : NULL; float v = 0; if (f && f(CGMainDisplayID(), &v) == 0) return v; }
	if (k != CCDisplay && k != CCKeyboardBrightness) { double v; if (ccaudio_volume_get(&v)) return v; }                                             /* CoreAudio's default output */
	{ double v = k == CCDisplay ? ccp_brightness_get() : k == CCKeyboardBrightness ? ccp_kbd_get() : ccp_volume_get(); if (v >= 0) return v; }       /* FreeBSD: backlight(8) / ACPI, clevo_dchu, mixer(8) without CoreAudio */
	NSNumber *n = [[NSUserDefaults standardUserDefaults] objectForKey: k == CCDisplay ? @"pearos.cc.display" : @"pearos.cc.sound"]; return n ? n.doubleValue : 0;
}
void CCSliderSet(CCKind k, double v)
{
	if (k == CCDisplay) { void *h = lib("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"); int (*f)(uint32_t, float) = h ? dlsym(h, "DisplayServicesSetBrightness") : NULL; if (f) f(CGMainDisplayID(), (float)v); }
	if (k == CCDisplay) ccp_brightness_set(v); else if (k == CCKeyboardBrightness) ccp_kbd_set(v); else if (!ccaudio_volume_set(v)) ccp_volume_set(v);
	[[NSUserDefaults standardUserDefaults] setObject: @(v) forKey: k == CCDisplay ? @"pearos.cc.display" : @"pearos.cc.sound"];
}
static NSString *stateTextSlow(CCKind k)
{
	switch (k) {
	case CCWifi: { id i = wifiInterface(); if (!i) return ccp_wifi_power() > 0 ? @"On" : @"Off"; return ((BOOL (*)(id, SEL))objc_msgSend)(i, sel_registerName("powerOn")) ? @"On" : @"Off"; }
	case CCBluetooth: return btGet() ? @"On" : @"Off";
	case CCAirDrop: { CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("DiscoverableMode"), CFSTR("com.apple.sharingd")); NSString *s = v ? (__bridge_transfer NSString *)v : @"Off"; return [s isEqual: @"Off"] ? @"Off" : s; }
	case CCFocus: { NSString *m = CCFocusActiveMode(); return m ? CCFocusName(m) : nil; }
	default: return nil;
	}
}
BOOL CCIsOn(CCKind k)
{
	switch (k) {
	case CCDarkMode: return CCDarkTheme();
	case CCStageManager: return prefBool(CFSTR("GloballyEnabled"), CFSTR("com.apple.WindowManager"));
	case CCWifi: case CCBluetooth: case CCAirDrop: return [CCStateText(k) isEqual: @"On"] || ([CCStateText(k) length] && ![CCStateText(k) isEqual: @"Off"]);
	case CCFocus: return [CCStateText(k) length] > 0;
	default: return NO;
	}
}
void CCPerform(CCKind k)
{
	switch (k) {
	case CCDarkMode: CCSetDarkTheme(!CCDarkTheme()); break;
	case CCStageManager: setPrefBool(CFSTR("GloballyEnabled"), CFSTR("com.apple.WindowManager"), !CCIsOn(k)); break;       /* the Dock/WindowManager picks the preference up on its notification (TODO(verify)) */
	case CCWifi: { id i = wifiInterface(); if (!i) { ccp_wifi_set(!CCIsOn(k)); break; } { NSError *e = nil; ((BOOL (*)(id, SEL, BOOL, NSError **))objc_msgSend)(i, sel_registerName("setPower:error:"), !CCIsOn(k), &e); } break; }
	case CCBluetooth: btSet(!btGet()); break;
	case CCAirDrop: CFPreferencesSetAppValue(CFSTR("DiscoverableMode"), CCIsOn(k) ? CFSTR("Off") : CFSTR("Contacts Only"), CFSTR("com.apple.sharingd")); CFPreferencesAppSynchronize(CFSTR("com.apple.sharingd")); break;
	case CCFocus: CCFocusSet(CCIsOn(k) ? nil : @"com.apple.donotdisturb.mode.default"); break;
	case CCScreenshot: openApp("Screenshot"); break;
	case CCScreenMirroring: spawn("/usr/bin/open", "x-apple.systempreferences:com.apple.Displays-Settings.extension", NULL, NULL); break;
	case CCAlarm: case CCStopwatch: case CCTimer: case CCClockMenu: openApp("Clock"); break;
	case CCVoiceMemo: openApp("Voice Memos"); break;
	case CCQuickNote: openApp("Notes"); break;
	case CCRecognizeMusic: openApp("Shazam"); break;
	case CCScreenSaver: openApp("ScreenSaverEngine"); break;
	case CCRunShortcut: openApp("Shortcuts"); break;
	case CCLockScreen: { void *h = lib("/System/Library/PrivateFrameworks/login.framework/login"); void (*f)(void) = h ? dlsym(h, "SACLockScreenImmediate") : NULL; if (f) f(); break; }
	case CCNowPlaying: CCMediaCommand(2); break;
	default: break;
	}
}

/* ---- detail pages ---- */
@implementation CCRow
+ (instancetype)row:(CCRowType)t title:(NSString *)s on:(BOOL)on action:(void (^)(void))a { CCRow *r = [CCRow new]; r.type = t; r.title = s; r.on = on; r.action = a; return r; }
@end
void CCOpenSettings(NSString *pane) { spawn("/usr/bin/open", [[@"x-apple.systempreferences:" stringByAppendingString: pane] UTF8String], NULL, NULL); }

/* ---- lists inside the pages ---- */
/* CoreAudio through dlsym (without it: /dev/sndstat through CCPlatform) */
typedef struct { uint32_t selector, scope, element; } CCAddr;
static NSArray *audioOutputs(uint32_t *current)       /* [{id, name}] ; *current = the default output device id (0 unknown) */
{
	void *h = ccaudio_framework(); if (!h) return nil;
	int (*size)(uint32_t, const CCAddr *, uint32_t, const void *, uint32_t *) = dlsym(h, "AudioObjectGetPropertyDataSize");
	int (*get)(uint32_t, const CCAddr *, uint32_t, const void *, uint32_t *, void *) = dlsym(h, "AudioObjectGetPropertyData"); if (!size || !get) return nil;
	CCAddr devs = { 'dev#', 'glob', 0 }, def = { 'dOut', 'glob', 0 }, name = { 'lnam', 'glob', 0 }, streams = { 'stm#', 'outp', 0 };
	uint32_t n = 0; if (size(1, &devs, 0, NULL, &n) != 0 || !n) return @[]; uint32_t *ids = malloc(n); if (get(1, &devs, 0, NULL, &n, ids) != 0) { free(ids); return @[]; }
	if (current) { uint32_t d = 0, ds = sizeof d; get(1, &def, 0, NULL, &ds, &d); *current = d; }
	NSMutableArray *out = [NSMutableArray array];
	for (uint32_t i = 0; i < n / sizeof *ids; i++) { uint32_t sn = 0; if (size(ids[i], &streams, 0, NULL, &sn) != 0 || !sn) continue; CFStringRef nm = NULL; uint32_t ns = sizeof nm; get(ids[i], &name, 0, NULL, &ns, &nm); [out addObject: @{ @"id": @(ids[i]), @"name": nm ? (__bridge_transfer NSString *)nm : @"Output" }]; }
	free(ids); return out;
}
static void audioSetDefault(uint32_t dev) { void *h = ccaudio_framework(); int (*set)(uint32_t, const CCAddr *, uint32_t, const void *, uint32_t, const void *) = h ? dlsym(h, "AudioObjectSetPropertyData") : NULL; CCAddr def = { 'dOut', 'glob', 0 }; if (set) set(1, &def, 0, NULL, sizeof dev, &dev); }
static NSArray<CCRow *> *soundRows(void)
{
	NSMutableArray *rows = [NSMutableArray arrayWithObject: [CCRow row: CCRowHeader title: @"Output" on: NO action: nil]];
	uint32_t cur = 0; NSArray *outs = audioOutputs(&cur);
	if (outs) for (NSDictionary *d in outs) { uint32_t i = [d[@"id"] unsignedIntValue]; [rows addObject: [CCRow row: CCRowRadio title: d[@"name"] on: i == cur action: ^{ audioSetDefault(i); }]]; }
	else { char nm[16][64]; int dflt = -1, n = ccp_sound_list(nm, 16, &dflt); for (int i = 0; i < n; i++) { int k = i; [rows addObject: [CCRow row: CCRowRadio title: [NSString stringWithUTF8String: nm[i]] on: i == dflt action: ^{ ccp_sound_set(k); }]]; } }
	[rows addObject: [CCRow row: CCRowLink title: @"Sound Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.Sound-Settings.extension"); }]]; return rows;
}
/* Joining a network from the page: CoreWLAN's -[CWInterface associateToNetwork:password:error:] (airportd answers; a remembered network joins without a password).  A network that needs a password
 * the system does not have comes back with an error: the page then opens the Wi-Fi settings, where the password is typed (the real page asks in a sheet of its own: not drawn here). */
static BOOL wifiNetworkSecured(id net) { return ((BOOL (*)(id, SEL, long))objc_msgSend)(net, sel_registerName("supportsSecurity:"), 0 /* kCWSecurityNone */) ? NO : YES; }
BOOL CCWiFiJoin(id iface, id net, NSString *password, NSError **error)
{
	if (!iface || !net) return NO;
	return ((BOOL (*)(id, SEL, id, id, NSError **))objc_msgSend)(iface, sel_registerName("associateToNetwork:password:error:"), net, password, error);
}
/* A network that needs a password: ask in our panel, join with the answer; CoreWLAN reports a wrong password (the panel comes back with the reason), wpa_supplicant only accepts the configuration, so
 * on FreeBSD the panel is not shown again (join returns 1 when wpa_supplicant took it, 0 when the passphrase is not a WPA one: then it asks again). */
static void CCWiFiAskAndJoin(id iface, id net, NSString *ssid, NSString *problem)
{
	CCAskWiFiPassword(ssid, problem, ^(NSString *pw) { if (!pw) return;
		dispatch_async(dispatch_get_global_queue(0, 0), ^{ NSError *err = nil; if (!CCWiFiJoin(iface, net, pw, &err)) { NSString *m = err.localizedDescription ?: @"The password is incorrect.";
			dispatch_async(dispatch_get_main_queue(), ^{ CCWiFiAskAndJoin(iface, net, ssid, m); }); } }); });
}
static void CCWiFiAskAndJoinBSD(NSString *ssid, int secured, NSString *problem)
{
	CCAskWiFiPassword(ssid, problem, ^(NSString *pw) { if (!pw) return;
		dispatch_async(dispatch_get_global_queue(0, 0), ^{ if (ccp_wifi_join([ssid UTF8String], [pw UTF8String], secured) != 1)
			dispatch_async(dispatch_get_main_queue(), ^{ CCWiFiAskAndJoinBSD(ssid, secured, @"Could not join. A WPA password has 8 to 63 characters."); }); }); });
}
static NSSet *wifiKnownSSIDs(id iface)
{
	NSMutableSet *known = [NSMutableSet set]; id cfg = ((id (*)(id, SEL))objc_msgSend)(iface, sel_registerName("configuration"));
	id profiles = cfg ? ((id (*)(id, SEL))objc_msgSend)(cfg, sel_registerName("networkProfiles")) : nil;
	for (id p in profiles) { NSString *s = ((id (*)(id, SEL))objc_msgSend)(p, sel_registerName("ssid")); if (s) [known addObject: s]; }
	return known;
}
static NSArray<CCRow *> *wifiRows(void)
{
	NSMutableArray *rows = [NSMutableArray arrayWithObject: [CCRow row: CCRowSwitch title: @"Wi-Fi" on: CCIsOn(CCWifi) action: ^{ CCPerform(CCWifi); }]];
	if (CCIsOn(CCWifi)) {
		id i = wifiInterface(); NSString *cur = i ? ((id (*)(id, SEL))objc_msgSend)(i, sel_registerName("ssid")) : nil;
		if (i) {
			NSError *e = nil; NSSet *nets = ((id (*)(id, SEL, id, NSError **))objc_msgSend)(i, sel_registerName("scanForNetworksWithName:error:"), nil, &e), *known = wifiKnownSSIDs(i);
			NSMutableArray *kn = [NSMutableArray array], *ot = [NSMutableArray array]; NSMutableSet *seen = [NSMutableSet set];
			NSArray *byStrength = [[nets allObjects] sortedArrayUsingComparator: ^NSComparisonResult(id a, id b) { long x = ((long (*)(id, SEL))objc_msgSend)(a, sel_registerName("rssiValue")), y = ((long (*)(id, SEL))objc_msgSend)(b, sel_registerName("rssiValue")); return x > y ? NSOrderedAscending : x < y ? NSOrderedDescending : NSOrderedSame; }];
			for (id n in byStrength) { NSString *s = ((id (*)(id, SEL))objc_msgSend)(n, sel_registerName("ssid")); if (!s.length || [seen containsObject: s]) continue; [seen addObject: s]; [([known containsObject: s] ? kn : ot) addObject: n]; }
			void (^add)(NSArray *, NSString *) = ^(NSArray *list, NSString *header) {
				if (!list.count) return; [rows addObject: [CCRow row: CCRowHeader title: header on: NO action: nil]];
				for (id n in list) { if (rows.count >= 10) break; NSString *s = ((id (*)(id, SEL))objc_msgSend)(n, sel_registerName("ssid")); BOOL known_ = [known containsObject: s], secured = wifiNetworkSecured(n);
					[rows addObject: [CCRow row: CCRowRadio title: s on: [s isEqual: cur] action: ^{
						if ([s isEqual: cur]) return;
						dispatch_async(dispatch_get_global_queue(0, 0), ^{ NSError *err = nil; if (!CCWiFiJoin(i, n, nil, &err) && (secured && !known_)) dispatch_async(dispatch_get_main_queue(), ^{ CCWiFiAskAndJoin(i, n, s, nil); }); });
					}]]; }
			};
			add(kn, @"Known Network"); add(ot, @"Other Networks");
		} else {
			[rows addObject: [CCRow row: CCRowHeader title: @"Other Networks" on: NO action: nil]];
			char nm[16][64]; int sec[16]; int n = ccp_wifi_scan_ex(nm, sec, 8);      /* FreeBSD: wpa_supplicant joins (ccp_wifi_join); a network that needs a passphrase opens the settings */
			for (int k = 0; k < n; k++) { NSString *s = [NSString stringWithUTF8String: nm[k]]; int sc = sec[k];
				[rows addObject: [CCRow row: CCRowRadio title: s on: NO action: ^{ dispatch_async(dispatch_get_global_queue(0, 0), ^{ if (ccp_wifi_join([s UTF8String], NULL, sc) == -2) dispatch_async(dispatch_get_main_queue(), ^{ CCWiFiAskAndJoinBSD(s, sc, nil); }); }); }]]; }
		}
	}
	[rows addObject: [CCRow row: CCRowLink title: @"Wi-Fi Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.wifi-settings-extension"); }]]; return rows;
}
static NSArray<CCRow *> *bluetoothRows(void)
{
	NSMutableArray *rows = [NSMutableArray arrayWithObject: [CCRow row: CCRowSwitch title: @"Bluetooth" on: CCIsOn(CCBluetooth) action: ^{ CCPerform(CCBluetooth); }]];
	if (CCIsOn(CCBluetooth)) {
		lib("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"); Class D = NSClassFromString(@"IOBluetoothDevice");
		NSArray *paired = D ? ((id (*)(Class, SEL))objc_msgSend)(D, sel_registerName("pairedDevices")) : nil;
		for (id d in paired) { if (rows.count >= 8) break; NSString *nm = ((id (*)(id, SEL))objc_msgSend)(d, sel_registerName("name")); BOOL on = ((BOOL (*)(id, SEL))objc_msgSend)(d, sel_registerName("isConnected"));
			[rows addObject: [CCRow row: CCRowRadio title: nm ?: @"Device" on: on action: ^{ if (on) ((int (*)(id, SEL))objc_msgSend)(d, sel_registerName("closeConnection")); else ((int (*)(id, SEL))objc_msgSend)(d, sel_registerName("openConnection")); }]]; }
	}
	if (CCIsOn(CCBluetooth) && rows.count == 1 && !NSClassFromString(@"IOBluetoothDevice")) {      /* FreeBSD without IOBluetooth: the paired devices of hcsecd.conf, listed (a click connects or disconnects through hccontrol) */
		char nm[16][64]; int n = ccp_bluetooth_devices(nm, 7); if (n) [rows addObject: [CCRow row: CCRowHeader title: @"My Devices" on: NO action: nil]];
		char ad[16][18]; ccp_bluetooth_devices_ex(nm, ad, 7);      /* a row is on when hccontrol lists a link to the device; a click opens or closes the link (off the main thread) */
		for (int k = 0; k < n; k++) { NSString *addr = [NSString stringWithUTF8String: ad[k]]; BOOL on = ad[k][0] && ccp_bluetooth_connected(ad[k]) > 0;
			[rows addObject: [CCRow row: CCRowRadio title: [NSString stringWithUTF8String: nm[k]] on: on action: ^{ if (!addr.length) { CCOpenSettings(@"com.apple.BluetoothSettings"); return; }
				dispatch_async(dispatch_get_global_queue(0, 0), ^{ ccp_bluetooth_connect([addr UTF8String], !on); }); }]]; }
	}
	[rows addObject: [CCRow row: CCRowLink title: @"Bluetooth Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.BluetoothSettings"); }]]; return rows;
}
/* Focus modes: DNDModeConfigurationService (same client identifier and entitlements as the assertion service) */
static NSArray<CCRow *> *focusRows(void)
{
	NSString *cur = CCFocusActiveMode(); NSMutableArray *rows = [NSMutableArray arrayWithObject: [CCRow row: CCRowHeader title: @"Focus" on: NO action: nil]]; NSMutableArray *ids = [NSMutableArray array];
	lib("/System/Library/PrivateFrameworks/DoNotDisturb.framework/DoNotDisturb"); Class S = NSClassFromString(@"DNDModeConfigurationService");
	if (S) { id svc = ((id (*)(Class, SEL, id))objc_msgSend)(S, sel_registerName("serviceForClientIdentifier:"), @"com.apple.controlcenter.dnd"); NSError *e = nil; NSArray *cfgs = svc ? ((id (*)(id, SEL, NSError **))objc_msgSend)(svc, sel_registerName("modeConfigurationsReturningError:"), &e) : nil;
		for (id cfg in ([cfgs isKindOfClass: [NSDictionary class]] ? [(NSDictionary *)cfgs allValues] : cfgs)) { id m = ((id (*)(id, SEL))objc_msgSend)(cfg, sel_registerName("mode")); NSString *mid = ((id (*)(id, SEL))objc_msgSend)(m, sel_registerName("modeIdentifier")), *nm = ((id (*)(id, SEL))objc_msgSend)(m, sel_registerName("name")); if (mid && nm && rows.count < 9) { [ids addObject: mid]; NSString *mm = mid; [rows addObject: [CCRow row: CCRowRadio title: nm on: [cur isEqual: mid] action: ^{ CCFocusSet([cur isEqual: mm] ? nil : mm); }]]; } } }
	if (!ids.count) for (NSString *m in @[ @"com.apple.donotdisturb.mode.default", @"com.apple.sleep.sleep-mode", @"com.apple.focus.personal-time", @"com.apple.focus.work" ]) [rows addObject: [CCRow row: CCRowRadio title: CCFocusName(m) on: [cur isEqual: m] action: ^{ CCFocusSet([cur isEqual: m] ? nil : m); }]];
	[rows addObject: [CCRow row: CCRowLink title: @"Focus Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.Focus-Settings.extension"); }]]; return rows;
}
NSArray<CCRow *> *CCPageRows(CCKind k)
{
	switch (k) {
	case CCWifi: return wifiRows();
	case CCBluetooth: return bluetoothRows();
	case CCAirDrop: {
		NSString *m = CCStateText(CCAirDrop); void (^set)(NSString *) = ^(NSString *v) { CFPreferencesSetAppValue(CFSTR("DiscoverableMode"), (__bridge CFStringRef)v, CFSTR("com.apple.sharingd")); CFPreferencesAppSynchronize(CFSTR("com.apple.sharingd")); };
		return @[ [CCRow row: CCRowHeader title: @"AirDrop" on: NO action: nil], [CCRow row: CCRowRadio title: @"Contacts Only" on: [m isEqual: @"Contacts Only"] action: ^{ set(@"Contacts Only"); }],
			[CCRow row: CCRowRadio title: @"Everyone for 10 Minutes" on: [m isEqual: @"Everyone"] action: ^{ set(@"Everyone"); }], [CCRow row: CCRowLink title: @"AirDrop Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.Sharing-Settings.extension"); }] ]; }
	case CCFocus: return focusRows();
	case CCSound: return soundRows();
	case CCDisplay: return @[ [CCRow row: CCRowHeader title: @"Display" on: NO action: nil], [CCRow row: CCRowSwitch title: @"Dark Mode" on: CCDarkTheme() action: ^{ CCPerform(CCDarkMode); }], [CCRow row: CCRowLink title: @"Display Settings…" on: NO action: ^{ CCOpenSettings(@"com.apple.Displays-Settings.extension"); }] ];
	default: return nil;
	}
}

/* The state of a control is asked of a system service (CoreWLAN, IOBluetooth, CoreAudio, DisplayServices ...) that may be slow or not there at all (pearOS has none of them yet: the call then never returns): the panel is drawn from the last answer and the question is asked on a background queue, one at a time per control, so a missing service can never hold the panel back. */
static NSMutableDictionary *sCache; static NSMutableSet *sBusy; static dispatch_queue_t sQ; static NSLock *sLock;
static id cached(NSString *key, id (^ask)(void))
{
	static dispatch_once_t once; dispatch_once(&once, ^{ sCache = [NSMutableDictionary dictionary]; sBusy = [NSMutableSet set]; sLock = [NSLock new]; sQ = dispatch_queue_create("cc.state", DISPATCH_QUEUE_CONCURRENT); });
	[sLock lock]; id v = sCache[key]; BOOL busy = [sBusy containsObject: key]; if (!busy) [sBusy addObject: key]; [sLock unlock];
	if (!busy) dispatch_async(sQ, ^{ id r = ask(); [sLock lock]; if (r) sCache[key] = r; else [sCache removeObjectForKey: key]; [sBusy removeObject: key]; [sLock unlock]; });
	return v;
}
NSString *CCStateText(CCKind k) { return cached([NSString stringWithFormat: @"s%d", (int)k], ^id{ return stateTextSlow(k); }); }
double CCSliderGet(CCKind k) { NSNumber *n = cached([NSString stringWithFormat: @"v%d", (int)k], ^id{ return @(sliderGetSlow(k)); }); return n ? n.doubleValue : 0; }
