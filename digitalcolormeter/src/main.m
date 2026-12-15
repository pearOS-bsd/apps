/* Digital Color Meter (com.apple.DigitalColorMeter): a magnifier of the pixels under the pointer and the colour of the middle of them.  Written from what the program of macOS 26.7.2 shows (window and
 * control geometry and values read with the accessibility API, menus, value formats; docs/development/DEFAULT-APPS.md). */
#import <Cocoa/Cocoa.h>
#include <dlfcn.h>

typedef CGImageRef (*RectImage)(CGDirectDisplayID, CGRect);
static CGImageRef GrabRect(CGDirectDisplayID d, CGRect r) {       /* obsoleted in the SDK of macOS 15, still exported */
	static RectImage f; if (!f) f = (RectImage)dlsym(RTLD_DEFAULT, "CGDisplayCreateImageForRect");
	return f ? f(d, r) : NULL;
}

/* the product name of the display the pointer is on (CoreDisplay's info dictionary, as the original does), the screen's own name when that is not there */
static NSString *DisplayName(CGDirectDisplayID d) {
	typedef CFDictionaryRef (*Info)(CGDirectDisplayID);
	static Info f; if (!f) f = (Info)dlsym(RTLD_DEFAULT, "CoreDisplay_DisplayCreateInfoDictionary");
	CFDictionaryRef i = f ? f(d) : NULL; NSString *n = nil;
	if (i) { NSDictionary *names = ((__bridge NSDictionary *)i)[@"DisplayProductName"]; n = names[@"en_US"] ?: names.allValues.firstObject; CFRelease(i); }
	if (n) return n;
	for (NSScreen *s in NSScreen.screens) if ([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue] == d) return s.localizedName;
	return @"";
}
/* the settings: ByHost preferences of com.apple.DigitalColorMeter2 (colorSpace = the pop up button's index, displayMode 0 decimal 1 hexadecimal 2 percentage 3 float, showMouseLocation, updateContinuously);
 * the magnification and the aperture are not kept, as in the original */
static CFStringRef const kDomain = CFSTR("com.apple.DigitalColorMeter2");
static int PrefInt(CFStringRef key, int def) { CFTypeRef v = CFPreferencesCopyValue(key, kDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost); int r = def; if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberIntType, &r); if (v) CFRelease(v); return r; }
static void SetPref(CFStringRef key, int v) { CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &v); CFPreferencesSetValue(key, n, kDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost); CFRelease(n); CFPreferencesSynchronize(kDomain, kCFPreferencesCurrentUser, kCFPreferencesCurrentHost); }
static NSArray *kSpaces;       /* the entries of the pop up button, in its order */
static NSString *kSpaceNames[] = { @"Display native values", @"Display native values EDR", @"Display native values EDR Linear", @"Display in P3", @"Display in sRGB", @"Display in BT.2020", @"Display in Adobe RGB", @"Display in L*a*b*" };

@class DCMController;
@interface DCMMagnifier : NSView
@property (weak) DCMController *c;
@end
@interface DCMSwatch : NSView
@property (strong) NSColor *color;
@end
@interface DCMController : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation>
@property (strong) NSWindow *window;
@property (strong) DCMMagnifier *mag;
@property (strong) DCMSwatch *swatch;
@property (strong) NSPopUpButton *space;
@property (strong) NSTextField *name, *apertureLabel;
@property (strong) NSMutableArray<NSTextField *> *l, *v;
@property (strong) NSSlider *aperture;
@property (assign) int magnification;       /* 1 2 4 8 */
@property (assign) int format;              /* 0 decimal 1 hexadecimal 2 percentage 3 float */
@property (assign) BOOL lockPosition, lockX, lockY, continuous, showLocation;
@property (assign) CGPoint point;           /* the sampled point, global, top left origin */
@property (strong) NSColor *sample;         /* the colour in the display's own space */
@property (assign) CGImageRef image;
@property (assign) int apertureSize;
- (void)update;
@end

