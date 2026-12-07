/* Rename for the views that have no field of their own for it (the column view's NSBrowser, the gallery's strip): a small panel with the name, Return renames, Esc cancels.  The icon and list views edit the name in place, as the real Finder does. */
#import "FCCommon.h"

@interface FCRenameController : NSObject <FCParityTextDelegate>
@property (strong) NSPanel *panel; @property (strong) NSTextField *field; @property (copy) NSString *path; @property (copy) void (^done)(NSString *);
@end
@implementation FCRenameController
- (void)show
{
	if (!self.panel) { NSPanel *p = [[NSPanel alloc] initWithContentRect: NSMakeRect(0, 0, 340, 76) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskUtilityWindow backing: NSBackingStoreBuffered defer: NO]; p.title = @"Rename"; p.releasedWhenClosed = NO; p.floatingPanel = YES; p.hidesOnDeactivate = NO; self.panel = p;
		NSView *v = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 340, 76)]; p.contentView = v; self.field = [[NSTextField alloc] initWithFrame: NSMakeRect(16, 24, 308, 24)]; self.field.delegate = self; [v addSubview: self.field]; }
	self.field.stringValue = self.path.lastPathComponent; NSWindow *w = NSApp.keyWindow; if (w) { NSRect f = w.frame; [self.panel setFrameTopLeftPoint: NSMakePoint(NSMidX(f) - 170, NSMaxY(f) - 120)]; } else [self.panel center];
	[NSApp activateIgnoringOtherApps: YES]; [self.panel makeKeyAndOrderFront: nil]; [self.panel makeFirstResponder: self.field]; [self.field selectText: nil];
}
- (BOOL)control:(NSControl *)c textView:(NSTextView *)tv doCommandBySelector:(SEL)sel
{
	if (sel == @selector(insertNewline:)) { NSString *n = self.field.stringValue, *to = nil; [self.panel orderOut: nil]; if (n.length && ![n isEqualToString: self.path.lastPathComponent]) to = FCRenamePath(self.path, n); if (self.done) self.done(to); return YES; }
	if (sel == @selector(cancelOperation:)) { [self.panel orderOut: nil]; return YES; } return NO;
}
@end
void FCShowRenamePanel(NSString *path, void (^done)(NSString *newPath)) { static FCRenameController *c; if (!c) c = [FCRenameController new]; c.path = path; c.done = done; [c show]; }
