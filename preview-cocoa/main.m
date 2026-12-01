// SPDX-License-Identifier: BSD-2-Clause
/*
 * Preview.app for pearOS: a Mach-O AppKit program that shows images and PDF documents, one titled window per file (Apple's AppKit: NSImageView; PDFKit: PDFDocument and PDFPage).
 *   Preview [FILE ...]          the files given and those AppKit asks to open (application:openFile:) are shown; File > Open (Command-O) asks for more
 * AppKit and PDFKit are loaded at run time (the build has no Mac SDK), so classes are looked up by name and messages sent through objc_msgSend, as in Spotlight (../spotlight-cocoa).
 * PREVIEW_TRACE=1 writes what was opened and where its window is to stderr.
 */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <ApplicationServices/ApplicationServices.h>
#include <dlfcn.h>
#include <pthread.h>
#include <signal.h>

#define MSG(ret, ...) ((ret (*)(__VA_ARGS__))objc_msgSend)
#define CLS(n) NSClassFromString(@n)
#define SEL_(n) sel_registerName(n)
extern void objc_msgSend_stret(void);	/* x86_64: a CGRect comes back through memory */

enum { STYLE = 1 | 2 | 4 | 8 /* titled, closable, miniaturizable, resizable */ };
static id gApp;
static NSMutableArray *gWindows;
static CGFloat gScreenW = 1280, gScreenH = 800;
static int gOpened;

static void trace(NSString *s) { if (getenv("PREVIEW_TRACE")) { fprintf(stderr, "Preview: %s\n", s.UTF8String); fflush(stderr); } }

extern int backtrace(void **, int);
extern void backtrace_symbols_fd(void *const *, int, int);
static pthread_t gMainThread;
/* PREVIEW_TRACE: kill -USR1 shows where the main thread is (pearOS keeps no crash reports) */
static void dumpstack(int sig)
{
	if (!pthread_equal(pthread_self(), gMainThread)) { pthread_kill(gMainThread, sig); return; }
	void *f[64];
	backtrace_symbols_fd(f, backtrace(f, 64), 2);
}

static void crashed(int sig)
{
	void *f[64];
	fprintf(stderr, "Preview: signal %d\n", sig);
	backtrace_symbols_fd(f, backtrace(f, 64), 2);
	signal(sig, SIG_DFL);
	raise(sig);
}

/* PREVIEW_TRACE: the reason of every Objective-C exception, before it is thrown (unwinding dies on pearOS) */
extern id (*objc_setExceptionPreprocessor(id (*fn)(id)))(id);
static id thrown(id e) { fprintf(stderr, "Preview: exception %s\n", [[e description] UTF8String]); fflush(stderr); return e; }

static void say(NSString *title, NSString *text)
{
	id a = [CLS("NSAlert") new];
	MSG(void, id, SEL, id)(a, SEL_("setMessageText:"), title);
	MSG(void, id, SEL, id)(a, SEL_("setInformativeText:"), text);
	MSG(long, id, SEL)(a, SEL_("runModal"));
}

/* a window of the content's size, at most 80% of the screen with the proportions kept, a little lower and to the right of the one before */
static void show(NSString *path, id content, CGSize size)
{
	CGFloat k = MIN(1.0, MIN(gScreenW * 0.8 / size.width, gScreenH * 0.8 / size.height));
	CGFloat w = MAX(320, floor(size.width * k)), h = MAX(200, floor(size.height * k)), step = 22 * (gOpened % 8);
	CGRect r = CGRectMake(floor((gScreenW - w) / 2) + step, floor((gScreenH - h) / 2) - step, w, h);
	id win = MSG(id, id, SEL, CGRect, unsigned long, unsigned long, BOOL)([CLS("NSWindow") alloc], SEL_("initWithContentRect:styleMask:backing:defer:"), r, STYLE, 2, NO);

	trace(@"window made");
	MSG(void, id, SEL, BOOL)(win, SEL_("setReleasedWhenClosed:"), NO);
	MSG(void, id, SEL, id)(win, SEL_("setTitle:"), path.lastPathComponent);
	MSG(void, id, SEL, id)(win, SEL_("setRepresentedURL:"), [NSURL fileURLWithPath: path]);
	MSG(void, id, SEL, CGRect)(content, SEL_("setFrame:"), CGRectMake(0, 0, w, h));
	MSG(void, id, SEL, unsigned long)(content, SEL_("setAutoresizingMask:"), 2 | 16);	/* width and height */
	MSG(void, id, SEL, id)(win, SEL_("setContentView:"), content);
	trace(@"ordering the window in");
	MSG(void, id, SEL, id)(win, SEL_("makeKeyAndOrderFront:"), nil);
	[gWindows addObject: win];
	gOpened++;
	trace([NSString stringWithFormat: @"opened %@ (%.0f x %.0f) in a window %.0f x %.0f", path.lastPathComponent, size.width, size.height, w, h]);
}

