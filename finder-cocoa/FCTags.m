/* Tags… (File menu, context menu, the toolbar's Edit Tags button): a small panel with the seven colour tags and a field for other tags; a click on a colour puts the tag on the selection or takes it off when every
 * selected item has it, Return in the field adds the typed tags (comma separated).  The tags are the files' user tags (kCFURLTagNamesKey: com.apple.metadata:_kMDItemUserTags), as the File menu's colour row. */
#import "FCCommon.h"
#import "FCBrowser.h"

@interface FCTagsController : NSObject <FCParityTextDelegate>
@property (strong) NSPanel *panel; @property (strong) NSTextField *field; @property (copy) NSArray<NSString *> *paths; @property (strong) NSMutableArray<NSButton *> *rows;
@end
static NSArray<NSString *> *TagsOf(NSString *p) { NSArray *t = nil; [[NSURL fileURLWithPath: p] getResourceValue: &t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; return t ?: @[]; }
@implementation FCTagsController
- (NSArray *)names { return @[ @"Red", @"Orange", @"Yellow", @"Green", @"Blue", @"Purple", @"Gray" ]; }
- (NSColor *)colorFor:(NSUInteger)i { CGFloat c[7][3] = { { 1, .27, .23 }, { 1, .62, .04 }, { 1, .84, .04 }, { .19, .82, .35 }, { .04, .52, 1 }, { .75, .35, .95 }, { .6, .6, .62 } }; return [NSColor colorWithSRGBRed: c[i][0] green: c[i][1] blue: c[i][2] alpha: 1]; }
- (BOOL)allHave:(NSString *)tag { if (!self.paths.count) return NO; for (NSString *p in self.paths) if (![TagsOf(p) containsObject: tag]) return NO; return YES; }
- (void)show:(NSArray<NSString *> *)paths
{
	self.paths = paths; if (!paths.count) return;
	if (!self.panel) {
		NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 250, 270) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow backing: NSBackingStoreBuffered defer: NO]; p.title = @"Tags"; p.releasedWhenClosed = NO; p.floatingPanel = YES; p.hidesOnDeactivate = NO; self.panel = p;
		NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 250, 270)]; p.contentView = v;
		self.field = [[NSTextField alloc] initWithFrame: NSMakeRect(12, 236, 226, 24)]; self.field.delegate = self; [self.field setValue: @"Add or remove tags" forKey: @"placeholderString"]; [v addSubview: self.field];
		self.rows = [NSMutableArray array]; for (NSUInteger i = 0; i < 7; i++) { NSButton *b = [NSButton checkboxWithTitle: [self names][i] target: self action: @selector(toggle:)]; b.frame = NSMakeRect(34, 206 - i * 26, 200, 20); b.tag = (NSInteger)i; [v addSubview: b]; [self.rows addObject: b]; NSTextField *dot = [NSTextField labelWithString: @"●"]; dot.textColor = [self colorFor: i]; dot.frame = NSMakeRect(14, 206 - i * 26, 18, 20); [v addSubview: dot]; }
	}
	for (NSButton *b in self.rows) b.state = [self allHave: [self names][(NSUInteger)b.tag]] ? NSControlStateValueOn : NSControlStateValueOff; self.field.stringValue = @"";
	NSWindow *w = [FCBrowser frontBrowser].window; if (w) { NSRect f = w.frame; [self.panel setFrameTopLeftPoint: NSMakePoint(NSMaxX(f) - 270, NSMaxY(f) - 60)]; } else [self.panel center];
	[NSApp activateIgnoringOtherApps: YES]; [self.panel makeKeyAndOrderFront: nil]; [self.panel makeFirstResponder: self.field];
}
- (void)apply:(NSString *)tag on:(BOOL)on
{
	for (NSString *p in self.paths) { NSMutableArray *t = [TagsOf(p) mutableCopy]; if (on && ![t containsObject: tag]) [t addObject: tag]; else if (!on) [t removeObject: tag]; [[NSURL fileURLWithPath: p] setResourceValue: t forKey: (__bridge NSString *)kCFURLTagNamesKey error: NULL]; }
	[[FCController shared].activeContext reloadContents];
}
- (void)toggle:(NSButton *)b { [self apply: [self names][(NSUInteger)b.tag] on: b.state == NSControlStateValueOn]; }
- (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel
{
	if (sel == @selector(insertNewline:)) { for (NSString *x in [self.field.stringValue componentsSeparatedByString: @","]) { NSString *y = [x stringByTrimmingCharactersInSet: NSCharacterSet.whitespaceCharacterSet]; if (y.length) [self apply: y on: YES]; } [self.panel orderOut: nil]; return YES; }
	if (sel == @selector(cancelOperation:)) { [self.panel orderOut: nil]; return YES; } return NO;
}
@end
void FCShowTags(NSArray<NSString *> *paths) { static FCTagsController *c; if (!c) c = [FCTagsController new]; [c show: paths]; }