@implementation DCMMagnifier
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)dirty {
	DCMController *c = self.c; NSRect b = self.bounds;
	[NSColor.blackColor setFill]; NSRectFill(b);
	if (c.image) {
		int n = 120 / c.magnification;       /* pixels across the view */
		CGContextRef g = NSGraphicsContext.currentContext.CGContext;
		CGContextSaveGState(g); CGContextSetInterpolationQuality(g, kCGInterpolationNone);
		CGContextTranslateCTM(g, 0, b.size.height); CGContextScaleCTM(g, 1, -1);
		CGContextDrawImage(g, CGRectMake(0, 0, n * c.magnification, n * c.magnification), c.image);
		CGContextRestoreGState(g);
	}
	int a = c.apertureSize * c.magnification; CGFloat mid = 60 - a / 2.0;
	[NSColor.whiteColor setFill]; NSFrameRect(NSMakeRect(mid - 2, mid - 2, a + 4, a + 4)); [NSColor.blackColor setFill]; NSFrameRect(NSMakeRect(mid - 1, mid - 1, a + 2, a + 2));       /* white, black, the sample, black, white */
	if (c.showLocation) {
		[[NSColor colorWithWhite: 0 alpha: 0.6] setFill]; NSRectFillUsingOperation(NSMakeRect(0, b.size.height - 18, b.size.width, 18), NSCompositingOperationSourceOver);
		NSString *t = [NSString stringWithFormat: @"(%d, %d)", (int)c.point.x, (int)c.point.y];
		NSDictionary *at = @{ NSFontAttributeName: [NSFont systemFontOfSize: 11], NSForegroundColorAttributeName: NSColor.whiteColor }; NSSize sz = [t sizeWithAttributes: at];
		[t drawAtPoint: NSMakePoint((b.size.width - sz.width) / 2, b.size.height - 18 + (18 - sz.height) / 2) withAttributes: at];
	}
}
@end

@implementation DCMSwatch
- (BOOL)isFlipped { return YES; }
- (void)drawRect: (NSRect)dirty {
	NSRect b = self.bounds;
	[NSColor.whiteColor setFill]; NSRectFill(b);
	[[NSColor colorWithWhite: 230 / 255.0 alpha: 1] setFill]; NSRectFill(NSMakeRect(0, 0, 1, b.size.height)); NSRectFill(NSMakeRect(b.size.width - 1, 0, 1, b.size.height));       /* the grey lines at both sides, a white line inside each */
	NSRect c = NSMakeRect(2, 0, b.size.width - 4, b.size.height);
	[(self.color ?: NSColor.blackColor) setFill]; NSRectFill(c);
	[[NSColor colorWithWhite: 0 alpha: 0.1] setFill]; NSRectFillUsingOperation(NSMakeRect(c.origin.x, 0, c.size.width, 1), NSCompositingOperationSourceOver); NSRectFillUsingOperation(NSMakeRect(c.origin.x, b.size.height - 1, c.size.width, 1), NSCompositingOperationSourceOver);
}
@end

static NSTextField *Label(NSString *s, NSRect f, CGFloat size, NSTextAlignment al) {
	NSTextField *t = [NSTextField labelWithString: s]; t.frame = f; t.font = [NSFont systemFontOfSize: size]; t.alignment = al; return t;
}