/*
 * A PDF: its pages (PDFKit's PDFPage) drawn into bitmaps on the processor, one under the other in a scroll view.  PDFView is not used: it draws through Metal, which the image has only with the
 * helper started by hand, and then the page stayed white (without it the program died).
 */
static id pageImage(id page, CGFloat *width, CGFloat *height)
{
	CGRect box = ((CGRect (*)(id, SEL, long))objc_msgSend_stret)(page, SEL_("boundsForBox:"), 0 /* media box */);
	CGFloat scale = 2, w = box.size.width > 0 ? box.size.width : 612, h = box.size.height > 0 ? box.size.height : 792;
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	CGContextRef c = CGBitmapContextCreate(NULL, (size_t)(w * scale), (size_t)(h * scale), 8, 0, cs, kCGImageAlphaPremultipliedFirst | kCGBitmapByteOrder32Little);

	CGColorSpaceRelease(cs);
	if (c == NULL) return nil;
	CGContextSetRGBFillColor(c, 1, 1, 1, 1);
	CGContextFillRect(c, CGRectMake(0, 0, w * scale, h * scale));
	CGContextScaleCTM(c, scale, scale);
	MSG(void, id, SEL, long, CGContextRef)(page, SEL_("drawWithBox:toContext:"), 0, c);
	CGImageRef cg = CGBitmapContextCreateImage(c);
	CGContextRelease(c);
	if (cg == NULL) return nil;
	id image = MSG(id, id, SEL, CGImageRef, CGSize)([CLS("NSImage") alloc], SEL_("initWithCGImage:size:"), cg, CGSizeMake(w, h));
	CGImageRelease(cg);
	*width = w; *height = h;
	return image;
}

static BOOL showPDF(NSString *path, id doc, NSUInteger n)
{
	enum { GAP = 8, MAXPAGES = 200 };
	NSMutableArray *views = [NSMutableArray array];
	CGFloat total = 0, widest = 0, first = 0;

	for (NSUInteger i = 0; i < n && i < MAXPAGES; i++) {
		CGFloat w = 0, h = 0;
		id image = pageImage(MSG(id, id, SEL, NSUInteger)(doc, SEL_("pageAtIndex:"), i), &w, &h);

		if (!image) continue;
		id view = MSG(id, id, SEL, CGRect)([CLS("NSImageView") alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, w, h));
		MSG(void, id, SEL, id)(view, SEL_("setImage:"), image);
		MSG(void, id, SEL, long)(view, SEL_("setImageScaling:"), 3 /* proportionally up or down */);
		[views addObject: view];
		if (first == 0) first = h;
		total += h + (total > 0 ? GAP : 0);
		widest = MAX(widest, w);
	}
	if (views.count == 0) return NO;
	/* the first page at the top: the document view is not flipped, so the pages are placed from its top edge down */
	id column = MSG(id, id, SEL, CGRect)([CLS("NSView") alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, widest, total));
	CGFloat y = total;
	for (id view in views) {
		CGRect f = ((CGRect (*)(id, SEL))objc_msgSend_stret)(view, SEL_("frame"));
		y -= f.size.height;
		MSG(void, id, SEL, CGRect)(view, SEL_("setFrame:"), CGRectMake((widest - f.size.width) / 2, y, f.size.width, f.size.height));
		MSG(void, id, SEL, id)(column, SEL_("addSubview:"), view);
		y -= GAP;
	}
	id scroll = MSG(id, id, SEL, CGRect)([CLS("NSScrollView") alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, widest, first));
	MSG(void, id, SEL, BOOL)(scroll, SEL_("setHasVerticalScroller:"), YES);
	MSG(void, id, SEL, id)(scroll, SEL_("setDocumentView:"), column);
	trace([NSString stringWithFormat: @"%@: %lu pages drawn", path.lastPathComponent, (unsigned long)views.count]);
	show(path, scroll, CGSizeMake(widest, first));
	MSG(void, id, SEL, CGPoint)(column, SEL_("scrollPoint:"), CGPointMake(0, total));	/* to the top of the first page */
	return YES;
}

static BOOL openFile(NSString *path)
{
	trace([NSString stringWithFormat: @"opening %@", path]);
	NSString *full = path.isAbsolutePath ? path : [[[NSFileManager defaultManager] currentDirectoryPath] stringByAppendingPathComponent: path];

	if ([full.pathExtension.lowercaseString isEqualToString: @"pdf"]) {
		Class D = CLS("PDFDocument");
		id doc = D ? MSG(id, id, SEL, id)([D alloc], SEL_("initWithURL:"), [NSURL fileURLWithPath: full]) : nil;
		NSUInteger n = doc ? MSG(NSUInteger, id, SEL)(doc, SEL_("pageCount")) : 0;
		if (n > 0) return showPDF(full, doc, n);
		trace(D ? @"the PDF document could not be read" : @"PDFKit is not there");
	}
	id image = MSG(id, id, SEL, id)([CLS("NSImage") alloc], SEL_("initWithContentsOfFile:"), full);
	trace(image ? @"image object made" : @"no image object");
	CGSize s = image ? MSG(CGSize, id, SEL)(image, SEL_("size")) : CGSizeZero;
	trace([NSString stringWithFormat: @"image size %.0f x %.0f", s.width, s.height]);
	if (image && s.width > 0 && s.height > 0) {
		id view = MSG(id, id, SEL, CGRect)([CLS("NSImageView") alloc], SEL_("initWithFrame:"), CGRectMake(0, 0, s.width, s.height));
		MSG(void, id, SEL, id)(view, SEL_("setImage:"), image);
		MSG(void, id, SEL, long)(view, SEL_("setImageScaling:"), 0 /* proportionally down */);
		trace(@"image view made");
		show(full, view, s);
		return YES;
	}
	trace([NSString stringWithFormat: @"could not open %@", full]);
	say([NSString stringWithFormat: @"The file “%@” could not be opened.", full.lastPathComponent], @"It may be damaged or use a file format that Preview does not recognize.");
	return NO;
}

