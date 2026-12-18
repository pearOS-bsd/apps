/* Certificate Assistant (com.apple.CertificateAssistant 5.0 / 55202) on the Mac's AppKit and Security.  Window 616 x 446 with the assistant pages
 * measured on the Mac VM (macOS 26.7.2): Introduction (Continue), Options ("What would you like to do?", six choices, Learn More..., Go Back, Continue),
 * Create Your Certificate (Name, Identity Type, Certificate Type, "Let me override defaults", Create; the window grows by 17).  Menus: File (Open CSR...,
 * Open CA Configuration File..., Page Setup..., Print...), Edit, Window; no Help menu.  Create makes a 2048-bit RSA key in the login keychain and a
 * self-signed certificate (SecGenerateSelfSignedCertificate, found at run time) and adds it to the keychain; the other five choices of the Options page
 * are not written (Continue says so), "Let me override defaults" and the other identity / certificate types are not measured.  The picture on the left
 * of the original is Apple's artwork: left blank.  Written for pearOS (docs/development/apps/certificateassistant.md). */
#import <Cocoa/Cocoa.h>
#import <Security/Security.h>
#import <dlfcn.h>
#import "../../common/QuickMenu.h"

@interface FlippedView : NSView @end
@implementation FlippedView - (BOOL)isFlipped { return YES; } @end

static NSString *CreateSelfSigned(NSString *name) {
	typedef SecCertificateRef (*GenFn)(CFArrayRef, CFDictionaryRef, SecKeyRef, SecKeyRef); GenFn gen = (GenFn)dlsym(RTLD_DEFAULT, "SecGenerateSelfSignedCertificate");
	if (!gen) return @"This system's Security framework has no self-signed certificate generator.";
	NSDictionary *ka = @{ (id)kSecAttrKeyType: (id)kSecAttrKeyTypeRSA, (id)kSecAttrKeySizeInBits: @2048, (id)kSecAttrLabel: name, (id)kSecAttrIsPermanent: @YES }; CFErrorRef err = NULL;
	SecKeyRef priv = SecKeyCreateRandomKey((CFDictionaryRef)ka, &err); if (!priv) return [NSString stringWithFormat: @"Could not create the key pair: %@", (__bridge_transfer NSError *)err];
	SecKeyRef pub = SecKeyCopyPublicKey(priv); NSArray *subject = @[ @[ @[ @"2.5.4.3", name ] ] ];
	SecCertificateRef cert = gen((__bridge CFArrayRef)subject, (__bridge CFDictionaryRef)@{ @"kSecCertificateKeyUsage": @0 }, pub, priv); if (!cert) { CFRelease(pub); CFRelease(priv); return @"The certificate could not be generated."; }
	OSStatus st = SecItemAdd((__bridge CFDictionaryRef)@{ (id)kSecClass: (id)kSecClassCertificate, (id)kSecValueRef: (__bridge id)cert, (id)kSecAttrLabel: name }, NULL);
	CFRelease(cert); CFRelease(pub); CFRelease(priv); return st == errSecSuccess || st == errSecDuplicateItem ? nil : [NSString stringWithFormat: @"The certificate could not be stored in the keychain (%d).", (int)st];
}

@interface CAApp : NSObject <NSApplicationDelegate>
@property (strong) NSWindow *win; @property (strong) FlippedView *root; @property (assign) int page; @property (strong) NSMutableArray<NSButton *> *radios; @property (strong) NSTextField *nameField;
@end
@implementation CAApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Certificate Assistant", @[ @[ @"File", @"Open CSR…", @"Open CA Configuration File…", @"-", @"Page Setup…|runPageLayout:|P", @"Print…" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a" ] ], nil, self);
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 616, 414) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Certificate Assistant"; self.win.releasedWhenClosed = NO; self.root = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 616, 414)]; self.win.contentView = self.root; [self show: 0];
	[self.win makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSTextField *)text: (NSString *)s font: (NSFont *)f frame: (NSRect)r { NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = f; t.frame = r; [self.root addSubview: t]; return t; }