@implementation DCMController
- (NSColorSpace *)targetSpace {
	switch (self.space.indexOfSelectedItem) {
		case 3: return NSColorSpace.displayP3ColorSpace;
		case 4: return NSColorSpace.sRGBColorSpace;
		case 5: return [[NSColorSpace alloc] initWithCGColorSpace: CGColorSpaceCreateWithName(kCGColorSpaceITUR_2020)];
		case 6: return NSColorSpace.adobeRGB1998ColorSpace;
		case 7: return [[NSColorSpace alloc] initWithCGColorSpace: CGColorSpaceCreateWithName(kCGColorSpaceGenericLab)];
		default: return nil;
	}
}
- (void)update {
	static int dbg; BOOL log = getenv("DCM_DEBUG") && dbg++ < 3; if (log) NSLog(@"update start");
	if (!self.lockPosition) {
		CGEventRef e = CGEventCreate(NULL); CGPoint p = CGEventGetLocation(e); CFRelease(e);
		if (!self.lockX) { CGPoint q = self.point; q.x = floor(p.x); self.point = q; }
		if (!self.lockY) { CGPoint q = self.point; q.y = floor(p.y); self.point = q; }
	}
	if (log) NSLog(@"point %@", NSStringFromPoint(self.point));
	int n = 120 / self.magnification; CGPoint p = self.point;
	CGDirectDisplayID d = CGMainDisplayID(); uint32_t cnt = 0; CGGetDisplaysWithPoint(p, 1, &d, &cnt);
	CGRect area = CGRectMake(p.x - n / 2, p.y - n / 2, n, n);
	if (self.image) { CGImageRelease(self.image); self.image = NULL; }
	if (log) NSLog(@"grab display %u", d);
	self.image = GrabRect(d, area);
	if (log) NSLog(@"grabbed %p", self.image);
	/* the sampled square: apertureSize pixels around the point (the pixel at the middle for 1) */
	NSColor *avg = nil;
	if (self.image) {
		NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage: self.image];
		int s = self.apertureSize, x0 = n / 2 - s / 2, y0 = n / 2 - s / 2; double sum[3] = { 0, 0, 0 }; int cntp = 0;
		for (int y = y0; y < y0 + s; y++) for (int x = x0; x < x0 + s; x++) { NSColor *c = [rep colorAtX: x y: y]; if (!c) continue; sum[0] += c.redComponent; sum[1] += c.greenComponent; sum[2] += c.blueComponent; cntp++; }
		if (cntp) avg = [NSColor colorWithColorSpace: rep.colorSpace components: (CGFloat[]){ sum[0] / cntp, sum[1] / cntp, sum[2] / cntp, 1 } count: 4];
	}
	self.sample = avg;
	if (log) NSLog(@"name");
	self.name.stringValue = DisplayName(d);
	if (log) NSLog(@"named");
	[self show];
	[self.mag setNeedsDisplay: YES];
}
- (void)show {
	NSColor *c = self.sample; NSColorSpace *t = [self targetSpace]; BOOL native = self.space.indexOfSelectedItem == 0;
	self.swatch.color = c; [self.swatch setNeedsDisplay: YES];
	NSArray *labels = self.space.indexOfSelectedItem == 7 ? @[ @"L*:", @"a*:", @"b*:" ] : @[ @"R:", @"G:", @"B:" ];
	CGFloat v[4] = { 0, 0, 0, 1 };
	if (c) { NSColor *x = t ? [c colorUsingColorSpace: t] : c; if (x) [x getComponents: v]; }
	for (int i = 0; i < 3; i++) {
		self.l[i].stringValue = labels[i]; NSString *s;
		if (native && !(self.space.indexOfSelectedItem != 0)) {
			double f = v[i];
			switch (self.format) { case 0: s = [NSString stringWithFormat: @"%d", (int)lround(f * 255)]; break; case 1: s = [NSString stringWithFormat: @"0x%02X", (int)lround(f * 255)]; break; case 2: s = [NSString stringWithFormat: @"%d%%", (int)lround(f * 100)]; break; default: s = [NSString stringWithFormat: @"%.3f", f]; }
		} else s = [NSString stringWithFormat: @"%.3f", v[i]];       /* every other space is shown as floats */
		self.v[i].stringValue = s;
	}
	if (c && self.space.indexOfSelectedItem == 2) { /* EDR linear: the values with the transfer function removed */
		for (int i = 0; i < 3; i++) { double f = v[i]; f = f <= 0.04045 ? f / 12.92 : pow((f + 0.055) / 1.055, 2.4); self.v[i].stringValue = [NSString stringWithFormat: @"%.3f", f]; }
	}
}
- (void)buildWindow {
	BOOL dbg = getenv("DCM_DEBUG") != NULL; if (dbg) NSLog(@"build 1");
	NSRect f = NSMakeRect(453, 288, 409, 185);       /* the content: with the 32 point title bar the window is 409 x 217 */
	self.window = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable backing: NSBackingStoreBuffered defer: NO];
	if (dbg) NSLog(@"build 2 window made"); self.window.title = @"Digital Color Meter"; self.window.delegate = self; self.window.releasedWhenClosed = NO;
	[self.window setFrameAutosaveName: @"Digital Color Meter Window"];
	if (dbg) NSLog(@"build 3 autosave done"); NSView *root = [[NSView alloc] initWithFrame: NSMakeRect(0, 0, 409, 185)]; self.window.contentView = root;
	/* the positions are the ones the accessibility API gives, relative to the window's top left minus the title bar (32), corrected until the accessibility API of this program reports the original's numbers */
	CGFloat H = 185;
	#define TOPLEFT(x, y, w, h) NSMakeRect(x, H - (y) - (h), w, h)
	self.mag = [[DCMMagnifier alloc] initWithFrame: TOPLEFT(12, 12, 120, 120)]; self.mag.c = self; [root addSubview: self.mag];
	if (dbg) NSLog(@"build 4 mag"); self.space = [[NSPopUpButton alloc] initWithFrame: TOPLEFT(144, 12, 245, 20) pullsDown: NO]; for (int i = 0; i < 8; i++) [self.space addItemWithTitle: kSpaceNames[i]];
	self.space.target = self; self.space.action = @selector(spaceChanged:); [root addSubview: self.space];
	self.swatch = [[DCMSwatch alloc] initWithFrame: TOPLEFT(146, 50, 68, 64)]; [root addSubview: self.swatch];
	self.name = Label(@"", TOPLEFT(142, 137, 249, 28), 11, NSTextAlignmentLeft); self.name.textColor = NSColor.labelColor; [root addSubview: self.name];
	if (dbg) NSLog(@"build 5 popup, swatch"); self.aperture = [[NSSlider alloc] initWithFrame: TOPLEFT(34, 141, 76, 18)]; self.aperture.controlSize = NSControlSizeSmall; self.aperture.minValue = 1; self.aperture.maxValue = 10; self.aperture.integerValue = 1; self.aperture.numberOfTickMarks = 6; self.aperture.target = self; self.aperture.action = @selector(apertureChanged:); [root addSubview: self.aperture];
	self.apertureLabel = Label(@"Aperture Size", TOPLEFT(32, 161, 80, 14), 11, NSTextAlignmentCenter); [root addSubview: self.apertureLabel];
	if (dbg) NSLog(@"build 6 slider"); self.l = [NSMutableArray array]; self.v = [NSMutableArray array];
	for (int i = 0; i < 3; i++) {
		NSTextField *a = Label(@"", TOPLEFT(260, 53 + 21 * i, 17, 16), 13, NSTextAlignmentRight), *b = Label(@"", TOPLEFT(281, 53 + 21 * i, 27, 16), 13, NSTextAlignmentLeft);
		[self.l addObject: a]; [self.v addObject: b]; [root addSubview: a]; [root addSubview: b];
	}
	self.magnification = 8; self.apertureSize = 1;
	if (dbg) NSLog(@"build 7 labels"); [self.space selectItemAtIndex: PrefInt(CFSTR("colorSpace"), 0)]; self.format = PrefInt(CFSTR("displayMode"), 0); self.showLocation = PrefInt(CFSTR("showMouseLocation"), 0); self.continuous = PrefInt(CFSTR("updateContinuously"), 0);
}
- (void)spaceChanged: (id)s { SetPref(CFSTR("colorSpace"), (int)self.space.indexOfSelectedItem); [self show]; }
- (void)apertureChanged: (id)s { self.apertureSize = self.aperture.intValue; }
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	if (getenv("DCM_DEBUG")) NSLog(@"launching");
	[self buildWindow]; if (getenv("DCM_DEBUG")) NSLog(@"built"); [self.window makeKeyAndOrderFront: nil]; if (getenv("DCM_DEBUG")) NSLog(@"shown");
	/* without "Update Continuously" the picture follows the pointer only when it moves; with it, every 1/30 s */
	__block CGPoint last = CGPointMake(-1, -1);
	[NSTimer scheduledTimerWithTimeInterval: 1.0 / 30 repeats: YES block: ^(NSTimer *t) { CGEventRef e = CGEventCreate(NULL); CGPoint p = CGEventGetLocation(e); CFRelease(e); if (self.continuous || !CGPointEqualToPoint(p, last) || !self.image) { last = p; [self update]; } }];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (void)lockPositionAction: (id)s { self.lockPosition = !self.lockPosition; }
