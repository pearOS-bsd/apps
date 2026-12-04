#import "DockPrefs.h"
#import <CoreFoundation/CoreFoundation.h>
#import "DockModel.h"
@implementation DockPrefs
/* the order of the real Dock's CFPreferencesCopyAppValue calls for the Dock's own keys */
+ (NSArray<NSString *> *)keys
{
	return @[ @"autohide-immutable", @"position-immutable", @"mineffect-immutable", @"contents-immutable", @"static-only", @"min-in-place-immutable", @"minimize-to-application-immutable",
		@"workspaces-edge-modifier-binding", @"wvous-tl-corner", @"wvous-tr-corner", @"wvous-bl-corner", @"wvous-br-corner", @"wvous-tl-modifier", @"wvous-tr-modifier", @"wvous-bl-modifier", @"wvous-br-modifier",
		@"orientation", @"mineffect", @"tilesize", @"largesize", @"magnification", @"autohide", @"launchanim", @"autohide-delay",
		@"digduration-duration", @"digduration-perframe", @"digduration-angle", @"digduration-log",
		@"version", @"static-apps", @"static-others", @"persistent-apps", @"persistent-others", @"recent-apps", @"loc", @"region",
		@"expose-sticky-time", @"force-continuity", @"use-unique-internal-dockextras" ];
}
/* The first start (observed on the Mac VM, 2026-11-26, real Dock of 26.7.2): with no "version" key in com.apple.dock the Dock writes the default layout of its bundle
 * (Resources/default.plist: persistent-apps, persistent-others, version 1; the paths resolved, Safari to /System/Volumes/Preboot/Cryptexes/...); with "version" set and
 * persistent-apps deleted it writes nothing (the Dock stays empty).  Ours: the same rule with our own default.plist; applications that are not on disk are left out (inferred:
 * not observed on the Mac, where every default application exists).  TODO(feature): the real entries also carry a bookmark ("book") and more keys. */
+ (BOOL)seedDefaultsIfNeeded
{
	CFPropertyListRef v = CFPreferencesCopyAppValue(CFSTR("version"), CFSTR("com.apple.dock"));
	if (v) { CFRelease(v); return NO; }
	NSDictionary *def = [NSDictionary dictionaryWithContentsOfFile: [[NSBundle mainBundle] pathForResource: @"default" ofType: @"plist"]];
	if (!def) return NO;
	NSMutableArray *apps = [NSMutableArray array];
	for (NSDictionary *d in def[@"persistent-apps"]) {
		NSString *p = d[@"tile-data"][@"file-data"][@"_CFURLString"];
		if (!p.length || ![[NSFileManager defaultManager] fileExistsAtPath: p]) continue;
		NSString *rp = [p stringByResolvingSymlinksInPath];
		NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile: [rp stringByAppendingPathComponent: @"Contents/Info.plist"]];
		/* the image carries the resources of Apple's applications (icon, Info.plist) but not their programs: a bundle that has no executable cannot be opened, so it is not an installed application (inferred, as above) */
		NSString *exe = info[@"CFBundleExecutable"];
		if (!exe.length || ![[NSFileManager defaultManager] isExecutableFileAtPath: [rp stringByAppendingPathComponent: [@"Contents/MacOS" stringByAppendingPathComponent: exe]]]) continue;
		[apps addObject: [DockModel tileDictionaryForPath: rp label: info[@"CFBundleDisplayName"] ?: info[@"CFBundleName"] bundleIdentifier: info[@"CFBundleIdentifier"]]];
	}
	CFPreferencesSetAppValue(CFSTR("persistent-apps"), (__bridge CFPropertyListRef)apps, CFSTR("com.apple.dock"));
	if (def[@"persistent-others"]) CFPreferencesSetAppValue(CFSTR("persistent-others"), (__bridge CFPropertyListRef)def[@"persistent-others"], CFSTR("com.apple.dock"));
	CFPreferencesSetAppValue(CFSTR("version"), (__bridge CFPropertyListRef)(def[@"version"] ?: @1), CFSTR("com.apple.dock"));
	CFPreferencesAppSynchronize(CFSTR("com.apple.dock"));
	return YES;
}
- (instancetype)initFromPreferences
{
	if (!(self = [super init])) return nil;
	NSMutableDictionary *m = [NSMutableDictionary dictionary];
	for (NSString *k in [DockPrefs keys]) {
		CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.dock"));
		if (v) { m[k] = CFBridgingRelease(v); }
	}
	_values = m;
	return self;
}
/* TODO(feature): the real Dock reads these as a side effect of using ImageIO and the Siri / Assistant support (Dock's Siri tile, search); the domains are our reading of the trace, which logs only the key */
+ (void)setValue:(id)value forKey:(NSString *)key
{
	CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFPropertyListRef)value, CFSTR("com.apple.dock"));
	CFPreferencesAppSynchronize(CFSTR("com.apple.dock"));
}
- (void)readSystemKeys
{
	CFPropertyListRef v;
	/* the first two the real Dock reads before anything else (language of the session, App Nap delay); the global domain is our reading, the trace logs the key only */
	v = CFPreferencesCopyAppValue(CFSTR("AppleLanguages"), kCFPreferencesAnyApplication); if (v) CFRelease(v);
	v = CFPreferencesCopyAppValue(CFSTR("NSAppNapLaunchDelay"), kCFPreferencesAnyApplication); if (v) CFRelease(v);
	v = CFPreferencesCopyAppValue(CFSTR("IIOEnableOOP"), kCFPreferencesCurrentApplication); if (v) CFRelease(v);
	for (NSString *k in @[ @"Session Language", @"Additional Languages", @"Assistant Enabled" ]) {
		v = CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.assistant.support")); if (v) CFRelease(v);
	}
}
@end
