/* universalAccessAuthWarn (com.apple.accessibility.universalAccessAuthWarn): "“App” would like to control this computer using accessibility features."
 * LAYOUT AND BUTTONS FROM THE BUNDLE (Mac VM, macOS 26.7.2, 2026-12-18; the dialog itself was NOT raised by a real request): the nib SecurityWarning of the Mac's own bundle,
 * loaded at run time (common/SystemNib.h): window 461 x 181, the NSSecurity image 64 x 64 with a 30 x 30 badge, a stack view 340 x 72 for the bold title ("LongBoldText") and the
 * detail text, a button row with "Open System Settings" (159 x 24), "Deny" (55 x 24) and a help button (24 x 24); separate item views: the title (340 x 16), the detail
 * ("Grant access to this application in Privacy & Security settings, located in System Settings." 340 x 32), a details disclosure, and "Do not show this warning again for
 * this application." (not used here).  The texts of the nib's placeholders come from Localizable.loctable: message.title.formatter.{accessibility,events,listenevents,
 * screencapture,remotedesktop}, message.details.{standard,remotedesktop}.  Mach service of the Mac job: com.apple.universalaccessAuthWarn; its XPC message was NOT seen.
 * Where the bundle is missing a plain NSAlert with the same texts and buttons is shown (layout NOT the original's).
 * Started as  universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME .  Open System Settings opens the Privacy pane.
 * UPDATE 2026-12-19: the window is built from OUR layout/SecurityWarning.json (common/PearLayout.h), the texts come from OUR Resources/en.lproj; the Mac's nib and loctable
 * are read only with PEAR_APPLE_RESOURCES=1 (dev comparison).  See README.md.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemBundle.h"
#import "SystemNib.h"
#import "PearLayout.h"

static NSString *const kApp = @"/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/universalAccessAuthWarn.app";
static NSString *T(NSString *k, NSString *fb) { return PearBundleString(kApp, @"Localizable", k, fb); }   /* OUR Resources/en.lproj/Localizable.strings first */
@interface H : NSObject @property (nonatomic) BOOL open; @end
@implementation H
- (void)pressed: (NSButton *)b { self.open = [b.title isEqual: @"Open System Settings"]; [NSApp stopModal]; }
- (void)help: (id)s { [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: @"https://support.apple.com/guide/mac-help/mh43185"]]; }
@end