- (void)lockXAction: (id)s { self.lockX = !self.lockX; }
- (void)lockYAction: (id)s { self.lockY = !self.lockY; }
- (void)setMagnification_: (NSMenuItem *)i { self.magnification = (int)i.tag; }
- (void)setFormat_: (NSMenuItem *)i { self.format = (int)i.tag; SetPref(CFSTR("displayMode"), self.format); [self show]; }
- (void)toggleContinuous: (id)s { self.continuous = !self.continuous; SetPref(CFSTR("updateContinuously"), self.continuous); }
- (void)toggleLocation: (id)s { self.showLocation = !self.showLocation; SetPref(CFSTR("showMouseLocation"), self.showLocation); [self.mag setNeedsDisplay: YES]; }
- (void)copyText: (id)s { [NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard setString: [NSString stringWithFormat: @"%@\t%@\t%@", self.v[0].stringValue, self.v[1].stringValue, self.v[2].stringValue] forType: NSPasteboardTypeString]; }
- (void)copyImage: (id)s {
	NSImage *im = [[NSImage alloc] initWithSize: NSMakeSize(64, 64)]; [im lockFocus]; [(self.sample ?: NSColor.blackColor) setFill]; NSRectFill(NSMakeRect(0, 0, 64, 64)); [im unlockFocus];
	[NSPasteboard.generalPasteboard clearContents]; [NSPasteboard.generalPasteboard writeObjects: @[ im ]];
}
- (BOOL)validateMenuItem: (NSMenuItem *)i {
	SEL a = i.action;
	if (a == @selector(lockPositionAction:)) i.state = self.lockPosition; else if (a == @selector(lockXAction:)) i.state = self.lockX; else if (a == @selector(lockYAction:)) i.state = self.lockY;
	else if (a == @selector(setMagnification_:)) i.state = self.magnification == i.tag; else if (a == @selector(setFormat_:)) i.state = self.format == i.tag;
	else if (a == @selector(toggleContinuous:)) i.state = self.continuous; else if (a == @selector(toggleLocation:)) i.state = self.showLocation;
	return YES;
}
@end

