#import "FCGetInfo.h"
#import "FCEntry.h"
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

@interface FCInfoController : NSObject <NSWindowDelegate, NSTextFieldDelegate>
{ @public NSString *path; NSWindow *window; NSScrollView *scroll; NSView *doc; NSView *header; NSMutableArray *sections; FCEntry *entry; NSImageView *icon; FCInfoPreviewBox *previewBox; }
- (void)relayout;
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
	NSMutableData *d = [NSMutableData dataWithLength: (NSUInteger)n]; if (get(path.fileSystemRepresentation, kCommentAttr.UTF8String, d.mutableBytes, (size_t)n, 0, 0) != n) return @""; id o = [NSPropertyListSerialization propertyListWithData: d options: 0 format: NULL error: NULL]; return [o isKindOfClass: [NSString class]] ? o : @"";
}
static void WriteComment(NSString *path, NSString *c)
{
	int (*set)(const char *, const char *, const void *, size_t, uint32_t, int) = dlsym(RTLD_DEFAULT, "setxattr"); int (*rem)(const char *, const char *, int) = dlsym(RTLD_DEFAULT, "removexattr"); if (!set) return;
	if (!c.length) { if (rem) rem(path.fileSystemRepresentation, kCommentAttr.UTF8String, 0); return; }
	NSData *d = [NSPropertyListSerialization dataWithPropertyList: c format: NSPropertyListBinaryFormat_v1_0 options: 0 error: NULL]; if (d) set(path.fileSystemRepresentation, kCommentAttr.UTF8String, d.bytes, d.length, 0, 0);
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
	doc = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 700)]; doc.autoresizingMask = NSViewWidthSizable; scroll.documentView = doc; window.contentView = scroll;
	/* header: icon, name, "Modified: Today, 04:03", size at the right, then the tags field */
	header = [[FCFlipped alloc] initWithFrame: NSMakeRect(0, 0, kWidth, 86)]; icon = [[NSImageView alloc] initWithFrame: NSMakeRect(kMargin + 2, 10, 24, 32)]; [header addSubview: icon];
	__weak FCInfoController *w = self; [entry loadIconPixels: 64 changed: ^{ FCInfoController *s = w; if (s) { s->icon.image = s->entry->icon; s->previewBox->image = s->entry->icon; [s->previewBox setNeedsDisplay: YES]; } }];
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
	struct passwd *pw = getpwuid(sb.st_uid); struct group *gr = getgrgid(sb.st_gid); NSMutableArray *pr = [NSMutableArray array];
	[pr addObject: @[ @"You can", (sb.st_mode & 0200) ? @"read and write" : (sb.st_mode & 0400) ? @"read only" : @"not read or write" ]];
	[pr addObject: @[ pw ? [NSString stringWithFormat: @"%s (Me)", pw->pw_name] : @"owner", Privilege((sb.st_mode >> 6) & 7) ]]; [pr addObject: @[ gr ? @(gr->gr_name) : @"group", Privilege((sb.st_mode >> 3) & 7) ]]; [pr addObject: @[ @"everyone", Privilege(sb.st_mode & 7) ]];
	add(@"Privileges", @"Sharing & Permissions", YES, [self permissionRows: pr modes: @[ @((sb.st_mode >> 6) & 7), @((sb.st_mode >> 3) & 7), @(sb.st_mode & 7) ] shifts: @[ @6, @3, @0 ]]);
	[self relayout];
}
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
