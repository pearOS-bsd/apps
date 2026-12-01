/* Get Info, Quick Look and the Finder's settings window.  Plain AppKit windows with labels; the real Finder's panels are SwiftUI/AppKit hybrids, these carry the same information. */
#import "FCCommon.h"
#import "FCEntry.h"
#import "FCBrowser.h"
#include <sys/stat.h>
#include <pwd.h>
#include <grp.h>

static NSMutableDictionary<NSString *, NSWindow *> *gInfoWindows;
static NSTextField *Label(NSString *s, NSRect r, BOOL bold, BOOL right, BOOL secondary)
{
	NSTextField *t = [[NSTextField alloc] initWithFrame: r]; t.stringValue = s ?: @""; t.editable = NO; t.bordered = NO; t.drawsBackground = NO; t.font = [NSFont systemFontOfSize: 13 weight: bold ? NSFontWeightSemibold : NSFontWeightRegular];
	if (right) t.alignment = NSTextAlignmentRight; if (secondary) t.textColor = NSColor.secondaryLabelColor; return t;
}
static unsigned long long FolderSize(NSString *path)
{
	unsigned long long total = 0; NSFileManager *fm = [NSFileManager defaultManager]; NSDirectoryEnumerator *en = [fm enumeratorAtPath: path]; int n = 0;
	for (NSString *rel in en) { struct stat sb; if (!lstat([path stringByAppendingPathComponent: rel].fileSystemRepresentation, &sb) && S_ISREG(sb.st_mode)) total += (unsigned long long)sb.st_size; if (++n > 20000) break; }
	return total;
}
static NSString *Permissions(NSString *path)
{
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return @""; struct passwd *pw = getpwuid(sb.st_uid); struct group *gr = getgrgid(sb.st_gid);
	NSString *(^who)(mode_t) = ^NSString *(mode_t m) { return (m & 6) == 6 ? @"Read & Write" : (m & 4) ? @"Read only" : (m & 2) ? @"Write only" : @"No Access"; };
	return [NSString stringWithFormat: @"%@ (Me): %@\n%@ (group): %@\neveryone: %@", pw ? @(pw->pw_name) : @"owner", who((sb.st_mode >> 6) & 7), gr ? @(gr->gr_name) : @"group", who((sb.st_mode >> 3) & 7), who(sb.st_mode & 7)];
}
void FCShowGetInfo(NSString *path)
{
	if (!gInfoWindows) gInfoWindows = [NSMutableDictionary dictionary]; NSWindow *old = gInfoWindows[path]; if (old) { [old makeKeyAndOrderFront: nil]; return; }
	NSFileManager *fm = [NSFileManager defaultManager]; NSDictionary *at = [fm attributesOfItemAtPath: path error: NULL]; BOOL folder = FCPathIsFolderLike(path);
	NSDateFormatter *df = [NSDateFormatter new]; df.dateStyle = NSDateFormatterLongStyle; df.timeStyle = NSDateFormatterShortStyle;
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(200, 200, 270, 470) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	w.title = [NSString stringWithFormat: @"%@ Info", path.lastPathComponent]; w.releasedWhenClosed = NO; NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 270, 470)]; w.contentView = v;
	FCEntry *e = [FCEntry new]; e->name = path.lastPathComponent; e->path = path; [e refreshAttributes];
	NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(20, 400, 48, 48)]; [v addSubview: iv]; __weak NSImageView *wiv = iv; [e loadIconPixels: 48 changed: ^{ NSImageView *s = wiv; if (s) s.image = e->icon; }]; objc_setAssociatedObject(w, "entry", e, OBJC_ASSOCIATION_RETAIN);
	[v addSubview: Label(path.lastPathComponent, NSMakeRect(78, 424, 180, 20), YES, NO, NO)];
	unsigned long long size = folder ? FolderSize(path) : [at[NSFileSize] unsignedLongLongValue]; [v addSubview: Label([NSString stringWithFormat: @"%@ — %@", [e kindString], FCSizeString(size)], NSMakeRect(78, 404, 180, 18), NO, NO, YES)];
	NSArray *rows = @[ @[ @"Kind:", [e kindString] ], @[ @"Size:", [NSString stringWithFormat: @"%@ (%llu bytes)", FCSizeString(size), size] ], @[ @"Where:", path.stringByDeletingLastPathComponent ],
		@[ @"Created:", at[NSFileCreationDate] ? [df stringFromDate: at[NSFileCreationDate]] : @"--" ], @[ @"Modified:", at[NSFileModificationDate] ? [df stringFromDate: at[NSFileModificationDate]] : @"--" ] ]; CGFloat y = 360;
	for (NSArray *r in rows) { [v addSubview: Label(r[0], NSMakeRect(8, y, 74, 18), NO, YES, YES)]; NSTextField *t = Label(r[1], NSMakeRect(90, y - 20, 168, 38), NO, NO, NO); t.lineBreakMode = NSLineBreakByWordWrapping; [v addSubview: t]; y -= 44; }
	[v addSubview: Label(@"Sharing & Permissions:", NSMakeRect(8, 124, 250, 18), YES, NO, NO)]; NSTextField *p = Label(Permissions(path), NSMakeRect(20, 50, 240, 70), NO, NO, YES); p.lineBreakMode = NSLineBreakByWordWrapping; [v addSubview: p];
	gInfoWindows[path] = w; [w makeKeyAndOrderFront: nil];
}