static NSMenuItem *Item(NSMenu *m, NSString *t, SEL a, NSString *k, NSEventModifierFlags mods) { NSMenuItem *i = [m addItemWithTitle: t action: a keyEquivalent: k ?: @""]; i.keyEquivalentModifierMask = mods; return i; }
static NSMenu *Sub(NSMenu *m, NSString *t) { NSMenuItem *i = [m addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *s = [[NSMenu alloc] initWithTitle: t]; i.submenu = s; return s; }
int main(void) {
	@autoreleasepool {
		[NSUserDefaults.standardUserDefaults registerDefaults: @{ @"NSFullScreenMenuItemEverywhere": @NO }];
		NSApplication *app = [NSApplication sharedApplication]; DCMController *d = [DCMController new]; app.delegate = d;
		NSMenu *bar = [NSMenu new]; app.mainMenu = bar; NSEventModifierFlags CMD = NSEventModifierFlagCommand, OPT = NSEventModifierFlagOption, SH = NSEventModifierFlagShift;
		NSMenu *m = Sub(bar, @"Digital Color Meter");
		Item(m, @"About Digital Color Meter", @selector(orderFrontStandardAboutPanel:), nil, 0); [m addItem: NSMenuItem.separatorItem];
		app.servicesMenu = Sub(m, @"Services"); [m addItem: NSMenuItem.separatorItem];
		Item(m, @"Hide Digital Color Meter", @selector(hide:), @"h", CMD); Item(m, @"Hide Others", @selector(hideOtherApplications:), @"h", CMD | OPT); Item(m, @"Show All", @selector(unhideAllApplications:), nil, 0); [m addItem: NSMenuItem.separatorItem];
		Item(m, @"Quit Digital Color Meter", @selector(terminate:), @"q", CMD);
		NSMenu *v = Sub(bar, @"View");
		Item(v, @"Lock Position", @selector(lockPositionAction:), @"l", CMD); Item(v, @"Lock X", @selector(lockXAction:), @"x", CMD); Item(v, @"Lock Y", @selector(lockYAction:), @"y", CMD);
		NSMenu *mg = Sub(v, @"Magnification"); for (NSString *z in @[ @"1", @"2", @"4", @"8" ]) { NSMenuItem *i = Item(mg, [z stringByAppendingString: @"x"], @selector(setMagnification_:), z, CMD); i.tag = z.intValue; }
		NSMenu *dv = Sub(v, @"Display Values"); int k = 0; for (NSString *z in @[ @"as Decimal", @"as Hexadecimal", @"as Percentage", @"as Float" ]) { NSMenuItem *i = Item(dv, z, @selector(setFormat_:), nil, 0); i.tag = k++; }
		Item(v, @"Update Continuously", @selector(toggleContinuous:), nil, 0); Item(v, @"Show Mouse Location", @selector(toggleLocation:), nil, 0);
		NSMenu *c = Sub(bar, @"Color");
		Item(c, @"Copy Color as Text", @selector(copyText:), @"c", CMD | SH); Item(c, @"Copy Color as Image", @selector(copyImage:), @"c", CMD | OPT);
		NSMenu *w = Sub(bar, @"Window"); app.windowsMenu = w;
		Item(w, @"Minimize", @selector(performMiniaturize:), @"m", CMD); Item(w, @"Minimize All", @selector(miniaturizeAll:), @"m", CMD | OPT).alternate = YES;
		Item(w, @"Zoom", @selector(performZoom:), nil, 0); Item(w, @"Zoom All", @selector(zoomAll:), nil, 0).alternate = YES;
		[w addItem: NSMenuItem.separatorItem]; Item(w, @"Bring All to Front", @selector(arrangeInFront:), nil, 0);
		NSMenu *h = Sub(bar, @"Help"); app.helpMenu = h; Item(h, @"Digital Color Meter Help", @selector(showHelp:), @"?", CMD);
		for (NSMenuItem *i in bar.itemArray) for (NSMenuItem *j in i.submenu.itemArray) { if (j.action && [d respondsToSelector: j.action]) j.target = d; for (NSMenuItem *q in j.submenu.itemArray) if (q.action && [d respondsToSelector: q.action]) q.target = d; }
		[app run];
	}
	return 0;
}
