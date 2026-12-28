#import "FCGetInfo.h"
#import "FCEntry.h"
#import "FCDSStore.h"
#import <ImageIO/ImageIO.h>
#include <sys/stat.h>
#include <pwd.h>
#include <grp.h>
#include <dlfcn.h>

@interface FCFlipped : NSView @end
@implementation FCFlipped - (BOOL)isFlipped { return YES; } @end
static NSMutableDictionary *gInfo;
static const CGFloat kWidth = 265, kMargin = 14, kSection = 20;      /* measured on the real Get Info: 265 wide, section headers 20, label column ending at 67, values from 72 */
extern NSImage *FCSymbol(NSString *name, CGFloat size, CGFloat grey); extern void FCMarkTemplate(NSImage *im);

static NSTextField *Text(NSString *s, CGFloat size, NSFontWeight w, NSColor *c, NSTextAlignment al)
{
	NSTextField *t = [[NSTextField alloc] initWithFrame: NSZeroRect]; t.stringValue = s ?: @""; t.editable = NO; t.bordered = NO; t.drawsBackground = NO; t.font = [NSFont systemFontOfSize: size weight: w]; t.alignment = al; t.textColor = c ?: NSColor.labelColor; t.lineBreakMode = NSLineBreakByWordWrapping; return t;
}
static NSSize Fit(NSString *s, CGFloat size, NSFontWeight w, CGFloat width)
{
	NSRect r = [s boundingRectWithSize: NSMakeSize(width, 10000) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: size weight: w] }]; return NSMakeSize(width, ceil(r.size.height) + 2);
}
static unsigned long long FolderBytes(NSString *path, unsigned long long *disk, NSUInteger *items)
{
	unsigned long long total = 0, d = 0; NSUInteger n = 0; NSDirectoryEnumerator *en = [[NSFileManager defaultManager] enumeratorAtPath: path]; int k = 0;
	for (NSString *rel in en) { struct stat sb; n++; if (!lstat([path stringByAppendingPathComponent: rel].fileSystemRepresentation, &sb) && S_ISREG(sb.st_mode)) { total += (unsigned long long)sb.st_size; d += (unsigned long long)sb.st_blocks * 512; } if (++k > 20000) break; }
	if (disk) *disk = d; if (items) *items = n; return total;
}
static NSString *Privilege(mode_t m) { return (m & 6) == 6 ? @"Read & Write" : (m & 4) ? @"Read only" : (m & 2) ? @"Write only" : @"No Access"; }
static NSString *WhereString(NSString *dir)
{
	NSMutableArray *parts = [NSMutableArray array]; NSString *p = dir; while (p.length && ![p isEqualToString: @"/"]) { [parts insertObject: p.lastPathComponent atIndex: 0]; p = p.stringByDeletingLastPathComponent; }
	NSString *disk = [[NSFileManager defaultManager] displayNameAtPath: @"/"]; [parts insertObject: disk.length ? disk : @"Macintosh HD" atIndex: 0]; return [parts componentsJoinedByString: @" ▸ "];
}

/* a disclosure section: the header row (triangle and title, a click opens and closes it) and the body */
/* the Preview section's box: the beginning of a text file, else the picture or icon, in a rounded box */
@interface FCInfoPreviewBox : NSView { @public NSString *text; NSImage *image; }
@end
@implementation FCInfoPreviewBox
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r
{
	NSRect box = NSInsetRect(self.bounds, 0.5, 0.5); [NSColor.controlBackgroundColor setFill]; [[NSBezierPath bezierPathWithRoundedRect: box xRadius: 6 yRadius: 6] fill]; [[NSColor.separatorColor colorWithAlphaComponent: 0.5] setStroke]; [[NSBezierPath bezierPathWithRoundedRect: box xRadius: 6 yRadius: 6] stroke];
	if (text.length) { [text drawWithRect: NSInsetRect(box, 8, 8) options: NSStringDrawingUsesLineFragmentOrigin attributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.labelColor }]; return; }
	if (image) { NSSize s = image.size; CGFloat k = MIN(MIN((NSWidth(box) - 24) / s.width, (NSHeight(box) - 24) / s.height), 4); NSRect dr = NSMakeRect(NSMidX(box) - s.width * k / 2, NSMidY(box) - s.height * k / 2, s.width * k, s.height * k); [image drawInRect: dr fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil]; }
}
@end

