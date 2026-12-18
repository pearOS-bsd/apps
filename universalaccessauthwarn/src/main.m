/* universalAccessAuthWarn (com.apple.accessibility.universalAccessAuthWarn): "“App” would like to control this computer using accessibility features."
 * LAYOUT AND BUTTONS FROM THE BUNDLE (Mac VM, macOS 26.7.2, 2026-12-18; the dialog itself was NOT raised by a real request): the nib SecurityWarning of the Mac's own bundle,
 * loaded at run time (common/SystemNib.h): window 461 x 181, the NSSecurity image 64 x 64 with a 30 x 30 badge, a stack view 340 x 72 for the bold title ("LongBoldText") and the
 * detail text, a button row with "Open System Settings" (159 x 24), "Deny" (55 x 24) and a help button (24 x 24); separate item views: the title (340 x 16), the detail
 * ("Grant access to this application in Privacy & Security settings, located in System Settings." 340 x 32), a details disclosure, and "Do not show this warning again for
 * this application." (not used here).  The texts of the nib's placeholders come from Localizable.loctable: message.title.formatter.{accessibility,events,listenevents,
 * screencapture,remotedesktop}, message.details.{standard,remotedesktop}.  Mach service of the Mac job: com.apple.universalaccessAuthWarn; its XPC message was NOT seen.
 * Where the bundle is missing a plain NSAlert with the same texts and buttons is shown (layout NOT the original's).
 * Started as  universalAccessAuthWarn --type accessibility|events|listenevents|screencapture|remotedesktop --app NAME .  Open System Settings opens the Privacy pane.
 * Written for pearOS, BSD-2-Clause. */
#import <Cocoa/Cocoa.h>
#import "SystemNib.h"

static NSString *const kApp = @"/System/Library/PrivateFrameworks/UniversalAccess.framework/Versions/A/Resources/universalAccessAuthWarn.app";
static NSString *T(NSString *k, NSString *fb) {
	NSBundle *b = [NSBundle bundleWithPath: kApp]; NSString *miss = @"\x01m"; NSString *s = b ? [b localizedStringForKey: k value: miss table: @"Localizable"] : nil; return (s && ![s isEqual: miss]) ? s : fb;
}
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
		NSArray *objs = PearSystemNib(kApp, @"SecurityWarning"); NSWindow *w = PearNibWindow(objs, 0);
		if (w) {
			NSStackView *stack = PearFind(w.contentView, [NSStackView class], nil); CGFloat grow = 0;
			NSMutableArray<NSTextField *> *fields = [NSMutableArray array];
			for (id o in objs) if ([o isKindOfClass: [NSView class]] && ![o isKindOfClass: [NSWindow class]]) {
				NSTextField *f = PearFind(o, [NSTextField class], nil);
				if (f && [f.stringValue hasPrefix: @"LongBoldText"]) { f.stringValue = title; f.font = [NSFont boldSystemFontOfSize: 13]; [fields addObject: f]; [stack addArrangedSubview: o]; }
				else if (f && [f.stringValue hasPrefix: @"Grant access"]) { f.stringValue = detail; [fields addObject: f]; [stack addArrangedSubview: o]; }
			}
			for (NSTextField *f in fields) {   /* wrap to the stack's width and grow the window for the extra lines */
				f.lineBreakMode = NSLineBreakByWordWrapping; f.maximumNumberOfLines = 0; f.preferredMaxLayoutWidth = 338;
				NSSize s = [f.cell cellSizeForBounds: NSMakeRect(0, 0, 338, 10000)]; CGFloat extra = s.height - NSHeight(f.frame); if (extra > 0) { f.frame = NSMakeRect(1, 0, 338, s.height); f.superview.frame = NSMakeRect(0, 0, 340, s.height); grow += extra; }
			}
			PearWalk(w.contentView, ^(NSView *v) { if ([v isKindOfClass: [NSButton class]] && ![v isKindOfClass: [NSPopUpButton class]]) { NSButton *b = (NSButton *)v; if ([b.title isEqual: @"Open System Settings"] || [b.title isEqual: @"Deny"]) { b.target = h; b.action = @selector(pressed:); } else if (b.title.length == 0 && NSWidth(b.frame) == 24) { b.target = h; b.action = @selector(help:); } } });
			if (grow > 0) { NSRect f = w.frame; f.size.height += grow; f.origin.y -= grow; [w setFrame: f display: NO]; stack.frame = NSMakeRect(101, 57, 340, 72 + grow); }
			[w.contentView setNeedsLayout: YES]; [w center]; [w setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole]; [w makeKeyAndOrderFront: nil]; [NSApp runModalForWindow: w];
		} else {   /* our own window with the nib's geometry (content 461 x 149); the title is bold, the stack's 340 points wide */
			w = PearFallbackWindow(@"", NSMakeSize(461, 149), NSWindowStyleMaskTitled, @[
				@"i|20,65,64,64|lock.shield", @"lw|101,100,340,29|", @"lw|101,57,340,40|", @"db|215,20,159,24|Open System Settings", @"b|386,20,55,24|Deny", @"b|20,20,24,24|"]);
			NSMutableArray<NSTextField *> *labels = [NSMutableArray array];
			for (NSView *v in w.contentView.subviews) if ([v isKindOfClass: [NSTextField class]]) [labels addObject: (NSTextField *)v];
			labels[0].stringValue = title; labels[0].font = [NSFont boldSystemFontOfSize: 13]; labels[1].stringValue = detail;
			PearWalk(w.contentView, ^(NSView *v) { if ([v isKindOfClass: [NSButton class]]) { NSButton *b = (NSButton *)v; if ([b.title isEqual: @"Open System Settings"] || [b.title isEqual: @"Deny"]) { b.target = h; b.action = @selector(pressed:); } else if (b.title.length == 0) { b.bezelStyle = NSBezelStyleHelpButton; b.target = h; b.action = @selector(help:); } } });
			[w center]; [w setAccessibilitySubrole: NSAccessibilitySystemDialogSubrole]; [w makeKeyAndOrderFront: nil]; [NSApp runModalForWindow: w];
			fprintf(stderr, "universalAccessAuthWarn: layout=own\n");
		}
		if (h.open) [[NSWorkspace sharedWorkspace] openURL: [NSURL URLWithString: [@"x-apple.systempreferences:com.apple.preference.security?" stringByAppendingString: pane[type] ?: @"Privacy_Accessibility"]]];
	}
	return 0;
}
