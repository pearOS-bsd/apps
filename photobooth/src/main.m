/* Photo Pooth (our Photo Booth, bundle id com.apple.PhotoBooth, executable "Photo Booth"): the preview, the effects pages, the red shutter button with the 3-2-1 count and the flash,
 * the strip of pictures at the bottom, and the library folder ~/Pictures/Photo Booth Library.  The camera is read through AVFoundation when a device exists; with none (the Mac VM and pearOS
 * today) a generated test picture takes its place, so every other part works.  See docs/development/apps/photobooth.md. */
#import <Cocoa/Cocoa.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreImage/CoreImage.h>

static NSArray *Effects(void) { return @[ @[@"Normal", @""], @[@"Black & White", @"CIPhotoEffectMono"], @[@"Sepia", @"CISepiaTone"], @[@"Comic Book", @"CIComicEffect"], @[@"Noir", @"CIPhotoEffectNoir"], @[@"Chrome", @"CIPhotoEffectChrome"], @[@"Fade", @"CIPhotoEffectFade"], @[@"X-Ray", @"CIColorInvert"], @[@"Pixellate", @"CIPixellate"] ]; }
static CIImage *Apply(CIImage *in, NSString *name) { if (!name.length || !in) return in; CIFilter *f = [CIFilter filterWithName: name]; if (!f) return in; [f setValue: in forKey: kCIInputImageKey]; return f.outputImage ?: in; }
static NSURL *LibraryURL(void) { return [[NSURL fileURLWithPath: NSHomeDirectory()] URLByAppendingPathComponent: @"Pictures/Photo Booth Library" isDirectory: YES]; }