int main(int argc, const char *argv[]) {
	@autoreleasepool {
		NSApplication *app = NSApplication.sharedApplication; app.activationPolicy = NSApplicationActivationPolicyAccessory;
		NSString *type = @"accessibility", *name = T(@"unknown.application", @"Application");
		for (int i = 1; i + 1 < argc; i++) { if (!strcmp(argv[i], "--type")) type = @(argv[i + 1]); if (!strcmp(argv[i], "--app")) name = @(argv[i + 1]); }
		NSDictionary *fb = @{ @"accessibility": @"“%@” would like to control this computer using accessibility features.", @"events": @"“%@” would like to control this computer using accessibility features.",
			@"listenevents": @"“%@” would like to receive keystrokes from any application.", @"screencapture": @"“%@” would like to record this computer’s screen and audio.", @"remotedesktop": @"“%@” would like to allow for this computer to be controlled remotely" };
		NSDictionary *pane = @{ @"accessibility": @"Privacy_Accessibility", @"events": @"Privacy_Accessibility", @"listenevents": @"Privacy_ListenEvent", @"screencapture": @"Privacy_ScreenCapture", @"remotedesktop": @"Privacy_RemoteDesktop" };
		NSString *title = [NSString stringWithFormat: T([@"message.title.formatter." stringByAppendingString: type], fb[type] ?: fb[@"accessibility"]), name];
		NSString *detail = [type isEqual: @"remotedesktop"] ? T(@"message.details.remotedesktop", @"This will allow anyone using this app to view or control your computer. Only allow access if you trust the person who may be viewing or controlling your computer with this app. You can control access in Privacy & Security settings.") : T(@"message.details.standard", @"Grant access to this application in Privacy & Security settings, located in System Settings.");
		H *h = [H new]; [NSApp activateIgnoringOtherApps: YES];
		NSArray *objs = PearSystemNib(kApp, @"SecurityWarning"); NSWindow *w = PearNibWindow(objs, 0);   /* nil unless PEAR_APPLE_RESOURCES=1 */
		if (!w) {   /* OUR window and item views from layout/SecurityWarning.json */
			NSDictionary *L = PearLayoutLoad(@"SecurityWarning"); w = PearLayoutWindow(L, @"main", h);
			if (w) { NSMutableArray *a = [NSMutableArray arrayWithObject: w]; for (NSString *oid in @[@"titleItem", @"detailItem"]) { NSView *v = PearLayoutObject(L, oid, h); if (v) [a addObject: v]; } objs = a; fprintf(stderr, "universalAccessAuthWarn: layout=own\n"); }
		}
		if (w) {
			/* The nib's stack (340 wide, horizontal in the nib; the app makes it a column) holds the bold title over the detail text, 8 points apart: the title and
			 * the detail are put one under the other by hand at the stack's place (x 101, bottom 57), the picture's top is the column's top, the window is as high as
			 * the column needs: top margin 20, the column or the 64-point picture, 8, the button row (34 high at y 15), 15 (149 high for a two-line title and detail). */
			NSStackView *stack = PearFind(w.contentView, [NSStackView class], nil); NSView *titleItem = nil, *detailItem = nil; NSTextField *tf = nil, *df = nil;
			for (id o in objs) if ([o isKindOfClass: [NSView class]] && ![o isKindOfClass: [NSWindow class]]) {
				NSTextField *f = PearFind(o, [NSTextField class], nil);
				if (f && [f.stringValue hasPrefix: @"LongBoldText"]) { f.stringValue = title; f.font = [NSFont boldSystemFontOfSize: 13]; tf = f; titleItem = o; }
				else if (f && [f.stringValue hasPrefix: @"Grant access"]) { f.stringValue = detail; df = f; detailItem = o; }
			}
			CGFloat hT = 0, hD = 0;
			for (NSTextField *f in @[tf, df]) {   /* wrap to the column's width: the item is as high as its lines */
				f.lineBreakMode = NSLineBreakByWordWrapping; f.maximumNumberOfLines = 0; f.preferredMaxLayoutWidth = 334;
				CGFloat ht = ceil([f.cell cellSizeForBounds: NSMakeRect(0, 0, 338, 10000)].height); f.frame = NSMakeRect(1, 0, 338, ht); f.superview.frame = NSMakeRect(0, 0, 340, ht);
				if (f == tf) hT = ht; else hD = ht;
			}
			CGFloat colH = hT + 8 + hD, top = 57 + MAX(colH, 64), H = top + 20; NSView *c = w.contentView; [stack removeFromSuperview];
			[w setContentSize: NSMakeSize(NSWidth(c.frame), H)];
			titleItem.frame = NSMakeRect(101, top - hT, 340, hT); [c addSubview: titleItem]; detailItem.frame = NSMakeRect(101, top - hT - 8 - hD, 340, hD); [c addSubview: detailItem];
			for (NSView *v in c.subviews) if ([v isKindOfClass: [NSImageView class]]) { if (NSWidth(v.frame) > 40) v.frame = NSMakeRect(20, top - 64, 64, 64); else v.frame = NSMakeRect(55, top - 64 - 4, 30, 30); }
			PearWalk(w.contentView, ^(NSView *v) { if ([v isKindOfClass: [NSButton class]] && ![v isKindOfClass: [NSPopUpButton class]]) { NSButton *b = (NSButton *)v; if ([b.title isEqual: @"Open System Settings"] || [b.title isEqual: @"Deny"]) { b.target = h; b.action = @selector(pressed:); } else if (b.title.length == 0 && NSWidth(b.frame) == 24) { b.target = h; b.action = @selector(help:); } } });
			[w center]; [w setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole]; [w makeKeyAndOrderFront: nil]; PearDumpTree(w); [NSApp runModalForWindow: w];
		} else fprintf(stderr, "universalAccessAuthWarn: layout/SecurityWarning.json not found\n");
		if (h.open) [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: [@"x-apple.systempreferences:com.apple.preference.security?" stringByAppendingString: pane[type] ?: @"Privacy_Accessibility"]]];
	}
	return 0;
}