@interface FCInfoSection : NSView
{ @public NSString *key, *title; BOOL open; NSView *body; CGFloat bodyHeight; __weak id owner; }
@end
@implementation FCInfoSection
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)r
{
	[[NSColor.separatorColor colorWithAlphaComponent: 0.7] setFill]; NSRectFill(NSMakeRect(0, 0, NSWidth(self.bounds), 1));
	NSImage *chev = FCSymbol(open ? @"chevron.down" : @"chevron.right", 9, 0); FCMarkTemplate(chev);
	[chev drawInRect: NSMakeRect(6, 6, 9, 9) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 0.7 respectFlipped: YES hints: nil];
	[[title stringByAppendingString: @":"] drawAtPoint: NSMakePoint(20, 3) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11 weight: NSFontWeightMedium], NSForegroundColorAttributeName: NSColor.labelColor }];
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; if (p.y < kSection) { open = !open; CFPreferencesSetAppValue(CFSTR("FXInfoPanesExpanded"), (__bridge CFPropertyListRef)[self panes], CFSTR("com.apple.finder")); CFPreferencesAppSynchronize(CFSTR("com.apple.finder")); [owner performSelector: @selector(relayout)]; } }
- (NSDictionary *)panes { NSDictionary *d = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXInfoPanesExpanded"), CFSTR("com.apple.finder"))); NSMutableDictionary *m = [d mutableCopy] ?: [NSMutableDictionary dictionary]; m[key] = @(open); return m; }
@end

/* ---- Sharing & Permissions (Mac VM 26.7.2, 2026-12-07): a table "Name | Privilege" of the access control entries, then the owner, the group and everyone, each with a pop-up (Read & Write, Read only, Write only, No Access; the entries
 * only the first two); under it + (a Users & Groups picker adds an entry), - (removes the selected entry), a gear menu (Revert changes) and the lock.  The real Get Info does not change the owner or the group: it adds ACL entries
 * and changes the privileges.  The lock asks for the user's password ("Finder wants to change permissions on ...") and enables the buttons; the privileges of the owner, group and everyone follow the file's mode. ---- */
static int RunTool(NSArray<NSString *> *argv, NSString *input, NSString **out)
{
	NSTask *t = [NSTask new]; t.launchPath = argv[0]; t.arguments = [argv subarrayWithRange: NSMakeRange(1, argv.count - 1)]; NSPipe *o = [NSPipe pipe], *e = [NSPipe pipe], *i = [NSPipe pipe]; t.standardOutput = o; t.standardError = e; if (input) t.standardInput = i;
	@try { [t launch]; } @catch (id x) { return 127; } if (input) { [[i fileHandleForWriting] writeData: [input dataUsingEncoding: NSUTF8StringEncoding]]; [[i fileHandleForWriting] closeFile]; }
	NSData *d = [[o fileHandleForReading] readDataToEndOfFile]; [t waitUntilExit]; if (out) *out = [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding] ?: @""; return t.terminationStatus;
}
@interface FCUserPicker : NSObject
+ (void)pickFor:(NSWindow *)parent done:(void (^)(NSString *spec, NSString *display))done;
@end
@implementation FCUserPicker
{ NSPanel *panel; NSMutableArray<NSArray *> *entries; NSInteger sel; void (^done)(NSString *, NSString *); NSView *list; NSButton *selectButton; }
static FCUserPicker *gPicker;
+ (void)pickFor:(NSWindow *)parent done:(void (^)(NSString *, NSString *))d { gPicker = [FCUserPicker new]; [gPicker show: parent done: d]; }
- (void)show:(NSWindow *)parent done:(void (^)(NSString *, NSString *))d
{
	done = d; sel = -1; entries = [NSMutableArray array];
	for (NSArray *g in @[ @[ @"wheel", @"Administrators" ], @[ @"staff", @"staff" ] ]) if (getgrnam([g[0] UTF8String])) [entries addObject: @[ [@"g:" stringByAppendingString: g[0]], g[1], @"person.2.fill" ]];
	setpwent(); struct passwd *pw; while ((pw = getpwent())) if (pw->pw_uid >= 500 && pw->pw_uid < 60000) [entries addObject: @[ [@"u:" stringByAppendingString: @(pw->pw_name)], pw->pw_gecos && pw->pw_gecos[0] ? @(pw->pw_gecos) : @(pw->pw_name), @"person.fill" ]]; endpwent();
	panel = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 360, 240) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; panel.title = @"Users & Groups"; panel.releasedWhenClosed = NO; NSView *v = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, 360, 240)]; panel.contentView = v;
	NSTextField *h = Text(@"Users & Groups", 11, NSFontWeightSemibold, NSColor.secondaryLabelColor, NSTextAlignmentLeft); h.frame = NSMakeRect(14, 10, 200, 16); [v addSubview: h];
	list = [[FCFlipped alloc] initWithFrame: NSMakeRect(14, 32, 332, 150)]; [v addSubview: list]; [self rebuildList];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(cancel:)]; c.frame = NSMakeRect(180, 200, 78, 26); [v addSubview: c]; selectButton = [NSButton buttonWithTitle: @"Select" target: self action: @selector(choose:)]; selectButton.frame = NSMakeRect(266, 200, 80, 26); selectButton.enabled = NO; [v addSubview: selectButton];
	NSRect f = parent.frame; [panel setFrameTopLeftPoint: NSMakePoint(NSMinX(f) + 10, NSMaxY(f) - 80)]; [panel makeKeyAndOrderFront: nil];
}
- (void)rebuildList
{
	for (NSView *x in [list.subviews copy]) [x removeFromSuperview]; CGFloat y = 0; NSInteger i = 0;
	for (NSArray *e in entries) { NSButton *b = [NSButton checkboxWithTitle: e[1] target: self action: @selector(rowClicked:)]; b.tag = i; b.state = i == sel ? NSControlStateValueOn : NSControlStateValueOff; b.frame = NSMakeRect(2, y, 320, 24); [list addSubview: b]; y += 26; i++; }
}
- (void)rowClicked:(NSButton *)b { sel = b.tag; selectButton.enabled = YES; [self rebuildList]; }
- (void)cancel:(id)s { [panel orderOut: nil]; gPicker = nil; }
- (void)choose:(id)s { if (sel < 0) return; NSArray *e = entries[(NSUInteger)sel]; [panel orderOut: nil]; void (^d)(NSString *, NSString *) = done; gPicker = nil; if (d) d(e[0], e[1]); }
@end