static BOOL appOpenFile(id self, SEL _cmd, id app, NSString *path) { return openFile(path); }
static void openDocument(id self, SEL _cmd, id sender)
{
	id panel = MSG(id, Class, SEL)(CLS("NSOpenPanel"), SEL_("openPanel"));
	MSG(void, id, SEL, BOOL)(panel, SEL_("setAllowsMultipleSelection:"), YES);
	if (MSG(long, id, SEL)(panel, SEL_("runModal")) != 1 /* NSModalResponseOK */) return;
	for (NSURL *u in MSG(NSArray *, id, SEL)(panel, SEL_("URLs"))) openFile(u.path);
}

static id item(id menu, NSString *title, const char *action, NSString *key)
{
	return MSG(id, id, SEL, id, SEL, id)(menu, SEL_("addItemWithTitle:action:keyEquivalent:"), title, action ? SEL_(action) : NULL, key);
}

static id submenu(id bar, NSString *title)
{
	id top = item(bar, title, NULL, @""), menu = MSG(id, id, SEL, id)([CLS("NSMenu") alloc], SEL_("initWithTitle:"), title);
	MSG(void, id, SEL, id)(top, SEL_("setSubmenu:"), menu);
	return menu;
}

static void menus(id delegate)
{
	id bar = [CLS("NSMenu") new], app = submenu(bar, @"Preview"), file = submenu(bar, @"File");
	item(app, @"Hide Preview", "hide:", @"h");
	item(app, @"Quit Preview", "terminate:", @"q");
	MSG(void, id, SEL, id)(item(file, @"Open…", "openDocument:", @"o"), SEL_("setTarget:"), delegate);
	item(file, @"Close Window", "performClose:", @"w");
	MSG(void, id, SEL, id)(gApp, SEL_("setMainMenu:"), bar);
}

int main(void)
{
	@autoreleasepool {
		trace(@"start");
		gMainThread = pthread_self();
		if (getenv("PREVIEW_TRACE")) { objc_setExceptionPreprocessor(thrown); signal(SIGUSR1, dumpstack); signal(SIGILL, crashed); signal(SIGSEGV, crashed); signal(SIGBUS, crashed); signal(SIGABRT, crashed); signal(SIGTRAP, crashed); }
		if (!CLS("NSApplication")) dlopen("/System/Library/Frameworks/AppKit.framework/AppKit", RTLD_LAZY | RTLD_GLOBAL);
		if (!CLS("NSApplication")) { fprintf(stderr, "Preview: AppKit is needed\n"); return 1; }
		if (!CLS("PDFView")) dlopen("/System/Library/Frameworks/PDFKit.framework/PDFKit", RTLD_LAZY | RTLD_GLOBAL);
		gApp = MSG(id, Class, SEL)(CLS("NSApplication"), SEL_("sharedApplication"));
		trace(@"application created");
		MSG(BOOL, id, SEL, long)(gApp, SEL_("setActivationPolicy:"), 0 /* regular */);
		CGRect sb = CGDisplayBounds(CGMainDisplayID());
		if (sb.size.width > 0) { gScreenW = sb.size.width; gScreenH = sb.size.height; }
		gWindows = [NSMutableArray array];
		Class DL = objc_allocateClassPair([NSObject class], "PVDelegate", 0);
		class_addMethod(DL, SEL_("application:openFile:"), (IMP)appOpenFile, "c@:@@");
		class_addMethod(DL, SEL_("openDocument:"), (IMP)openDocument, "v@:@");
		objc_registerClassPair(DL);
		id delegate = [DL new];
		MSG(void, id, SEL, id)(gApp, SEL_("setDelegate:"), delegate);
		menus(delegate);
		trace(@"menus set");
		/* the files named on the command line are not opened here: AppKit hands them to application:openFile: itself (opening them here too made two windows of each) */
		MSG(void, id, SEL, BOOL)(gApp, SEL_("activateIgnoringOtherApps:"), YES);
		trace(@"running");
		MSG(void, id, SEL)(gApp, SEL_("run"));
	}
	return 0;
}