@interface Preview : NSView <AVCaptureVideoDataOutputSampleBufferDelegate>
@property (strong) CIImage *lastFrame; @property (copy) NSString *filter; @property (assign) BOOL mirror, flash; @property (assign) int count; @property (strong) CIContext *ci; @property (strong) AVCaptureSession *session; @property (assign) BOOL haveCamera;
- (CIImage *)current;
@end
@implementation Preview
- (instancetype)initWithFrame: (NSRect)r {
	if ((self = [super initWithFrame: r])) { self.ci = [CIContext context]; self.mirror = YES; self.filter = @"";
		[AVCaptureDevice requestAccessForMediaType: AVMediaTypeVideo completionHandler: ^(BOOL ok) {}];
		AVCaptureDeviceDiscoverySession *ds = [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes: @[AVCaptureDeviceTypeBuiltInWideAngleCamera, AVCaptureDeviceTypeExternal, AVCaptureDeviceTypeContinuityCamera] mediaType: AVMediaTypeVideo position: AVCaptureDevicePositionUnspecified]; AVCaptureDevice *d = ds.devices.firstObject;   /* no device: nothing is shown, as the original */
		if (d) { NSError *e; AVCaptureDeviceInput *in = [AVCaptureDeviceInput deviceInputWithDevice: d error: &e];
			if (in) { self.session = [AVCaptureSession new]; [self.session addInput: in]; AVCaptureVideoDataOutput *o = [AVCaptureVideoDataOutput new]; [o setSampleBufferDelegate: self queue: dispatch_get_main_queue()]; [self.session addOutput: o]; [self.session startRunning]; self.haveCamera = YES; } }
	}
	return self;
}
- (void)captureOutput: (AVCaptureOutput *)o didOutputSampleBuffer: (CMSampleBufferRef)b fromConnection: (AVCaptureConnection *)c { CVImageBufferRef p = CMSampleBufferGetImageBuffer(b); if (p) { self.lastFrame = [CIImage imageWithCVImageBuffer: p]; [self setNeedsDisplay: YES]; } }
- (CIImage *)current;
@end
@implementation Preview
- (instancetype)initWithFrame: (NSRect)r {
	if ((self = [super initWithFrame: r])) { self.ci = [CIContext context]; self.mirror = YES; self.filter = @"";
		AVCaptureDeviceDiscoverySession *ds = [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes: @[AVCaptureDeviceTypeBuiltInWideAngleCamera, AVCaptureDeviceTypeExternal, AVCaptureDeviceTypeContinuityCamera] mediaType: AVMediaTypeVideo position: AVCaptureDevicePositionUnspecified]; AVCaptureDevice *d = ds.devices.firstObject;   /* no device: nothing is shown, as the original */
		if (d) { NSError *e; AVCaptureDeviceInput *in = [AVCaptureDeviceInput deviceInputWithDevice: d error: &e];
			if (in) { self.session = [AVCaptureSession new]; [self.session addInput: in]; AVCaptureVideoDataOutput *o = [AVCaptureVideoDataOutput new]; [o setSampleBufferDelegate: self queue: dispatch_get_main_queue()]; [self.session addOutput: o]; [self.session startRunning]; self.haveCamera = YES; } }
	}
	return self;
}
- (void)captureOutput: (AVCaptureOutput *)o didOutputSampleBuffer: (CMSampleBufferRef)b fromConnection: (AVCaptureConnection *)c { CVImageBufferRef p = CMSampleBufferGetImageBuffer(b); if (p) { self.lastFrame = [CIImage imageWithCVImageBuffer: p]; [self setNeedsDisplay: YES]; } }
- (CIImage *)stubFrame {                                        /* no camera: a moving gradient */
	CGFloat t = fmod(CFAbsoluteTimeGetCurrent(), 6) / 6; NSSize s = NSMakeSize(1280, 720); NSImage *im = [NSImage imageWithSize: s flipped: NO drawingHandler: ^BOOL(NSRect r) {
		NSGradient *g = [[NSGradient alloc] initWithColors: @[[NSColor colorWithHue: t saturation: .45 brightness: .55 alpha: 1], [NSColor colorWithHue: fmod(t + .3, 1) saturation: .5 brightness: .25 alpha: 1]]]; [g drawInRect: r angle: 30];
		NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 44 weight: NSFontWeightLight], NSForegroundColorAttributeName: [NSColor colorWithWhite: 1 alpha: .85] }; NSString *m = @"No Camera Connected"; NSSize ms = [m sizeWithAttributes: a]; [m drawAtPoint: NSMakePoint((s.width - ms.width) / 2, s.height / 2) withAttributes: a]; return YES; }];
	CGImageRef cg = [im CGImageForProposedRect: NULL context: nil hints: nil]; return [CIImage imageWithCGImage: cg];
}
- (CIImage *)current { CIImage *i = self.haveCamera ? self.lastFrame : nil; if (!i) return nil; if (self.mirror) i = [i imageByApplyingTransform: CGAffineTransformTranslate(CGAffineTransformMakeScale(-1, 1), -i.extent.size.width - 2 * i.extent.origin.x, 0)]; return Apply(i, self.filter); }
- (void)drawRect: (NSRect)r { [[NSColor blackColor] setFill]; NSRectFill(r); CIImage *i = self.current; if (!i) return; CGRect e = i.extent; CGFloat k = MIN(self.bounds.size.width / e.size.width, self.bounds.size.height / e.size.height);
	NSRect to = NSMakeRect((self.bounds.size.width - e.size.width * k) / 2, (self.bounds.size.height - e.size.height * k) / 2, e.size.width * k, e.size.height * k); [[NSGraphicsContext.currentContext CIContext] drawImage: i inRect: to fromRect: e];
	if (self.count) { NSDictionary *a = @{ NSFontAttributeName: [NSFont systemFontOfSize: 160 weight: NSFontWeightBold], NSForegroundColorAttributeName: [NSColor colorWithWhite: 1 alpha: .85] }; NSString *s = [NSString stringWithFormat: @"%d", self.count]; NSSize ss = [s sizeWithAttributes: a]; [s drawAtPoint: NSMakePoint((self.bounds.size.width - ss.width) / 2, (self.bounds.size.height - ss.height) / 2) withAttributes: a]; }
	if (self.flash) { [[NSColor whiteColor] setFill]; NSRectFill(self.bounds); }
}
@end