/* the password panel of the lock (Authorization Services has no security agent on pearOS: the password is checked and used through sudo) */
@interface FCPermView : NSView
{ @public NSString *path; mode_t origMode; NSString *origACL; BOOL aclOK, unlocked, folder; NSInteger sel; NSMutableArray<NSMutableDictionary *> *rows; NSString *password; NSButton *plus, *minus, *lock; NSPopUpButton *gear; NSTextField *summary; NSMutableArray *popups; NSPanel *auth; NSTextField *authError; NSTextField *pwField; __weak id info; }
- (instancetype)initForPath:(NSString *)p;
@end
static NSString *const kPrivNames[] = { @"Read & Write", @"Read only", @"Write only", @"No Access" };
static NSInteger PrivOfBits(mode_t m) { mode_t rw = m & 6; return rw == 6 ? 0 : rw == 4 ? 1 : rw == 2 ? 2 : 3; }
static NSInteger PrivIndex(NSString *bits) { BOOL r = [bits hasPrefix: @"r"], w = bits.length > 1 && [bits characterAtIndex: 1] == 'w'; return r && w ? 0 : r ? 1 : w ? 2 : 3; }
@implementation FCPermView
- (BOOL)isFlipped { return YES; }
- (instancetype)initForPath:(NSString *)p
{
	if ((self = [super initWithFrame: NSMakeRect(0, 0, kWidth, 190)])) { path = p; sel = -1; struct stat sb; stat(p.fileSystemRepresentation, &sb); origMode = sb.st_mode & 07777; folder = S_ISDIR(sb.st_mode); NSString *o = nil; origACL = RunTool(@[ @"/usr/libexec/pearos/bsd/getfacl", @"-q", p ], nil, &o) == 0 ? o : nil; [self reload]; }
	return self;
}
/* the ACL entries of the file: "user:NAME:rwx" and "group:NAME:rwx" lines of getfacl (POSIX.1e; a file system without ACLs, or NFSv4 ACLs, gives none and a disabled + button) */
- (NSArray<NSDictionary *> *)aclEntries
{
	NSString *o = nil; int st = RunTool(@[ @"/usr/libexec/pearos/bsd/getfacl", @"-q", path ], nil, &o); aclOK = st == 0 && ![o containsString: @"@:"]; NSMutableArray *a = [NSMutableArray array]; if (!aclOK) return a;
	for (NSString *l in [o componentsSeparatedByString: @"\n"]) { NSArray *f = [l componentsSeparatedByString: @":"]; if (f.count < 3) continue; BOOL u = [f[0] isEqualToString: @"user"], g = [f[0] isEqualToString: @"group"]; if ((!u && !g) || ![f[1] length]) continue;
		NSString *perm = f[2]; [a addObject: @{ @"type": u ? @"acl-user" : @"acl-group", @"name": f[1], @"priv": @(PrivIndex(perm)), @"qual": [NSString stringWithFormat: @"%@:%@", u ? @"u" : @"g", f[1]] }]; }
	return a;
}
- (void)reload
{
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; struct passwd *pw = getpwuid(sb.st_uid); struct group *gr = getgrgid(sb.st_gid); rows = [NSMutableArray array];
	for (NSDictionary *e in [self aclEntries]) [rows addObject: [e mutableCopy]];
	[rows addObject: [@{ @"type": @"owner", @"name": pw ? [NSString stringWithFormat: @"%s (Me)", pw->pw_name] : @"owner", @"priv": @(PrivOfBits((sb.st_mode >> 6) & 7)), @"shift": @6 } mutableCopy]];
	[rows addObject: [@{ @"type": @"group", @"name": gr ? @(gr->gr_name) : @"group", @"priv": @(PrivOfBits((sb.st_mode >> 3) & 7)), @"shift": @3 } mutableCopy]];
	[rows addObject: [@{ @"type": @"everyone", @"name": @"everyone", @"priv": @(PrivOfBits(sb.st_mode & 7)), @"shift": @0 } mutableCopy]];
	[self rebuild];
}
static const CGFloat kRowH = 16, kHeadH = 20, kTabTop = 24, kTabX = 14;
- (void)rebuild
{
	for (NSView *x in [self.subviews copy]) [x removeFromSuperview]; popups = [NSMutableArray array]; struct stat sb; stat(path.fileSystemRepresentation, &sb); uid_t me = getuid(); BOOL mine = sb.st_uid == me || me == 0;
	NSString *you = (sb.st_mode & 0200) ? @"read and write" : (sb.st_mode & 0400) ? @"read only" : @"not read or write"; summary = Text([@"You can " stringByAppendingString: you], 11, NSFontWeightRegular, NSColor.labelColor, NSTextAlignmentLeft); summary.frame = NSMakeRect(kTabX + 2, 2, kWidth - 2 * kTabX, 16); [self addSubview: summary];
	CGFloat w = kWidth - 2 * kTabX; NSInteger n = 0;
	for (NSMutableDictionary *r in rows) {
		NSPopUpButton *pp = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(kTabX + w / 2, kTabTop + kHeadH + n * kRowH - 3, w / 2 - 2, 20) pullsDown: NO]; pp.controlSize = NSControlSizeSmall; pp.font = [NSFont systemFontOfSize: 11]; pp.bordered = NO; BOOL acl = [r[@"type"] hasPrefix: @"acl"];
		for (NSUInteger k = 0; k < (acl ? 2 : 4); k++) [pp addItemWithTitle: kPrivNames[k]]; [pp selectItemAtIndex: MIN([r[@"priv"] integerValue], acl ? 1 : 3)]; pp.tag = n; pp.target = self; pp.action = @selector(privChanged:);
		pp.enabled = acl ? unlocked : (mine || unlocked); [self addSubview: pp]; [popups addObject: pp]; n++;
	}
	CGFloat by = kTabTop + kHeadH + MAX((CGFloat)n, 5) * kRowH + 8; plus = [NSButton buttonWithTitle: @"+" target: self action: @selector(addEntry:)]; plus.frame = NSMakeRect(kTabX, by, 26, 20); plus.enabled = unlocked && aclOK; [self addSubview: plus];
	minus = [NSButton buttonWithTitle: @"−" target: self action: @selector(removeEntry:)]; minus.frame = NSMakeRect(kTabX + 26, by, 26, 20); minus.enabled = unlocked && sel >= 0 && sel < (NSInteger)rows.count && [rows[(NSUInteger)sel][@"type"] hasPrefix: @"acl"]; [self addSubview: minus];
	gear = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(kTabX + 54, by, 40, 20) pullsDown: YES]; gear.controlSize = NSControlSizeSmall; [gear addItemWithTitle: @"⚙︎"]; NSMenuItem *rv = [gear.menu addItemWithTitle: @"Revert changes" action: @selector(revert:) keyEquivalent: @""]; rv.target = self; [self addSubview: gear];
	lock = [NSButton buttonWithTitle: @"" target: self action: @selector(lockClicked:)]; lock.bordered = NO; lock.image = FCSymbol(unlocked ? @"lock.open.fill" : @"lock.fill", 14, 90); lock.frame = NSMakeRect(kWidth - kTabX - 24, by - 1, 24, 22); [self addSubview: lock];
	self.frame = NSMakeRect(0, 0, kWidth, by + 28); [self setNeedsDisplay: YES]; [(id)info performSelector: NSSelectorFromString(@"relayoutAfterPermissions")];
}
- (BOOL)validateMenuItem:(NSMenuItem *)i { return i.action != @selector(revert:) || unlocked; }
- (void)drawRect:(NSRect)r
{
	CGFloat w = kWidth - 2 * kTabX; NSRect tab = NSMakeRect(kTabX, kTabTop, w, kHeadH + MAX((CGFloat)rows.count, 5) * kRowH); [NSColor.controlBackgroundColor setFill]; NSRectFill(tab);
	[[NSColor colorWithWhite: 0.5 alpha: 0.12] setFill]; NSRectFill(NSMakeRect(kTabX, kTabTop, w, kHeadH));
	NSDictionary *hd = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.labelColor }; [@"Name" drawAtPoint: NSMakePoint(kTabX + 8, kTabTop + 3) withAttributes: hd]; [@"Privilege" drawAtPoint: NSMakePoint(kTabX + w / 2 + 8, kTabTop + 3) withAttributes: hd];
	for (NSInteger i = 0; i < (NSInteger)MAX((CGFloat)rows.count, 5); i++) {
		NSRect rr = NSMakeRect(kTabX, kTabTop + kHeadH + i * kRowH, w, kRowH); BOOL has = i < (NSInteger)rows.count, s = has && i == sel;
		if (s) { [NSColor.selectedContentBackgroundColor setFill]; NSRectFill(rr); } else if (i % 2) { [[NSColor colorWithWhite: 0.5 alpha: 0.08] setFill]; NSRectFill(rr); }
		if (!has) continue; NSString *t = rows[(NSUInteger)i][@"type"]; NSImage *im = FCSymbol([t isEqualToString: @"owner"] || [t isEqualToString: @"acl-user"] ? @"person.circle" : @"person.2.fill", 11, s ? 100 : 40); if (im) [im drawInRect: NSMakeRect(rr.origin.x + 6, rr.origin.y + 2, 13, 12) fromRect: NSZeroRect operation: NSCompositingOperationSourceOver fraction: 1 respectFlipped: YES hints: nil];
		[rows[(NSUInteger)i][@"name"] drawAtPoint: NSMakePoint(rr.origin.x + 24, rr.origin.y + 1) withAttributes: @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: s ? NSColor.alternateSelectedControlTextColor : NSColor.labelColor }];
	}
	[[NSColor colorWithWhite: 0.5 alpha: 0.4] setStroke]; NSFrameRect(tab); NSRectFill(NSMakeRect(kTabX + w / 2, kTabTop, 1, NSHeight(tab)));
}
- (void)mouseDown:(NSEvent *)e { NSPoint p = [self convertPoint: e.locationInWindow fromView: nil]; NSInteger i = (NSInteger)floor((p.y - kTabTop - kHeadH) / kRowH); sel = (p.x > kTabX && p.x < kTabX + (kWidth - 2 * kTabX) / 2 && i >= 0 && i < (NSInteger)rows.count) ? i : -1; [self rebuild]; }
/* a command with the user's own rights, or through sudo once the lock is open */
- (BOOL)run:(NSArray<NSString *> *)argv
{
	if (RunTool(argv, nil, NULL) == 0) return YES; if (!unlocked || !password) return NO; NSMutableArray *a = [NSMutableArray arrayWithObjects: @"/usr/local/bin/sudo", @"-S", @"-p", @"", nil]; [a addObjectsFromArray: argv]; return RunTool(a, [password stringByAppendingString: @"\n"], NULL) == 0;
}
static NSString *AclBits(NSInteger priv, BOOL dir) { NSString *b = priv == 0 ? @"rw" : priv == 1 ? @"r-" : priv == 2 ? @"-w" : @"--"; return [b stringByAppendingString: dir && priv != 3 ? @"x" : @"-"]; }
- (void)privChanged:(NSPopUpButton *)p
{
	NSMutableDictionary *r = rows[(NSUInteger)p.tag]; NSInteger i = p.indexOfSelectedItem;
	if ([r[@"type"] hasPrefix: @"acl"]) { [self run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-m", [NSString stringWithFormat: @"%@:%@", r[@"qual"], AclBits(i, folder)], path ]]; [self reload]; return; }
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; int shift = [r[@"shift"] intValue]; mode_t cur = sb.st_mode & 07777, rw = i == 0 ? 6 : i == 1 ? 4 : i == 2 ? 2 : 0, x = folder ? (rw ? 1 : 0) : ((cur >> shift) & 1);
	cur = (cur & ~(mode_t)(7 << shift)) | (mode_t)((rw | x) << shift); if (chmod(path.fileSystemRepresentation, cur) != 0) [self run: @[ @"/usr/libexec/pearos/bsd/chmod", [NSString stringWithFormat: @"%o", cur], path ]]; [self reload];
}
- (void)addEntry:(id)s
{
	__weak FCPermView *w = self; [FCUserPicker pickFor: self.window done: ^(NSString *spec, NSString *display) { FCPermView *x = w; if (!x) return; [x run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-m", [NSString stringWithFormat: @"%@:%@", spec, AclBits(1, x->folder)], x->path ]]; [x reload]; }];
}
- (void)removeEntry:(id)s { if (sel < 0 || sel >= (NSInteger)rows.count) return; NSDictionary *r = rows[(NSUInteger)sel]; if (![r[@"type"] hasPrefix: @"acl"]) return; [self run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-x", r[@"qual"], path ]]; sel = -1; [self reload]; }
- (void)revert:(id)s
{
	[self run: @[ @"/usr/libexec/pearos/bsd/chmod", [NSString stringWithFormat: @"%o", origMode], path ]]; if (aclOK) { [self run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-b", path ]]; for (NSString *l in [origACL componentsSeparatedByString: @"\n"]) { NSArray *f = [l componentsSeparatedByString: @":"]; if (f.count >= 3 && [f[1] length] && ([f[0] isEqualToString: @"user"] || [f[0] isEqualToString: @"group"])) [self run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-m", [NSString stringWithFormat: @"%@:%@:%@", [f[0] isEqualToString: @"user"] ? @"u" : @"g", f[1], f[2]], path ]]; } } [self reload];
}
/* the lock: closed asks for the password (Name, Password, Cancel, OK, as the real "Finder wants to change permissions" window), open locks again */
- (void)lockClicked:(id)s
{
	if (unlocked) { unlocked = NO; password = nil; [self rebuild]; return; }
	auth = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 260, 215) styleMask: NSWindowStyleMaskTitled backing: NSBackingStoreBuffered defer: NO]; auth.title = @""; auth.releasedWhenClosed = NO; NSView *v = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, 260, 215)]; auth.contentView = v;
	NSImageView *iv = [NSImageView imageViewWithImage: FCSymbol(@"lock.fill", 40, 90)]; iv.frame = NSMakeRect(20, 14, 48, 48); [v addSubview: iv];
	NSTextField *t = Text(@"Finder", 13, NSFontWeightSemibold, nil, NSTextAlignmentLeft); t.frame = NSMakeRect(20, 68, 220, 18); [v addSubview: t];
	NSTextField *m = Text([NSString stringWithFormat: @"Finder wants to change permissions on “%@”.\n\nEnter your password to allow this.", path.lastPathComponent], 11, NSFontWeightRegular, nil, NSTextAlignmentLeft); m.frame = NSMakeRect(20, 88, 222, 56); [v addSubview: m];
	NSTextField *nm = Text(NSFullUserName().length ? NSFullUserName() : NSUserName(), 12, NSFontWeightRegular, nil, NSTextAlignmentLeft); nm.frame = NSMakeRect(20, 146, 220, 16); [v addSubview: nm];
	pwField = [[NSClassFromString(@"NSSecureTextField") alloc] initWithFrame: NSMakeRect(20, 166, 220, 22)]; [pwField setValue: @"Password" forKey: @"placeholderString"]; pwField.stringValue = @""; [v addSubview: pwField];
	authError = Text(@"", 10, NSFontWeightRegular, NSColor.systemRedColor, NSTextAlignmentLeft); authError.frame = NSMakeRect(20, 190, 220, 14); [v addSubview: authError];
	NSButton *c = [NSButton buttonWithTitle: @"Cancel" target: self action: @selector(authCancel:)]; c.frame = NSMakeRect(20, 208, 100, 26); NSButton *ok = [NSButton buttonWithTitle: @"OK" target: self action: @selector(authOK:)]; ok.frame = NSMakeRect(140, 208, 100, 26); [ok setValue: @"\r" forKey: @"keyEquivalent"]; [v addSubview: c]; [v addSubview: ok];
	[auth setContentSize: NSMakeSize(260, 244)]; NSRect f = self.window.frame; [auth setFrameTopLeftPoint: NSMakePoint(NSMidX(f) - 130, NSMaxY(f) - 120)]; [auth makeKeyAndOrderFront: nil]; [auth makeFirstResponder: pwField];
}
- (void)authCancel:(id)s { [auth orderOut: nil]; auth = nil; }
- (void)authOK:(id)s
{
	NSString *pw = pwField.stringValue; if (!pw.length) return; RunTool(@[ @"/usr/local/bin/sudo", @"-K" ], nil, NULL);
	if (RunTool(@[ @"/usr/local/bin/sudo", @"-S", @"-p", @"", @"-v" ], [pw stringByAppendingString: @"\n"], NULL) != 0) { authError.stringValue = @"Sorry, try again."; pwField.stringValue = @""; return; }
	password = pw; unlocked = YES; [auth orderOut: nil]; auth = nil; [self rebuild];
}
@end

@interface FCInfoController : NSObject <NSWindowDelegate, NSTextFieldDelegate>
{ @public NSString *path; NSWindow *window; NSScrollView *scroll; NSView *doc; NSView *header; NSMutableArray *sections; FCEntry *entry; NSImageView *icon; FCInfoPreviewBox *previewBox; FCPermView *permView; }
- (void)relayout;
- (void)relayoutAfterPermissions;
@end

static BOOL PaneOpen(NSString *key, BOOL def)
{
	NSDictionary *d = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("FXInfoPanesExpanded"), CFSTR("com.apple.finder"))); id v = [d isKindOfClass: [NSDictionary class]] ? d[key] : nil; return v ? [v boolValue] : def;
}

