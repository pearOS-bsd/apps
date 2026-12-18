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
@property (strong) NSWindow *win; @property (strong) FlippedView *root; @property (assign) int page; @property (strong) NSMutableArray<NSButton *> *radios; @property (strong) NSTextField *nameField; @property (assign) BOOL overrideOn;
@end
@implementation CAApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	QMInstall(@"Certificate Assistant", @[ @[ @"File", @"Open CSR…", @"Open CA Configuration File…", @"-", @"Page Setup…|runPageLayout:|P", @"Print…" ],
		@[ @"Edit", @"Undo|undo:|z", @"Redo|redo:|Z", @"-", @"Cut|cut:|x", @"Copy|copy:|c", @"Paste|paste:|v", @"Delete|delete:|", @"Select All|selectAll:|a" ] ], nil, self);
	self.win = [[NSWindow alloc] initWithContentRect: NSMakeRect(0, 0, 616, 418) styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Certificate Assistant"; self.win.releasedWhenClosed = NO; self.root = [[FlippedView alloc] initWithFrame: NSMakeRect(0, 0, 616, 418)]; self.win.contentView = self.root; [self show: 0];
	[self.win makeKeyAndOrderFront: nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSTextField *)text: (NSString *)s font: (NSFont *)f frame: (NSRect)r { NSTextField *t = [NSTextField wrappingLabelWithString: s]; t.font = f; t.frame = r; [self.root addSubview: t]; return t; }
- (NSButton *)button: (NSString *)t x: (CGFloat)x y: (CGFloat)y w: (CGFloat)w action: (SEL)a { NSButton *b = [NSButton buttonWithTitle: t target: self action: a]; b.frame = NSMakeRect(x, y, w, 24); [self.root addSubview: b]; return b; }
- (void)show: (int)page {
	self.page = page; [self.root.subviews makeObjectsPerformSelector: @selector(removeFromSuperview)]; CGFloat H = page >= 2 ? 430 : 418; /* the original's window is 462 high on every page after Options */ NSRect fr = self.win.frame; NSRect nf = [self.win frameRectForContentRect: NSMakeRect(0, 0, 616, H)]; NSRect sf = NSScreen.screens[0].frame; nf.origin = self.win.isVisible ? NSMakePoint(fr.origin.x, NSMaxY(fr) - nf.size.height) : NSMakePoint(332, NSMaxY(sf) - 95 - nf.size.height); [self.win setFrame: nf display: YES]; self.root.frame = NSMakeRect(0, 0, 616, H);
	NSString *title = @[ @"Introduction", @"Options", @"Create Your Certificate", @"Create Your Certificate Authority", @"Certificate Information", @"Set The Default Certificate Authority", @"Viewing and Evaluating Certificates", @"Certificate Information", @"Certificate Information", @"Key Pair Information", @"Key Usage Extension", @"Extended Key Usage Extension", @"Basic Constraints Extension" ][page]; NSFont *b = [NSFont boldSystemFontOfSize: 13], *r = [NSFont systemFontOfSize: 12];
	[self text: title font: b frame: NSMakeRect(176, 15, 418, 18)]; NSBox *box = [[NSBox alloc] initWithFrame: NSMakeRect(178, 44, 418, H - 44 - 50)]; box.boxType = NSBoxCustom; box.borderColor = [NSColor colorWithWhite: 0.667 alpha: 1] /* the original's box line is grey 170 */; box.borderWidth = 1; box.fillColor = NSColor.textBackgroundColor; box.contentViewMargins = NSZeroSize; [self.root addSubview: box];
	CGFloat by = H - 42;
	if (page == 0) {
		[self text: @"This assistant will help you create a “digital certificate”, which keeps your information secure by verifying your identity when you transfer information over a network or the Internet.\n\nA certificate is considered a part of your digital identity as a user of a network or the Internet. Your identity is stored in your keychain.\n\nYou can use this assistant to create a certificate for yourself (a “self-signed” certificate) or create a Certificate Authority (CA) that enables you to issue certificates to others. You can also request a certificate from a CA or view and evaluate certificates you receive from others." font: r frame: NSMakeRect(194, 52, 388, 260)];
		[self button: @"Continue" x: 501 y: by w: 95 action: @selector(next:)];
	} else if (page == 1) {
		[self text: @"What would you like to do?" font: r frame: NSMakeRect(194, 56, 388, 18)]; self.radios = [NSMutableArray array];
		NSArray *opts = @[ @"Create a certificate for yourself", @"Create a Certificate Authority (CA)", @"Use your CA to create a certificate for someone else", @"Request a certificate from an existing CA", @"Set the default CA", @"View and evaluate certificates" ];
		for (NSUInteger i = 0; i < opts.count; i++) { NSButton *rb = [NSButton radioButtonWithTitle: opts[i] target: self action: @selector(pickRadio:)]; rb.frame = NSMakeRect(223, 104 + 18 * i, 360, 18); rb.state = i == 0; rb.tag = i; [self.root addSubview: rb]; [self.radios addObject: rb]; }
		[self button: @"Learn More…" x: 194 y: 324 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 393 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 501 y: by w: 95 action: @selector(next:)];
	} else if (page >= 3 && page < 7) { [self extraPage: page by: by];
	} else if (page >= 7) { [self overridePage: page by: by];
	} else {
		[self text: @"Please specify some certificate information below:" font: r frame: NSMakeRect(194, 56, 388, 18)];
		[self text: @"You are about to create a secure email (S/MIME) certificate. The key pair created will be 2048-bit RSA. If you want to change these defaults, click “Let me override defaults.”" font: [NSFont systemFontOfSize: 10] frame: NSMakeRect(194, 78, 388, 40)];
		NSArray *lab = @[ @"Name:", @"Identity Type:", @"Certificate Type:" ]; for (int i = 0; i < 3; i++) { NSTextField *l = [NSTextField labelWithString: lab[i]]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(194, 124 + 32.5 * i, 101, 17); [self.root addSubview: l]; }
		self.nameField = [NSTextField textFieldWithString: NSFullUserName()]; self.nameField.frame = NSMakeRect(302, 120, 258, 22); [self.root addSubview: self.nameField];
		NSPopUpButton *p1 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(300, 152, 262, 25) pullsDown: NO]; [p1 addItemWithTitle: @"Self Signed Root"]; [self.root addSubview: p1];
		NSPopUpButton *p2 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(300, 185, 262, 25) pullsDown: NO]; [p2 addItemWithTitle: @"S/MIME (Email)"]; [self.root addSubview: p2];
		NSButton *ov = [NSButton checkboxWithTitle: @"Let me override defaults" target: self action: @selector(overrideToggled:)]; ov.frame = NSMakeRect(310, 224, 250, 18); ov.state = self.overrideOn; [self.root addSubview: ov];
		[self text: @"(i.e. extensions, destination keychain, etc.)" font: [NSFont systemFontOfSize: 11] frame: NSMakeRect(326, 242, 250, 16)];
		[self button: @"Learn More…" x: 194 y: 342 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 393 y: by w: 95 action: @selector(back:)]; [self button: self.overrideOn ? @"Continue" : @"Create" x: 501 y: by w: 95 action: @selector(create:)];
	}
}
/* the pages of the other Options choices (texts, fields and positions read from the original's accessibility tree on the Mac VM); Continue / Create on them is not written */
- (NSButton *)check: (NSString *)t x: (CGFloat)x y: (CGFloat)y on: (BOOL)on { NSButton *c = [NSButton checkboxWithTitle: t target: nil action: nil]; c.frame = NSMakeRect(x, y, 260, 18); c.state = on; [self.root addSubview: c]; return c; }
- (void)label: (NSString *)t x: (CGFloat)x y: (CGFloat)y w: (CGFloat)w { NSTextField *l = [NSTextField labelWithString: t]; l.alignment = NSTextAlignmentRight; l.frame = NSMakeRect(x, y, w, 17); [self.root addSubview: l]; }
- (NSTextField *)field: (NSString *)v x: (CGFloat)x y: (CGFloat)y w: (CGFloat)w { NSTextField *f = [NSTextField textFieldWithString: v]; f.frame = NSMakeRect(x, y, w, 24); [self.root addSubview: f]; return f; }
- (NSComboBox *)combo: (CGFloat)x y: (CGFloat)y w: (CGFloat)w { NSComboBox *c = [[NSComboBox alloc] initWithFrame: NSMakeRect(x, y, w, 25)]; [self.root addSubview: c]; return c; }
/* the Request and Evaluate pages use small controls in the original (labels 16 high, radio buttons and check boxes 16 high, text fields 24 high): 11 point text */
- (void)smallControls {
	NSSet *keep = [NSSet setWithObjects: @"Go Back", @"Continue", @"Learn More…", @"Create", nil];
	for (NSView *v in self.root.subviews) {
		if ([v isKindOfClass: NSTextField.class]) { NSTextField *t = (NSTextField *)v; if (t.alignment == NSTextAlignmentRight || t.isEditable) t.font = [NSFont systemFontOfSize: 11]; }
		else if ([v isKindOfClass: NSButton.class] && ![keep containsObject: ((NSButton *)v).title]) { NSButton *b = (NSButton *)v; b.controlSize = NSControlSizeSmall; b.font = [NSFont systemFontOfSize: 11]; }
	}
}
- (void)extraPage: (int)page by: (CGFloat)by {
	[self extraPage2: page by: by]; if (page == 4 || page == 6) [self smallControls];
}
- (void)extraPage2: (int)page by: (CGFloat)by {
	NSFont *r = [NSFont systemFontOfSize: 12], *sm = [NSFont systemFontOfSize: 10];
	if (page == 3) {
		[self text: @"Please specify some information about your CA:" font: r frame: NSMakeRect(193, 53, 388, 18)];
		[self text: @"You are about to create a root certificate authority that will issue S/MIME certificates. The key pair created will be 2048-bit RSA. If you want to change these defaults, click “Let me override defaults.”" font: sm frame: NSMakeRect(193, 76, 388, 40)];
		[self label: @"Name:" x: 193 y: 131 w: 104]; self.nameField = [self field: [NSString stringWithFormat: @"%@’s CA", NSFullUserName()] x: 303 y: 127 w: 258];
		[self label: @"Identity Type:" x: 193 y: 164 w: 104]; NSPopUpButton *p1 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(302, 160, 262, 25) pullsDown: NO]; [p1 addItemWithTitle: @"Self Signed Root CA"]; [self.root addSubview: p1];
		[self label: @"User Certificate:" x: 193 y: 196 w: 104]; NSPopUpButton *p2 = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(302, 192, 262, 25) pullsDown: NO]; [p2 addItemWithTitle: @"S/MIME (Email)"]; [self.root addSubview: p2];
		[self check: @"Let me override defaults" x: 302 y: 235 on: NO]; [self text: @"(i.e. extensions, destination keychain, etc.)" font: [NSFont systemFontOfSize: 11] frame: NSMakeRect(321, 253, 250, 16)];
		[self check: @"Make this CA the default" x: 302 y: 276 on: YES]; [self label: @"Email from:" x: 193 y: 311 w: 104]; [self combo: 303 y: 303 w: 258];
		[self button: @"Learn More…" x: 193 y: 341 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 392 y: by w: 95 action: @selector(back:)]; [self button: @"Create" x: 500 y: by w: 95 action: @selector(notWritten:)];
	} else if (page == 4) {
		[self text: @"Enter information for the certificate you are requesting. Click Continue to request a certificate from the CA." font: r frame: NSMakeRect(193, 53, 386, 38)];
		[self label: @"User Email Address:" x: 195 y: 113 w: 108]; [self combo: 307 y: 106 w: 254].placeholderString = @"Required"; [self label: @"Common Name:" x: 195 y: 140 w: 108]; [self field: NSFullUserName() x: 307 y: 136 w: 254];
		[self label: @"CA Email Address:" x: 195 y: 170 w: 108]; [self field: @"" x: 307 y: 166 w: 254].placeholderString = @"Required"; [self label: @"Request is:" x: 195 y: 194 w: 108];
		NSButton *e = [NSButton radioButtonWithTitle: @"Emailed to the CA" target: self action: @selector(pickRadio:)]; e.frame = NSMakeRect(308, 194, 200, 16); e.state = 1; [self.root addSubview: e]; NSButton *d = [NSButton radioButtonWithTitle: @"Saved to disk" target: self action: @selector(pickRadio:)]; d.frame = NSMakeRect(308, 212, 200, 16); [self.root addSubview: d]; self.radios = [NSMutableArray arrayWithObjects: e, d, nil];
		[self check: @"Let me specify key pair information" x: 309 y: 233 on: NO];
		[self button: @"Go Back" x: 392 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 500 y: by w: 95 action: @selector(notWritten:)];
	} else if (page == 5) {
		[self text: @"Please select a Certificate Authority (CA) from the list. Your selection will become the default CA." font: r frame: NSMakeRect(193, 53, 385, 34)];
		NSScrollView *sv = [[NSScrollView alloc] initWithFrame: NSMakeRect(194, 148, 381, 134)]; sv.borderType = NSBezelBorder; NSTableView *tv = [NSTableView new]; NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier: @"ca"]; col.title = @"Certificate Authority"; col.width = 380; [tv addTableColumn: col]; tv.headerView = nil; sv.hasVerticalScroller = YES; sv.autohidesScrollers = NO; sv.documentView = tv; [self.root addSubview: sv];
		[self button: @"Add a Certificate Authority..." x: 288 y: 291 w: 198 action: @selector(notWritten:)]; [self button: @"Learn More…" x: 193 y: 337 w: 103 action: @selector(learn:)];
		[self button: @"Go Back" x: 392 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 500 y: by w: 95 action: @selector(notWritten:)];
	} else {
		[self text: @"To evaluate certificates, first select the appropriate trust policy." font: r frame: NSMakeRect(193, 53, 384, 56)]; self.radios = [NSMutableArray array];
		NSArray *rr = @[ @[ @"S/MIME (Secure Multipurpose Internet Mail Exchange)", @113 ], @[ @"SSL (Secure Sockets Layer)", @163 ], @[ @"Generic (certificate chain validation only)", @253 ], @[ @"Code Signing", @277 ] ];
		for (NSUInteger i = 0; i < rr.count; i++) { NSButton *b = [NSButton radioButtonWithTitle: rr[i][0] target: self action: @selector(pickRadio:)]; b.frame = NSMakeRect(195, [rr[i][1] doubleValue], 380, 18); b.state = i == 2; b.tag = i; [self.root addSubview: b]; [self.radios addObject: b]; }
		[self label: @"Email Address:" x: 226 y: 137 w: 80]; [self field: @"" x: 311 y: 133 w: 263]; [self check: @"Ask Host For Certificates" x: 212 y: 187 on: NO]; [self label: @"Host Name:" x: 226 y: 210 w: 80]; [self field: @"" x: 311 y: 206 w: 263];
		[self text: @"(example: https://www.example.com/)" font: sm frame: NSMakeRect(317, 231, 220, 16)];
		[self button: @"Learn More…" x: 193 y: 337 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 392 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 500 y: by w: 95 action: @selector(notWritten:)];
	}
}
/* "Let me override defaults": the self-signed warning and the pages after it, texts and positions measured on the original (Certificate Information, personal information, Key Pair, Key Usage, Extended Key Usage, Basic Constraints); the pages after Basic Constraints and the final Create are not measured */
- (void)overrideToggled: (NSButton *)b { self.overrideOn = b.state != 0; [self show: 2]; }
- (void)overridePage: (int)page by: (CGFloat)by {
	NSFont *r = [NSFont systemFontOfSize: 12];
	if (page == 7) {
		[self text: @"Please specify some certificate information below:" font: r frame: NSMakeRect(193, 54, 385, 18)];
		[self label: @"Serial Number:" x: 192 y: 100 w: 134]; [self field: @"1" x: 330 y: 96 w: 232]; [self label: @"Validity Period (days):" x: 192 y: 129 w: 134]; [self field: @"365" x: 330 y: 125 w: 232];
		NSDateFormatter *f = [NSDateFormatter new]; f.dateFormat = @"dd/MM/yyyy, HH:mm"; [self label: @"Valid From:" x: 339 y: 157 w: 61]; [self text: @"Today, " font: r frame: NSMakeRect(406, 157, 171, 16)].stringValue = [@"Today, " stringByAppendingString: [NSDateFormatter localizedStringFromDate: NSDate.date dateStyle: NSDateFormatterNoStyle timeStyle: NSDateFormatterShortStyle]];
		[self label: @"Valid To:" x: 339 y: 178 w: 61]; [self text: [f stringFromDate: [NSDate dateWithTimeIntervalSinceNow: 365 * 86400]] font: r frame: NSMakeRect(406, 178, 171, 16)];
	} else if (page == 8) {
		[self text: @"Please specify some personal information below to be used in the certificate:" font: r frame: NSMakeRect(193, 54, 385, 56)];
		NSArray *rows = @[ @[ @"Email Address:", @124 ], @[ @"Name (Common Name):", @149 ], @[ @"Organization:", @176 ], @[ @"Organizational Unit:", @203 ], @[ @"City (Locality):", @230 ], @[ @"State/Province:", @257 ], @[ @"Country or Region:", @285 ] ];
		for (NSUInteger i = 0; i < rows.count; i++) { CGFloat y = [rows[i][1] doubleValue]; [self label: rows[i][0] x: 197 y: y + 3 w: 128]; if (i == 0 || i == 6) { NSComboBox *c = [self combo: 330 y: y - 2 w: i == 0 ? 233 : 47]; if (i == 6) c.stringValue = NSLocale.currentLocale.countryCode ?: @""; } else [self field: i == 1 ? NSFullUserName() : @"" x: 330 y: y w: 233]; }
	} else if (page == 9) {
		[self text: @"Specify the key size and algorithm used to create your key pair.\n\nThe key pair is made up of your private and public keys. The private key is the secret part of the key pair and should be kept secret. The public key is made publicly available as part of the digital certificate." font: r frame: NSMakeRect(193, 54, 385, 120)];
		[self label: @"Key Size:" x: 262 y: 203 w: 65]; NSPopUpButton *k = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(331, 199, 172, 25) pullsDown: NO]; [k addItemWithTitle: @"2048 bits"]; [self.root addSubview: k];
		[self label: @"Algorithm:" x: 262 y: 234 w: 65]; NSPopUpButton *a = [[NSPopUpButton alloc] initWithFrame: NSMakeRect(331, 230, 172, 25) pullsDown: NO]; [a addItemWithTitle: @"RSA"]; [self.root addSubview: a];
	} else if (page == 10) {
		[self text: @"The Key Usage Extension of a certificate identifies its security capabilities. Select Include Key Usage Extension to see the available capabilities, and select which ones this certificate will provide." font: r frame: NSMakeRect(193, 54, 385, 70)];
		[self check: @"Include Key Usage Extension" x: 194 y: 127 on: YES]; [self check: @"This extension is critical" x: 213 y: 152 on: YES]; [self label: @"Capabilities:" x: 221 y: 175 w: 70];
		NSArray *c1 = @[ @[ @"Signature", @1 ], @[ @"Non Repudiation", @0 ], @[ @"Key Encipherment", @1 ], @[ @"Data Encipherment", @0 ], @[ @"Key Agreement", @0 ] ], *c2 = @[ @[ @"Certificate Signing", @0 ], @[ @"CRL Signing", @0 ], @[ @"Encipher Only", @0 ], @[ @"Decipher Only", @0 ] ];
		for (NSUInteger i = 0; i < c1.count; i++) [self check: c1[i][0] x: 236 y: 203 + 22 * i on: [c1[i][1] boolValue]]; for (NSUInteger i = 0; i < c2.count; i++) [self check: c2[i][0] x: 407 y: 203 + 22 * i on: [c2[i][1] boolValue]];
	} else if (page == 11) {
		[self text: @"Select Include Extended Key Usage Extension to see the available options and specify which ones this certificate will use." font: r frame: NSMakeRect(193, 54, 385, 56)];
		[self check: @"Include Extended Key Usage Extension" x: 194 y: 113 on: YES]; [self check: @"This extension is critical" x: 213 y: 138 on: YES]; [self label: @"Capabilities:" x: 221 y: 158 w: 70];
		NSArray *c1 = @[ @"Any", @"SSL Client Authentication", @"SSL Server Authentication", @"Code Signing", @"PKINIT Client Authentication", @"PKINIT Server Authentication" ];
		for (NSUInteger i = 0; i < c1.count; i++) [self check: c1[i] x: 228 y: 182 + 22 * i on: NO]; [self check: @"Email Protection" x: 403 y: 182 on: YES];
	} else {
		[self text: @"Select Include Basic Constraints Extension to see the available options and specify which ones this certificate will use." font: r frame: NSMakeRect(193, 54, 385, 34)];
		[self check: @"Include Basic Constraints Extension" x: 197 y: 129 on: NO];
	}
	[self button: @"Learn More…" x: 193 y: 338 w: 103 action: @selector(learn:)]; [self button: @"Go Back" x: 392 y: by w: 95 action: @selector(back:)]; [self button: @"Continue" x: 500 y: by w: 95 action: page == 12 ? @selector(notWritten:) : @selector(next:)];
}
- (void)notWritten: (id)s { NSAlert *a = [NSAlert new]; a.messageText = @"This step is not written yet."; a.informativeText = @"Only creating a certificate for yourself is written."; [a runModal]; }
- (void)pickRadio: (NSButton *)s { for (NSButton *r in self.radios) r.state = r == s; }
- (void)next: (id)s {
	if (self.page == 1) { NSInteger sel = 0; for (NSButton *r in self.radios) if (r.state) sel = r.tag; if (sel == 2) { NSAlert *a = [NSAlert new]; a.alertStyle = NSAlertStyleCritical; a.messageText = @"There are no configured Certificate Authorities. You first need to create one using the ‘Create a Certificate Authority’ option."; [a runModal]; return; } [self show: sel == 0 ? 2 : sel == 1 ? 3 : (int)sel + 1]; return; }
	[self show: self.page + 1];
}
- (void)back: (id)s { [self show: self.page >= 8 ? self.page - 1 : self.page == 7 ? 2 : self.page >= 2 ? 1 : self.page - 1]; }
- (void)learn: (id)s { [NSWorkspace.sharedWorkspace openURL: [NSURL URLWithString: @"https://support.apple.com/guide/keychain-access/welcome/mac"]]; }
- (void)create: (id)s {
	if (self.overrideOn) { NSAlert *w = [NSAlert new]; w.messageText = @"You are about to create a self-signed certificate."; w.informativeText = @"A self-signed certificate does not provide the security guarantee of a certificate issued by a Certificate Authority. Before your self-signed certificate is accepted, the recipient will be asked to confirm that they wish to trust and accept it."; [w addButtonWithTitle: @"Continue"]; [w addButtonWithTitle: @"Cancel"]; if ([w runModal] == NSAlertFirstButtonReturn) [self show: 7]; return; }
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