- (NSButton *)button: (NSString *)t x: (CGFloat)x y: (CGFloat)y w: (CGFloat)w action: (SEL)a { NSButton *b = [NSButton buttonWithTitle: t target: self action: a]; b.frame = NSMakeRect(x, y, w, 24); [self.root addSubview: b]; return b; }
- (void)show: (int)page {
	self.page = page; [self.root.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; CGFloat H = page == 2 ? 431 : 414; NSRect fr = self.win.frame; NSRect nf = [self.win frameRectForContentRect: NSMakeRect(0, 0, 616, H)]; NSRect sf = NSScreen.screens[0].frame; nf.origin = self.win.isVisible ? NSMakePoint(fr.origin.x, NSMaxY(fr) - nf.size.height) : NSMakePoint(332, NSMaxY(sf) - 111 - nf.size.height); [self.win setFrame: nf display: YES]; self.root.frame = NSMakeRect(0, 0, 616, H);
	NSString *title = @[ @"Introduction", @"Options", @"Create Your Certificate" ][page]; NSFont *b = [NSFont boldSystemFontOfSize: 13], *r = [NSFont systemFontOfSize: 12];
	[self text: title font: b frame: NSMakeRect(176, 15, 418, 18)]; NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(178, 44, 418, H - 44 - 50)]; box.boxType = NSBoxCustom; box.borderColor = NSColor.separatorColor; box.borderWidth = 1; box.fillColor = NSColor.textBackgroundColor; box.contentViewMargins = NSZeroSize; [self.root addSubview: box];
	CGFloat by = H - 42;
	if (page == 0) {
		[self text: @"This assistant will help you create a “digital certificate”, which keeps your information secure by verifying your identity when you transfer information over a network or the Internet.\n\nA certificate is considered a part of your digital identity as a user of a network or the Internet. Your identity is stored in your keychain.\n\nYou can use this assistant to create a certificate for yourself (a “self-signed” certificate) or create a Certificate Authority (CA) that enables you to issue certificates to others. You can also request a certificate from a CA or view and evaluate certificates you receive from others." font: r frame: NSMakeRect(194, 52, 388, 260)];
		[self button: @"Continue" x: 501 y: by w: 95 action: @selector(next:)];
	} else if (page == 1) {
		[self text: @"What would you like to do?" font: r frame: NSMakeRect(194, 56, 388, 18)]; self.radios = [NSMutableArray array];
		NSArray *opts = @[ @"Create a certificate for yourself", @"Create a Certificate Authority (CA)", @"Use your CA to create a certificate for someone else", @"Request a certificate from an existing CA", @"Set the default CA", @"View and evaluate certificates" ];
		for (NSUInteger i = 0; i < opts.count; i++) { NSButton *rb = [NSButton radioButtonWithTitle: opts[i] target: self action: @selector(pickRadio:)]; rb.frame = NSMakeRect(223, 104 + 18 * i, 360, 18); rb.state = i == 0; rb.tag = i; [self.root addSubview: rb]; [self.radios addObject: rb]; }
		[self button: @"Learn More…" x: 194 y: 324 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 393 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 501 y: by w: 95 action: @selector(next:)];
	} else {
		[self text: @"Please specify some certificate information below:" font: r frame: NSMakeRect(194, 56, 388, 18)];
		[self text: @"You are about to create a secure email (S/MIME) certificate. The key pair created will be 2048-bit RSA. If you want to change these defaults, click “Let me override defaults.”" font: [NSFont systemFontOfSize: 10] frame: NSMakeRect(194, 78, 388, 30)];
		NSArray *lab = @[ @"Name:", @"Identity Type:", @"Certificate Type:" ]; for (int i = 0; i < 3; i++) { NSTextField *l = [NSTextField labelWithString: lab[i]]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(194, 124 + 32.5 * i, 101, 17); [self.root addSubview: l]; }
		self.nameField = [NSTextField textFieldWithString: NSFullUserName()]; self.nameField.frame = NSMakeRect(302, 120, 258, 22); [self.root addSubview: self.nameField];
		NSPopUpButton *p1 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(300, 152, 262, 25) pullsDown: NO]; [p1 addItemWithTitle: @"Self Signed Root"]; [self.root addSubview: p1];
		NSPopUpButton *p2 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(300, 185, 262, 25) pullsDown: NO]; [p2 addItemWithTitle: @"S/MIME (Email)"]; [self.root addSubview: p2];
		NSButton *ov = [NSButton checkboxWithTitle: @"Let me override defaults" target: nil action: nil]; ov.frame = NSMakeRect(310, 224, 250, 18); ov.enabled = NO; [self.root addSubview: ov];
		[self text: @"(i.e. extensions, destination keychain, etc.)" font: [NSFont systemFontOfSize: 11] frame: NSMakeRect(326, 242, 250, 16)];
		[self button: @"Learn More…" x: 194 y: 342 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 393 y: by w: 95 action: @selector(back:)]; [self button: @"Create" x: 501 y: by w: 95 action: @selector(create:)];
	}
}
- (void)pickRadio: (NSButton *)s { for (NSButton *r in self.radios) r.state = r == s; }
- (void)next: (id)s {
	if (self.page == 1) { NSInteger sel = 0; for (NSButton *r in self.radios) if (r.state) sel = r.tag; if (sel != 0) { NSAlert *a = [NSAlert new]; a.messageText = @"This choice is not available yet."; a.informativeText = @"Only creating a certificate for yourself is written."; [a runModal]; return; } }
	[self show: self.page + 1];
}
- (void)back: (id)s { [self show: self.page - 1]; }
- (void)learn: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/keychain-access/welcome/mac"]]; }
- (void)create: (id)s {
	NSString *name = self.nameField.stringValue; if (!name.length) { NSBeep(); return; } NSString *e = CreateSelfSigned(name); NSAlert *a = [NSAlert new];
	if (e) { a.messageText = @"Certificate creation failed."; a.informativeText = e; } else { a.messageText = @"Certificate Created"; a.informativeText = [NSString stringWithFormat: @"The certificate “%@” was added to your keychain.", name]; }
	[a runModal]; if (!e) [self show: 0];
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		if (argc > 1 && !strcmp(argv[1], "--selftest")) { printf("generator: %s\n", dlsym(RTLD_DEFAULT, "SecGenerateSelfSignedCertificate") ? "present" : "absent"); return 0; }
		NSApplication *a = NSApplication.sharedApplication; CAApp *d = [CAApp new]; a.delegate = d; [a setActivationPolicy: NSApplicationActivationPolicyRegular]; [a activateIgnoringOtherApps: YES]; [a run];
	}
	return 0;
}