/* Finder comments: the extended attribute com.apple.metadata:kMDItemFinderComment, a binary plist holding the string (Apple's format) */
static NSString *const kCommentAttr = @"com.apple.metadata:kMDItemFinderComment";
static NSString *ReadComment(NSString *path)
{
	ssize_t (*get)(const char *, const char *, void *, size_t, uint32_t, int) = dlsym(RTLD_DEFAULT, "getxattr"); if (!get) return @""; ssize_t n = get(path.fileSystemRepresentation, kCommentAttr.UTF8String, NULL, 0, 0, 0); if (n <= 0) return @"";
	NSMutableData *d = [NSMutableData dataWithLength: (NSUInteger)n]; if (get(path.fileSystemRepresentation, kCommentAttr.UTF8String, d.mutableBytes, (size_t)n, 0, 0) != n) return @""; id o = FCPlistFromData(d); return [o isKindOfClass: [NSString class]] ? o : @"";
}
static void WriteComment(NSString *path, NSString *c)
{
	int (*set)(const char *, const char *, const void *, size_t, uint32_t, int) = dlsym(RTLD_DEFAULT, "setxattr"); int (*rem)(const char *, const char *, int) = dlsym(RTLD_DEFAULT, "removexattr"); if (!set) return;
	if (!c.length) { if (rem) rem(path.fileSystemRepresentation, kCommentAttr.UTF8String, 0); return; }
	NSData *d = FCPlistData(c); if (d) set(path.fileSystemRepresentation, kCommentAttr.UTF8String, d.bytes, d.length, 0, 0);
}
@implementation FCInfoController
/* ---- editing: the name, the comments, the tags, Locked, Hide extension and the permissions (chmod) are written back as the real Get Info does ---- */
- (void)controlTextDidEndEditing:(NSNotification *)n
{
	NSTextField *f = n.object; NSString *k = f.identifier;
	if ([k isEqualToString: @"comments"]) WriteComment(path, f.stringValue);
	else if ([k isEqualToString: @"tags"]) { NSMutableArray *t = [NSMutableArray array]; for (NSString *x in [f.stringValue componentsSeparatedByString: @","]) { NSString *y = [x stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (y.length) [t addObject: y]; } [[NSURL fileURLWithPath: path] setResourceValue: t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; }
	else if ([k isEqualToString: @"name"] && f.stringValue.length && ![f.stringValue isEqualToString: path.lastPathComponent]) {
		NSString *to = FCRenamePath(path, f.stringValue); if (to) { [gInfo removeObjectForKey: path]; path = to; gInfo[path] = self; window.title = [NSString stringWithFormat: @"%@ Info", path.lastPathComponent]; window.representedFilename = path; [[FCController shared].activeContext reloadContents]; } else f.stringValue = path.lastPathComponent;
	}
}
- (void)lockToggled:(NSButton *)b { struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; chflags(path.fileSystemRepresentation, b.state == NSControlStateValueOn ? (sb.st_flags | UF_IMMUTABLE) : (sb.st_flags & ~(unsigned)UF_IMMUTABLE)); }
- (void)hideExtToggled:(NSButton *)b { [[NSURL fileURLWithPath: path] setResourceValue: @(b.state == NSControlStateValueOn) forKey: NSURLHasHiddenExtensionKey error: NULL]; [[FCController shared].activeContext reloadContents]; }
/* a permission popup: Read & Write / Read only / Write only / No Access for owner (tag 6), group (3) and everyone (0); folders keep the search bit with any access */
- (void)permChanged:(NSPopUpButton *)p
{
	struct stat sb; if (stat(path.fileSystemRepresentation, &sb)) return; int shift = (int)p.tag; mode_t cur = sb.st_mode & 07777; NSInteger i = p.indexOfSelectedItem; mode_t rw = i == 0 ? 6 : i == 1 ? 4 : i == 2 ? 2 : 0; BOOL dir = S_ISDIR(sb.st_mode); mode_t x = dir ? (rw ? 1 : 0) : ((cur >> shift) & 1);
	cur = (cur & ~(mode_t)(7 << shift)) | (mode_t)((rw | x) << shift); chmod(path.fileSystemRepresentation, cur);
}
- (NSView *)permissionRows:(NSArray<NSArray *> *)rows modes:(NSArray<NSNumber *> *)modes shifts:(NSArray<NSNumber *> *)shifts
{
	NSView *v = [[FCFlipped alloc] initWithFrame: NSZeroRect]; CGFloat y = 4, lw = 67, vx = 72;
	NSTextField *l0 = Text(@"You can", 11, NSFontWeightRegular, NSColor.secondaryLabelColor, NSTextAlignmentRight); l0.frame = NSMakeRect(0, y, lw, 15); [v addSubview: l0]; NSTextField *t0 = Text(rows[0][1], 11, NSFontWeightRegular, NSColor.labelColor, NSTextAlignmentLeft); t0.frame = NSMakeRect(vx, y, kWidth - vx - kMargin, 15); [v addSubview: t0]; y += 20;
	for (NSUInteger i = 1; i < rows.count; i++) {
		NSTextField *l = Text(rows[i][0], 11, NSFontWeightRegular, NSColor.secondaryLabelColor, NSTextAlignmentRight); l.frame = NSMakeRect(0, y + 3, lw, 15); [v addSubview: l];
		NSPopUpButton *p = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(vx, y, kWidth - vx - kMargin, 22) pullsDown: NO]; p.controlSize = NSControlSizeSmall; p.font = [NSFont systemFontOfSize: 11]; for (NSString *t in @[ @"Read & Write", @"Read only", @"Write only", @"No Access" ]) [p addItemWithTitle: t];
		NSUInteger m = modes[i - 1].unsignedIntValue & 6; [p selectItemAtIndex: m == 6 ? 0 : m == 4 ? 1 : m == 2 ? 2 : 3]; p.tag = shifts[i - 1].integerValue; p.target = self; p.action = @selector(permChanged:); [v addSubview: p]; y += 26;
	}
	v.frame = NSMakeRect(0, 0, kWidth, y + 6); return v;
}
/* label / value rows: the labels right aligned in a 70 wide column, the values after it (11 pt) */
- (NSView *)rows:(NSArray<NSArray *> *)rows
{
	NSView *v = [[FCFlipped alloc] initWithFrame: NSZeroRect]; CGFloat y = 4, lw = 67, vx = 72, vw = kWidth - vx - kMargin;
	for (NSArray *r in rows) {
		NSSize s = Fit(r[1], 11, NSFontWeightRegular, vw); NSTextField *l = Text(r[0], 11, NSFontWeightRegular, NSColor.secondaryLabelColor, NSTextAlignmentRight); l.frame = NSMakeRect(0, y, lw, 15); [v addSubview: l];
		NSTextField *t = Text(r[1], 11, NSFontWeightRegular, NSColor.labelColor, NSTextAlignmentLeft); t.frame = NSMakeRect(vx, y, vw, s.height); [v addSubview: t]; y += MAX(14, s.height) + 1;
	}
	v.frame = NSMakeRect(0, 0, kWidth, y + 6); return v;
}
- (NSView *)boxed:(NSString *)text height:(CGFloat)h placeholder:(BOOL)ph
{
	NSView *v = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, h + 12)]; NSTextField *t = Text(text, 11, NSFontWeightRegular, ph ? NSColor.tertiaryLabelColor : NSColor.labelColor, NSTextAlignmentLeft); t.frame = NSMakeRect(kMargin, 4, kWidth - 2 * kMargin, h); t.editable = YES; t.bordered = YES; t.drawsBackground = YES; t.backgroundColor = NSColor.textBackgroundColor; [v addSubview: t]; return v;
}
- (NSView *)checkbox:(NSString *)t on:(BOOL)on at:(CGFloat)y inView:(NSView *)v
{
	NSButton *b = [NSButton checkboxWithTitle: t target: nil action: NULL]; b.frame = NSMakeRect(55, y, 180, 18); b.state = on ? NSControlStateValueOn : NSControlStateValueOff; [v addSubview: b]; return b;
}