@interface PBApp : NSObject <NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation>
@property (strong) NSButton *effectsButton; @property (strong) NSWindow *win; @property (strong) Preview *pv; @property (strong) NSButton *shutter; @property (strong) NSView *strip, *effects; @property (strong) NSMutableArray<NSURL *> *pics; @property (assign) int mode;   /* 0 single, 1 four-up */
@property (strong) NSMutableArray *fourUp; @property (strong) NSImageView *quick;
@end
@implementation PBApp
- (void)applicationDidFinishLaunching: (NSNotification *)n {
	NSRect f = NSMakeRect(0, 0, 720, 540);
	self.win = [[NSWindow alloc] initWithContentRect: f styleMask: NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable backing: NSBackingStoreBuffered defer: NO];
	self.win.title = @"Photo Booth"; self.win.delegate = self; self.win.restorable = NO; self.win.releasedWhenClosed = NO; self.win.minSize = NSMakeSize(480, 360); 
	NSView *c = self.win.contentView; self.pv = [[Preview alloc] initWithFrame: NSMakeRect(0, 60, 720, 480)]; self.pv.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable; [c addSubview: self.pv]; [self buildMenus];
	NSVisualEffectView *bar = [[NSVisualEffectView alloc] initWithFrame: NSMakeRect(0, 0, 720, 60)]; bar.material = NSVisualEffectMaterialHUDWindow; bar.blendingMode = NSVisualEffectBlendingModeWithinWindow; bar.state = NSVisualEffectStateActive; bar.autoresizingMask = NSViewWidthSizable | NSViewMaxYMargin; [c addSubview: bar];
	self.strip = [[NSView alloc] initWithFrame: NSMakeRect(135, 0, 190, 60)]; self.strip.autoresizingMask = NSViewWidthSizable; [bar addSubview: self.strip];
	self.shutter = [[NSButton alloc] initWithFrame: NSMakeRect(335, 6, 50, 48)]; self.shutter.bezelStyle = NSBezelStyleRounded; self.shutter.title = @""; self.shutter.bezelColor = NSColor.systemRedColor; self.shutter.bezelStyle = NSBezelStyleCircular; self.shutter.image = [NSImage imageWithSystemSymbolName: @"camera.fill" accessibilityDescription: @"Take Photo"]; self.shutter.contentTintColor = NSColor.whiteColor; self.shutter.target = self; self.shutter.action = @selector(takePhoto:); self.shutter.autoresizingMask = NSViewMinXMargin | NSViewMaxXMargin; self.shutter.keyEquivalent = @"\r"; [bar addSubview: self.shutter];
	NSButton *(^btn)(NSString *, NSString *, CGFloat, SEL) = ^NSButton *(NSString *sym, NSString *tip, CGFloat x, SEL a) { NSButton *b = [NSButton buttonWithImage: [NSImage imageWithSystemSymbolName: sym accessibilityDescription: tip] target: self action: a]; b.frame = NSMakeRect(x, 14, 32, 32); b.bezelStyle = NSBezelStyleTexturedRounded; b.toolTip = tip; b.autoresizingMask = NSViewMaxXMargin; [bar addSubview: b]; return b; };
	btn(@"square.grid.2x2", @"Take four quick photos", 19, @selector(modeFour:)); btn(@"person.crop.square", @"Take a still photo", 51, @selector(modeOne:)); btn(@"video", @"Record a movie clip", 83, @selector(noMovie:));
	NSButton *ef = [NSButton buttonWithTitle: @"Effects" target: self action: @selector(toggleEffects:)]; ef.frame = NSMakeRect(605, 14, 95, 32); ef.bezelStyle = NSBezelStyleTexturedRounded; ef.autoresizingMask = NSViewMinXMargin; [bar addSubview: ef]; self.effectsButton = ef;
	self.shutter.enabled = self.pv.haveCamera; self.effectsButton.enabled = self.pv.haveCamera; self.pics = [NSMutableArray array]; [self reloadStrip]; [self.win center]; [self.win makeKeyAndOrderFront: nil]; [NSApp activateIgnoringOtherApps: YES];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed: (NSApplication *)a { return YES; }
- (NSURL *)picturesDir { NSURL *u = [LibraryURL() URLByAppendingPathComponent: @"Pictures" isDirectory: YES]; [NSFileManager.defaultManager createDirectoryAtURL: u withIntermediateDirectories: YES attributes: nil error: nil]; [NSFileManager.defaultManager createDirectoryAtURL: [LibraryURL() URLByAppendingPathComponent: @"Originals"] withIntermediateDirectories: YES attributes: nil error: nil]; return u; }
- (void)reloadStrip {
	for (NSView *v in [self.strip.subviews copy]) [v removeFromSuperview]; NSArray *all = [NSFileManager.defaultManager contentsOfDirectoryAtURL: [self picturesDir] includingPropertiesForKeys: @[NSURLContentModificationDateKey] options: NSDirectoryEnumerationSkipsHiddenFiles error: nil];
	NSMutableArray *pics = [NSMutableArray array]; for (NSURL *u in all) if ([@[@"jpg", @"jpeg", @"png"] containsObject: u.pathExtension.lowercaseString]) [pics addObject: u];
	[pics sortUsingComparator: ^NSComparisonResult(NSURL *a, NSURL *b) { NSDate *x, *y; [a getResourceValue: &x forKey: NSURLContentModificationDateKey error: nil]; [b getResourceValue: &y forKey: NSURLContentModificationDateKey error: nil]; return [y compare: x]; }]; self.pics = pics;
	CGFloat x = 0; for (NSURL *u in pics) { if (x > self.strip.bounds.size.width - 50) break; NSImage *im = [[NSImage alloc] initWithContentsOfURL: u]; NSButton *b = [NSButton buttonWithImage: im target: self action: @selector(showPic:)]; b.frame = NSMakeRect(x, 8, 44, 44); b.imageScaling = NSImageScaleProportionallyUpOrDown; b.bordered = NO; b.toolTip = u.lastPathComponent; b.identifier = u.path; [self.strip addSubview: b]; x += 48; }
}
- (void)showPic: (NSButton *)b { [NSWorkspace.sharedWorkspace openURL: [NSURL fileURLWithPath: b.identifier]]; }
- (void)noMovie: (id)s { NSBeep(); } - (void)modeOne: (id)s { self.mode = 0; } - (void)modeFour: (id)s { self.mode = 1; }
- (void)toggleEffects: (id)s {
	if (self.effects) { [self.effects removeFromSuperview]; self.effects = nil; return; }
	NSView *g = [[NSView alloc] initWithFrame: self.pv.frame]; g.autoresizingMask = self.pv.autoresizingMask; NSArray *fx = Effects(); CGFloat w = g.bounds.size.width / 3, h = g.bounds.size.height / 3; CIImage *cur = self.pv.current; if (!cur) { CIFilter *cg = [CIFilter filterWithName: @"CIConstantColorGenerator"]; [cg setValue: [CIColor colorWithRed: .4 green: .5 blue: .6] forKey: kCIInputColorKey]; cur = [cg.outputImage imageByCroppingToRect: CGRectMake(0, 0, 640, 480)]; }
	CIImage *base = self.pv.mirror ? cur : cur;
	for (int i = 0; i < 9; i++) { NSString *name = fx[i][1]; CIImage *im = Apply([base imageByApplyingFilter: @"CIAffineClamp"] ? base : base, name); NSRect e = NSRectFromCGRect(base.extent); if (!isfinite(e.size.width) || e.size.width > 1e6) e = NSMakeRect(0, 0, 1280, 720);
		CGImageRef cg = [self.pv.ci createCGImage: im fromRect: CGRectMake(e.origin.x, e.origin.y, e.size.width, e.size.height)]; NSImage *ni = cg ? [[NSImage alloc] initWithCGImage: cg size: NSZeroSize] : nil; if (cg) CGImageRelease(cg);
		NSButton *b = [NSButton buttonWithImage: ni target: self action: @selector(pickEffect:)]; b.tag = i; b.frame = NSMakeRect((i % 3) * w + 2, (2 - i / 3) * h + 2, w - 4, h - 4); b.imageScaling = NSImageScaleProportionallyUpOrDown; b.bordered = NO; b.autoresizingMask = NSViewNotSizable; [g addSubview: b];
		NSTextField *l = [NSTextField labelWithString: fx[i][0]]; l.textColor = NSColor.whiteColor; l.font = [NSFont boldSystemFontOfSize: 12]; l.frame = NSMakeRect((i % 3) * w + 8, (2 - i / 3) * h + 6, w - 16, 16); [g addSubview: l]; }
	[self.win.contentView addSubview: g]; self.effects = g;
}
- (void)pickEffect: (NSButton *)b { self.pv.filter = Effects()[b.tag][1]; [self toggleEffects: nil]; }
- (void)takePhoto: (id)s {
	if (self.pv.count) return; self.shutter.enabled = NO; int shots = self.mode == 1 ? 4 : 1; self.fourUp = [NSMutableArray array]; [self countdownThen: shots];
}
- (void)countdownThen: (int)left {
	__block int n = 3; [NSTimer scheduledTimerWithTimeInterval: 1 repeats: YES block: ^(NSTimer *t) {
		self.pv.count = n; [self.pv setNeedsDisplay: YES]; if (n-- > 0) return; [t invalidate]; self.pv.count = 0; self.pv.flash = YES; [self.pv display]; [self grab];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ self.pv.flash = NO; [self.pv setNeedsDisplay: YES];
			if (left > 1) [self countdownThen: left - 1]; else { if (self.fourUp.count > 1) [self saveFourUp]; self.shutter.enabled = YES; [self reloadStrip]; } }); }];
}
- (CGImageRef)grabImage { CIImage *i = self.pv.current; if (!i) return NULL; return [self.pv.ci createCGImage: i fromRect: i.extent]; }
- (void)grab {
	CGImageRef cg = [self grabImage]; if (!cg) return; if (self.mode == 1) { [self.fourUp addObject: (__bridge id)cg]; CGImageRelease(cg); return; }
	[self save: cg]; CGImageRelease(cg);
}
- (void)save: (CGImageRef)cg {
	NSDateFormatter *df = [NSDateFormatter new]; df.dateFormat = @"yyyy-MM-dd HH.mm.ss"; NSString *name = [NSString stringWithFormat: @"Photo %@.jpg", [df stringFromDate: NSDate.date]];
	NSURL *u = [[self picturesDir] URLByAppendingPathComponent: name]; CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)u, (__bridge CFStringRef)@"public.jpeg", 1, NULL); CGImageDestinationAddImage(d, cg, (__bridge CFDictionaryRef)@{ (id)kCGImageDestinationLossyCompressionQuality: @0.9 }); CGImageDestinationFinalize(d); CFRelease(d);
	[NSFileManager.defaultManager copyItemAtURL: u toURL: [[LibraryURL() URLByAppendingPathComponent: @"Originals"] URLByAppendingPathComponent: name] error: nil];
}
- (void)saveFourUp {                                          /* the four-up picture: the four frames in a 2x2 sheet */
	CGImageRef f0 = (__bridge CGImageRef)self.fourUp[0]; size_t w = CGImageGetWidth(f0), h = CGImageGetHeight(f0); CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB(); CGContextRef c = CGBitmapContextCreate(NULL, w * 2, h * 2, 8, 0, cs, kCGImageAlphaPremultipliedLast); CGColorSpaceRelease(cs);
	for (int i = 0; i < 4 && i < (int)self.fourUp.count; i++) CGContextDrawImage(c, CGRectMake((i % 2) * w, (1 - i / 2) * h, w, h), (__bridge CGImageRef)self.fourUp[i]); CGImageRef sheet = CGBitmapContextCreateImage(c); CGContextRelease(c); [self save: sheet]; CGImageRelease(sheet);
}
- (void)showPhoto: (id)s { if (self.effects) [self toggleEffects: nil]; }
- (void)resetEffect: (id)s { self.pv.filter = @""; }
- (void)autoFlip: (NSMenuItem *)i { self.pv.mirror = !self.pv.mirror; }
- (void)deleteAll: (id)s { while (self.pics.count) { [self deleteLast: nil]; } }
- (void)mirror: (NSMenuItem *)i { self.pv.mirror = !self.pv.mirror; }
- (void)reveal: (id)s { [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs: @[LibraryURL()]]; }
- (void)deleteLast: (id)s { if (!self.pics.count) return; [NSFileManager.defaultManager trashItemAtURL: self.pics[0] resultingItemURL: nil error: nil]; NSURL *o = [[LibraryURL() URLByAppendingPathComponent: @"Originals"] URLByAppendingPathComponent: self.pics[0].lastPathComponent]; [NSFileManager.defaultManager trashItemAtURL: o resultingItemURL: nil error: nil]; [self reloadStrip]; }
- (BOOL)validateMenuItem: (NSMenuItem *)i { if (i.action == @selector(takePhoto:) || i.action == @selector(toggleEffects:) || i.action == @selector(showPhoto:) || i.action == @selector(resetEffect:)) return self.pv.haveCamera; if (i.action == @selector(mirror:)) i.state = self.pv.mirror; if (i.action == @selector(deleteLast:)) return self.pics.count > 0; return YES; }
- (void)buildMenus {
	NSMenu *bar = [NSMenu new]; NSApp.mainMenu = bar;
	#define ITEM(menu, title, sel, key, tgt) ({ NSMenuItem *_i = [menu addItemWithTitle: title action: sel keyEquivalent: key]; _i.target = tgt; _i; })
	NSMenu *app = [self sub: @"Photo Booth" of: bar]; ITEM(app, @"About Photo Booth", @selector(orderFrontStandardAboutPanel:), @"", NSApp); [app addItem: NSMenuItem.separatorItem];
	ITEM(app, @"Hide Photo Booth", @selector(hide:), @"h", NSApp); ITEM(app, @"Hide Others", @selector(hideOtherApplications:), @"h", NSApp).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(app, @"Show All", @selector(unhideAllApplications:), @"", NSApp); [app addItem: NSMenuItem.separatorItem]; ITEM(app, @"Quit Photo Booth", @selector(terminate:), @"q", NSApp);
	NSMenu *f = [self sub: @"File" of: bar]; ITEM(f, @"Take Photo", @selector(takePhoto:), @"", self); [f addItem: NSMenuItem.separatorItem]; ITEM(f, @"Export...", @selector(reveal:), @"", self); ITEM(f, @"Export Original...", @selector(reveal:), @"", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; [f addItem: NSMenuItem.separatorItem]; ITEM(f, @"Print…", @selector(print:), @"p", nil);
	NSMenu *e = [self sub: @"Edit" of: bar]; ITEM(e, @"Undo", @selector(undo:), @"z", nil); ITEM(e, @"Redo", @selector(redo:), @"Z", nil); [e addItem: NSMenuItem.separatorItem]; ITEM(e, @"Cut", @selector(cut:), @"x", nil); ITEM(e, @"Copy", @selector(copy:), @"c", nil); ITEM(e, @"Paste", @selector(paste:), @"v", nil); ITEM(e, @"Delete", @selector(deleteLast:), @"\b", self); ITEM(e, @"Delete All…", @selector(deleteAll:), @"", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(e, @"Select All", @selector(selectAll:), @"a", nil); [e addItem: NSMenuItem.separatorItem]; ITEM(e, @"Trim Movie…", @selector(noMovie:), @"t", self); ITEM(e, @"Flip Photo", @selector(mirror:), @"f", self); ITEM(e, @"Auto Flip New Items", @selector(autoFlip:), @"", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption;
	NSMenu *v = [self sub: @"View" of: bar]; ITEM(v, @"Show Photo", @selector(showPhoto:), @"1", self); ITEM(v, @"Show Effects", @selector(toggleEffects:), @"2", self); ITEM(v, @"Show Last Effect", @selector(showPhoto:), @"3", self); [v addItem: NSMenuItem.separatorItem]; ITEM(v, @"Next Page of Effects", @selector(noMovie:), @"", self); ITEM(v, @"Previous Page of Effects", @selector(noMovie:), @"", self); [v addItem: NSMenuItem.separatorItem]; ITEM(v, @"Reset Effect", @selector(resetEffect:), @"R", self); [v addItem: NSMenuItem.separatorItem]; ITEM(v, @"Start Slideshow", @selector(noMovie:), @"", self).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagOption; ITEM(v, @"Enter Full Screen", @selector(toggleFullScreen:), @"f", nil).keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagControl;
	NSMenu *cm = [self sub: @"Camera" of: bar]; ITEM(cm, self.pv.haveCamera ? [AVCaptureDevice defaultDeviceWithMediaType: AVMediaTypeVideo].localizedName : @"No Camera Available", nil, @"", nil).enabled = NO; [cm addItem: NSMenuItem.separatorItem]; ITEM(cm, @"Enable Screen Flash", @selector(noMovie:), @"", self);
	NSMenu *w = [self sub: @"Window" of: bar]; ITEM(w, @"Minimize", @selector(performMiniaturize:), @"m", nil); ITEM(w, @"Zoom", @selector(performZoom:), @"", nil); ITEM(w, @"Close", @selector(performClose:), @"w", nil); NSApp.windowsMenu = w;
	NSMenu *h = [self sub: @"Help" of: bar]; NSApp.helpMenu = h; ITEM(h, @"Photo Booth Help", @selector(showHelp:), @"?", NSApp);
}
- (NSMenu *)sub: (NSString *)t of: (NSMenu *)bar { NSMenuItem *i = [bar addItemWithTitle: t action: nil keyEquivalent: @""]; NSMenu *m = [[NSMenu alloc] initWithTitle: t]; i.submenu = m; return m; }
@end
int main(int argc, const char **argv) { @autoreleasepool { NSApplication *a = NSApplication.sharedApplication; a.activationPolicy = NSApplicationActivationPolicyRegular; PBApp *d = [PBApp new]; a.delegate = d; [a run]; } return 0; }