/* ---- Quick Look: a window with the picture, or the icon, of the item ---- */
static NSWindow *gQuick;
void FCShowQuickLook(NSString *path)
{
	if (gQuick) { [gQuick close]; gQuick = nil; }
	NSWindow *w = [[NSWindow alloc] initWithContentRect: NSMakeRect(260, 200, 640, 520) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	w.title = path.lastPathComponent; w.releasedWhenClosed = NO; NSImageView *iv = [[NSImageView alloc] initWithFrame: NSMakeRect(0, 0, 640, 520)]; iv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; w.contentView = iv;
	FCEntry *e = [FCEntry new]; e->name = path.lastPathComponent; e->path = path; __weak NSImageView *wiv = iv; [e loadIconPixels: 512 changed: ^{ NSImageView *s = wiv; if (s) s.image = e->icon; }]; objc_setAssociatedObject(w, "entry", e, OBJC_ASSOCIATION_RETAIN);
	gQuick = w; [w makeKeyAndOrderFront: nil];
}

/* ---- Settings: the checkboxes that the desktop reads ---- */
@interface FCSettings : NSObject
@end
@implementation FCSettings
+ (BOOL)boolForKey:(NSString *)k default:(BOOL)d { id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)k, CFSTR("com.apple.finder"))); return v ? [v boolValue] : d; }
- (void)toggled:(NSButton *)b { CFPreferencesSetAppValue((__bridge CFStringRef)b.identifier, b.state == NSControlStateValueOn ? kCFBooleanTrue : kCFBooleanFalse, CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [FCTheDesktopView() reloadContents]; }
@end
void FCShowSettings(void)
{
	static NSWindow *w; static FCSettings *h; if (w) { [w makeKeyAndOrderFront: nil]; return; } h = [FCSettings new];
	w = [[NSWindow alloc] initWithContentRect: NSMakeRect(300, 300, 440, 250) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable backing: NSBackingStoreBuffered defer: NO]; w.title = @"General"; w.releasedWhenClosed = NO;
	NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 440, 250)]; w.contentView = v; [v addSubview: Label(@"Show these items on the desktop:", NSMakeRect(24, 206, 380, 20), NO, NO, NO)]; CGFloat y = 176;
	for (NSArray *r in @[ @[ @"ShowHardDrivesOnDesktop", @"Hard disks", @NO ], @[ @"ShowExternalHardDrivesOnDesktop", @"External disks", @YES ], @[ @"ShowRemovableMediaOnDesktop", @"CDs, DVDs, and iPods", @YES ], @[ @"ShowMountedServersOnDesktop", @"Connected servers", @YES ] ]) {
		NSButton *b = [NSButton checkboxWithTitle: r[1] target: h action: @selector(toggled:)]; b.frame = NSMakeRect(44, y, 300, 22); b.identifier = r[0]; b.state = [FCSettings boolForKey: r[0] default: [r[2] boolValue]] ? NSControlStateValueOn : NSControlStateValueOff; [v addSubview: b]; y -= 28; }
	[w makeKeyAndOrderFront: nil];
}