- (void)build
{
	NSFileManager *fm = [NSFileManager defaultManager]; NSDictionary *at = [fm attributesOfItemAtPath: path error: NULL]; BOOL folder = FCPathIsFolderLike(path), app = [path.pathExtension isEqualToString: @"app"];
	entry = [FCEntry new]; entry->name = path.lastPathComponent; entry->path = path; [entry refreshAttributes]; struct stat sb; stat(path.fileSystemRepresentation, &sb);
	unsigned long long size = entry->size, disk = (unsigned long long)sb.st_blocks * 512; NSUInteger items = 0; if (folder) size = FolderBytes(path, &disk, &items);
	NSString *kind = FCKindOfPath(path);
	window = [[NSWindow alloc] initWithContentRect: NSMakeRect(10, 100, kWidth, 700) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	window.title = [NSString stringWithFormat: @"%@ Info", path.lastPathComponent]; window.releasedWhenClosed = NO; window.delegate = self; window.representedFilename = path; window.minSize = NSMakeSize(kWidth, 200);
	scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 700)]; scroll.hasVerticalScroller = YES; scroll.drawsBackground = NO; scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
	doc = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 700)]; doc.autoresizingMask = NSViewWidthSizable; scroll.documentView = doc;
	/* header: icon, name, "Modified: Today, 04:03", size at the right, then the tags field */
	header = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 86)]; icon = [[NSImageView alloc] initWithFrame: NSMakeRect(kMargin + 2, 10, 24, 32)]; [header addSubview: icon];
	__weak FCInfoController *w = self; entry->skipThumb = YES; [entry loadIconPixels: 64 changed: ^{ FCInfoController *s = w; if (s) { s->icon.image = s->entry->icon; s->previewBox->image = s->entry->icon; [s->previewBox setNeedsDisplay: YES]; } }];
	NSTextField *nm = Text(path.lastPathComponent, 13, NSFontWeightSemibold, nil, NSTextAlignmentLeft); nm.lineBreakMode = NSLineBreakByTruncatingMiddle; nm.frame = NSMakeRect(49, 10, kWidth - kMargin * 2 - 40 - 60, 17); [header addSubview: nm];
	NSTextField *sz = Text(FCByteString(size), 13, NSFontWeightMedium, nil, NSTextAlignmentRight); sz.frame = NSMakeRect(kWidth - kMargin - 70, 10, 70, 17); [header addSubview: sz];
	NSTextField *md = Text([NSString stringWithFormat: @"Modified: %@", FCRelativeDateString(entry->modified)], 11, NSFontWeightRegular, NSColor.secondaryLabelColor, NSTextAlignmentLeft); md.frame = NSMakeRect(49, 29, kWidth - 49 - kMargin, 15); [header addSubview: md];
	NSTextField *tags = Text(@"Add Tags...", 11, NSFontWeightRegular, NSColor.tertiaryLabelColor, NSTextAlignmentLeft); tags.frame = NSMakeRect(4, 50, kWidth - 8, 30); tags.editable = YES; tags.bordered = YES; tags.identifier = @"tags"; tags.delegate = self; { NSArray *tg = nil; [[NSURL fileURLWithPath: path] getResourceValue: &tg forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; if (tg.count) { tags.stringValue = [tg componentsJoinedByString: @", "]; tags.textColor = NSColor.labelColor; } } [header addSubview: tags]; [doc addSubview: header];
	sections = [NSMutableArray array];
	void (^add)(NSString *, NSString *, BOOL, NSView *) = ^(NSString *key, NSString *title, BOOL def, NSView *body) {
		FCInfoSection *s = [[FCInfoSection alloc] initWithFrame: NSMakeRect(0, 0, kWidth, kSection)]; s->key = key; s->title = title; s->open = PaneOpen(key, def); s->body = body; s->bodyHeight = NSHeight(body.frame); s->owner = self; [s addSubview: body]; [doc addSubview: s]; [sections addObject: s];
	};
	/* General */
	NSString *sizeLine = folder ? [NSString stringWithFormat: @"%@ (%@ on disk) for %lu item%@", FCByteString(size), FCByteString(disk), (unsigned long)items, items == 1 ? @"" : @"s"] : [NSString stringWithFormat: @"%@ (%@ on disk)", FCByteString(size), FCByteString(disk)];
	NSView *g = [self rows: @[ @[ @"Kind", kind ], @[ @"Size", sizeLine ], @[ @"Where", WhereString(path.stringByDeletingLastPathComponent) ], @[ @"Created", FCLongDateString(at[NSFileCreationDate] ?: entry->created) ], @[ @"Modified", FCLongDateString(at[NSFileModificationDate] ?: entry->modified) ] ]];
	CGFloat gy = NSHeight(g.frame); if (!folder && !app) { [self checkbox: @"Stationery pad" on: NO at: gy + 6 inView: g]; gy += 22; } { NSButton *lk = (NSButton *)[self checkbox: @"Locked" on: (sb.st_flags & UF_IMMUTABLE) != 0 at: gy + 6 inView: g]; lk.target = self; lk.action = @selector(lockToggled:); } gy += 26; g.frame = NSMakeRect(0, 0, kWidth, gy);
	add(@"General", @"General", YES, g);
	/* More Info */
	NSMutableArray *mi = [NSMutableArray array]; [mi addObject: @[ @"Last opened", FCLongDateString(at[NSFileModificationDate]) ]];
	CGImageSourceRef src = folder ? NULL : CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath: path], NULL); if (src) { NSDictionary *pr = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL)); CFRelease(src); if (pr[@"PixelWidth"]) { [mi addObject: @[ @"Dimensions", [NSString stringWithFormat: @"%@ × %@", pr[@"PixelWidth"], pr[@"PixelHeight"]] ]]; if (pr[@"ColorModel"]) [mi addObject: @[ @"Color space", pr[@"ColorModel"] ]]; } }
	add(@"MetaData", @"More Info", NO, [self rows: mi]);
	/* Name & Extension */
	NSView *ne = [self boxed: path.lastPathComponent height: 20 placeholder: NO]; { NSTextField *nf = (NSTextField *)ne.subviews[0]; nf.identifier = @"name"; nf.delegate = self; NSNumber *hx = nil; [[NSURL fileURLWithPath: path] getResourceValue: &hx forKey: NSURLHasHiddenExtensionKey error: NULL]; NSButton *b = [NSButton checkboxWithTitle: @"Hide extension" target: self action: @selector(hideExtToggled:)]; b.frame = NSMakeRect(kMargin, 36, 180, 18); b.state = hx.boolValue ? NSControlStateValueOn : NSControlStateValueOff; [ne addSubview: b]; ne.frame = NSMakeRect(0, 0, kWidth, 62); }
	add(@"Name", @"Name & Extension", NO, ne);
	{ NSView *cm = [self boxed: ReadComment(path) height: 50 placeholder: NO]; NSTextField *cf = (NSTextField *)cm.subviews[0]; cf.identifier = @"comments"; cf.delegate = self; add(@"Comments", @"Comments", NO, cm); }
	/* Open with */
	NSString *appName = nil; if (!folder) { NSURL *u = [[NSWorkspace sharedWorkspace] URLForApplicationToOpenURL: [NSURL fileURLWithPath: path]]; appName = u.lastPathComponent.stringByDeletingPathExtension; }
	NSView *ow = [self rows: @[ @[ @"", appName.length ? appName : @"None" ] ]]; add(@"OpenWith", @"Open with", NO, ow);
	/* Preview */
	NSView *pv = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 228)]; previewBox = [[FCInfoPreviewBox alloc] initWithFrame: NSMakeRect(16, 8, 216, 210)]; previewBox->image = entry->icon; if (!folder && size < 1000000 && ([kind hasPrefix: @"Plain Text"] || [kind hasPrefix: @"TXT"] || [path.pathExtension.lowercaseString isEqualToString: @"txt"] || [path.pathExtension.lowercaseString isEqualToString: @"csv"])) { NSData *d = [NSData dataWithContentsOfFile: path]; if (d.length > 3000) d = [d subdataWithRange: NSMakeRange(0, 3000)]; if (d.length) previewBox->text = [[NSString alloc] initWithData: d encoding: NSUTF8StringEncoding]; } [pv addSubview: previewBox]; add(@"Preview", @"Preview", YES, pv);
	/* Sharing & Permissions */
	FCPermView *pv2 = [[FCPermView alloc] initForPath: path]; pv2->info = self; permView = pv2; add(@"Privileges", @"Sharing & Permissions", YES, pv2);
	[self relayout];
	/* the content goes into the window only now, when it is complete: a layer tree that is in a window before the window is on screen is committed (and drawn) at the first turn of the run loop in the building code, before the window has taken the appearance, and the
	 * window server keeps the ink of that first commit (black text on the dark glass in Dark: FINDER-PIXEL-DIFF.md 'Dark ink') */
	window.contentView = scroll;
}
- (void)relayoutAfterPermissions { for (FCInfoSection *x in sections) if ([x->key isEqualToString: @"Privileges"]) { x->bodyHeight = NSHeight(permView.frame); } [self relayout]; }
- (void)relayout
{
	CGFloat y = NSHeight(header.frame);
	for (FCInfoSection *s in sections) { CGFloat h = kSection + (s->open ? s->bodyHeight : 0); s.frame = NSMakeRect(0, y, kWidth, h); s->body.hidden = !s->open; s->body.frame = NSMakeRect(0, kSection, kWidth, s->bodyHeight); [s setNeedsDisplay: YES]; y += h; }
	doc.frame = NSMakeRect(0, 0, kWidth, y + 8);
}
- (void)windowWillClose:(NSNotification *)n { [gInfo removeObjectForKey: path]; }
@end

