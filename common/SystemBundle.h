/* SystemBundle.h: texts and pictures of a stock Apple app, read at run time from the Mac's own bundle (never copied into a repository).
 * PearSystemString("Enhanced Logging", @"Localizable", @"CONTINUE", @"Continue") returns the localized text of the system app
 * /System/Library/CoreServices/<app>.app, or `fallback` (may be nil: then "") when the bundle or the key is missing (pearOS without Apple files).
 * PearSystemIcon(app) is the application icon of that bundle (its CFBundleIconFile, else the asset named by CFBundleIconName), or nil.  Header-only, static functions.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>

/* PearBundleString(path, ...): the same for the bundle at any path (a login item inside Weather.app, a framework's Support app ...). */
__attribute__((unused)) static NSString *PearBundleString(NSString *bundlePath, NSString *table, NSString *key, NSString *fallback) {
	NSBundle *b = [NSBundle bundleWithPath: bundlePath];
	NSString *miss = @"\x01missing\x01";
	NSString *s = b ? [b localizedStringForKey: key value: miss table: table] : nil;
	return (s && ![s isEqualToString: miss]) ? s : (fallback ?: @"");
}
__attribute__((unused)) static NSString *PearSystemString(NSString *app, NSString *table, NSString *key, NSString *fallback) {
	return PearBundleString([NSString stringWithFormat: @"/System/Library/CoreServices/%@.app", app], table, key, fallback);
}
__attribute__((unused)) static NSImage *PearSystemIcon(NSString *app) {
	NSString *p = [NSString stringWithFormat: @"/System/Library/CoreServices/%@.app", app];
	NSBundle *b = [NSBundle bundleWithPath: p]; if (!b) return nil;
	NSString *f = [b objectForInfoDictionaryKey: @"CFBundleIconFile"]; NSImage *i = nil;
	if (f.length) { if (!f.pathExtension.length) f = [f stringByAppendingPathExtension: @"icns"]; i = [[NSImage alloc] initWithContentsOfFile: [b.resourcePath stringByAppendingPathComponent: f]]; }
	if (!i) { NSString *n = [b objectForInfoDictionaryKey: @"CFBundleIconName"]; if (n.length) i = [b imageForResource: n]; }
	return i ?: [[NSWorkspace sharedWorkspace] iconForFile: p];
}
