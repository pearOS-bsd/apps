#import "DockController.h"
#import "DockView.h"
#import "DockWallpaper.h"
#import "DockHover.h"
#import "DockMagnify.h"
#import "DockBounce.h"
#import "DockInput.h"
#import "DockServer.h"
#import "DockMinimize.h"
#import "DockNotify.h"
#import "SkyLightAPI.h"
#import "layout/dock_layout.h"
/* the display changed (a VM window resized, a monitor plugged): CoreGraphics calls this once with kCGDisplayBeginConfigurationFlag, then with what changed; the Dock lays itself out again on the
 * new bounds, as the real one does (it registers a display reconfiguration callback; it is not restarted) */
@interface DockController ()
- (void)displayChanged;
@end
static void DockDisplayReconfigured(CGDirectDisplayID display, CGDisplayChangeSummaryFlags flags, void *ctx)
{
	(void)display;
	if (flags & kCGDisplayBeginConfigurationFlag) return;
	DockController *c = (__bridge DockController *)ctx;
	dispatch_async(dispatch_get_main_queue(), ^{ [c displayChanged]; });
}
@implementation DockController
{ DockWindow *win, *wall; DockMagnify *magnify; DockHover *hover; DockInput *input; NSTimer *refresh; NSString *signature; }
- (NSString *)runtimeSignature { NSMutableString *s = [NSMutableString string]; [s appendFormat: @"%@|%@|", _prefs.values[@"orientation"], _prefs.values[@"tilesize"]]; for (DockTile *t in _model.tiles) [s appendFormat: @"%@|%d|%@;", t.path, t.running, t.badge]; return s; }
- (id)hoverObject { return hover; }
- (void)start
{
	_display = [DockWindow mainDisplayBounds];
	_prefs = [[DockPrefs alloc] initFromPreferences]; [_prefs readSystemKeys];
	_model = [[DockModel alloc] initWithPrefs: _prefs displayBounds: _display];
	win = [[DockWindow alloc] initWithFrame: _display level: 20];
	wall = [[DockWindow alloc] initWithFrame: _display level: -2147483624 options: 1];       /* created second, like the real Dock */
	[win setTrustedForObscuring]; [win orderIn]; [wall orderIn];
	[wall setRootLayer: DockWallpaperLayer(_display.size)];
	_root = DockBuildLayers(_model, _display.size); [win setRootLayer: _root];
	/* the full-screen windows take the pointer only where the Dock is (the bar with its magnified icons): the rest of the screen belongs to the applications below (SLSSetWindowEventShape) */
	CGDisplayRegisterReconfigurationCallback(DockDisplayReconfigured, (__bridge void *)self);
	[win setEventRect: CGRectInset(_model.hitRect, 0, -2)]; [wall setEventRect: CGRectMake(-4, -4, 1, 1)];	/* none (a rectangle outside the window: an empty region means "all of it" to some servers) */
	if (getenv("DOCK_NOTIFY")) DockNotifyStart();       /* experiment: registers ~1500 notification types, logs them; off by default */
	DockServerSetRestoreHandler(^(uint32_t wid) { DockForgetMinimized(wid); });
	DockServerSetMinimizeHandler(^BOOL(uint32_t wid, NSString *title, BOOL animate, mach_port_t client, uint64_t psn) { return DockMinimizeWindow(wid, title, animate, client, psn); });
	__weak DockController *wself = self; DockMinimizedSetChangedHandler(^{ [wself reload]; });
	hover = [[DockHover alloc] initWithController: self]; magnify = [[DockMagnify alloc] initWithController: self]; DockBounceInstall(self);
	input = [[DockInput alloc] initWithController: self];
	/* running applications and badges change while the Dock runs: look again every 1.5 s (SCAFFOLDING: the real Dock is told by LaunchServices / usernoted) */
	signature = [self runtimeSignature];
	refresh = [NSTimer scheduledTimerWithTimeInterval: 1.5 repeats: YES block: ^(NSTimer *t) {
		if ([input busy]) return;
		DockPrefs *p = [[DockPrefs alloc] initFromPreferences]; DockModel *m = [[DockModel alloc] initWithPrefs: p displayBounds: self->_display];
		NSMutableString *s = [NSMutableString string]; [s appendFormat: @"%@|%@|", p.values[@"orientation"], p.values[@"tilesize"]]; for (DockTile *x in m.tiles) [s appendFormat: @"%@|%d|%@;", x.path, x.running, x.badge];
		if (![s isEqualToString: self->signature]) { [self reload]; self->signature = [self runtimeSignature]; }
	}];
	if (getenv("DOCK_LOG")) NSLog(@"dock: window id %u, %lu tiles, tilesize %d, bar %@", win.windowID, (unsigned long)_model.tiles.count, _model.tileSize, NSStringFromRect(NSRectFromCGRect(_model.barRect)));
}
- (void)reload
{
	_prefs = [[DockPrefs alloc] initFromPreferences];
	_model = [[DockModel alloc] initWithPrefs: _prefs displayBounds: _display];
	_root = DockBuildLayers(_model, _display.size); [win setRootLayer: _root];
	[win setEventRect: CGRectInset(_model.hitRect, 0, -2)];
	[hover modelChanged]; [magnify modelChanged];
	for (DockTile *t in _model.tiles) if (t.minimized) DockDebugLog([NSString stringWithFormat: @"dock: minimized tile \"%@\" at %.0f,%.0f (art %.0f)", t.label, CGRectGetMidX(t.frame), CGRectGetMinY(_model.barRect) + _model.barRect.size.height / 2, t.art]);
}
- (void)displayChanged
{
	CGRect b = [DockWindow mainDisplayBounds];
	if (CGRectEqualToRect(b, _display) || b.size.width <= 0 || b.size.height <= 0) return;
	if (getenv("DOCK_LOG")) NSLog(@"dock: display %@ -> %@", NSStringFromRect(NSRectFromCGRect(_display)), NSStringFromRect(NSRectFromCGRect(b)));
	_display = b;
	[win close]; [wall close];
	win = [[DockWindow alloc] initWithFrame: _display level: 20];
	wall = [[DockWindow alloc] initWithFrame: _display level: -2147483624 options: 1];
	[win setTrustedForObscuring]; [win orderIn]; [wall orderIn];
	[wall setRootLayer: DockWallpaperLayer(_display.size)];
	[wall setEventRect: CGRectMake(-4, -4, 1, 1)];
	[self reload];
}
- (void)setPreference:(id)value forKey:(NSString *)key { [DockPrefs setValue: value forKey: key]; [self reload]; }
- (NSArray<NSDictionary *> *)persistentApps
{
	NSMutableArray *a = [NSMutableArray array];
	for (DockTile *t in _model.tiles) if (t.section == 0 && t.kind == DOCK_APP && t.dict) [a addObject: t.dict];
	return a;
}
- (void)setPersistentApps:(NSArray<NSDictionary *> *)apps { [self setPreference: apps forKey: @"persistent-apps"]; }
@end