void FCShowGetInfo(NSString *path)
{
	if (!gInfo) gInfo = [NSMutableDictionary dictionary]; FCInfoController *c = gInfo[path]; if (c) { [c->window makeKeyAndOrderFront: nil]; return; }
	c = [FCInfoController new]; c->path = path; [c build]; gInfo[path] = c; [c->window makeKeyAndOrderFront: nil]; [c->window makeFirstResponder: nil];
}

/* test aids (FCBrowser.m FCTestAid): "infoacl PATH SPEC" adds an access control entry (u:name / g:name), "infounlock PATH PASSWORD" opens the lock as the password panel does */
void FCInfoAddACL(NSString *path, NSString *spec) { FCInfoController *c = gInfo[path]; if (!c) return; FCPermView *v = c->permView; [v run: @[ @"/usr/libexec/pearos/bsd/setfacl", @"-m", [NSString stringWithFormat: @"%@:%@", spec, AclBits(1, v->folder)], path ]]; [v reload]; }
void FCInfoUnlock(NSString *path, NSString *pw) { FCInfoController *c = gInfo[path]; if (!c) return; FCPermView *v = c->permView; [v lockClicked: nil]; v->pwField.stringValue = pw; [v authOK: nil]; }
void FCInfoCollapse(NSString *path) { FCInfoController *c = gInfo[path]; if (!c) return; for (FCInfoSection *x in c->sections) x->open = [x->key isEqualToString: @"Privileges"]; [c relayout]; }
