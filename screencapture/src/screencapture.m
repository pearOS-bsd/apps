/* /usr/sbin/screencapture: the non-interactive part (whole screens, a rectangle, a window, to files or the clipboard), with the options, messages, file names, preference keys and file metadata of the
 * tool of macOS 26.  What Apple's tool does was recorded by test/oracle.sh on a macOS 26 machine; the two must print the same.  -i and -s drag out a rectangle (select.m); window selection (-w -W, the space key),
 * video are not written yet; the toolbar (-U) starts screencaptureui (apps/screencaptureui).
 * Pictures are taken with the window-list calls of CoreGraphics (on pearOS they reach the window server as HWCaptureDesktop, request 30258, which it does not answer yet). */
#ifdef OPEN_HEADERS
#import "../compat/SCAppKit.h"
#else
#import <AppKit/AppKit.h>
#import <ImageIO/ImageIO.h>
#endif
#include <dlfcn.h>
#import "select.h"
#include <getopt.h>
#include <spawn.h>
#include <sys/wait.h>
extern char **environ;
#include <sys/xattr.h>
#include <time.h>
#include <unistd.h>

static const char *usage_text =
"usage: screencapture [-icMPmwsWxSCUtoa] [files]\n"
"  -c         force screen capture to go to the clipboard\n"
"  -b         capture Touch Bar - non-interactive modes only\n"
"  -C         capture the cursor as well as the screen. only in non-interactive modes\n"
"  -d         display errors to the user graphically\n"
"  -i         capture screen interactively, by selection or window\n"
"               control key - causes screenshot to go to clipboard\n"
"               space key   - toggle between mouse selection and\n"
"                             window selection modes\n"
"               escape key  - cancels interactive screenshot\n"
"  -m         only capture the main monitor, undefined if -i is set\n"
"  -D<display> screen capture or record from the display specified. -D 1 is main display, -D 2 secondary, etc.\n"
"  -o         in window capture mode, do not capture the shadow of the window\n"
"  -p         screen capture will use the default settings for capture. The files argument will be ignored\n"
"  -M         screen capture output will go to a new Mail message\n"
"  -P         screen capture output will open in Preview or QuickTime Player if video\n"
"  -B<bundleid> screen capture output will open in app with bundleid\n"
"  -s         only allow mouse selection mode\n"
"  -S         in window capture mode, capture the screen not the window\n"
"  -J<style>  sets the starting of interactive capture\n"
"               selection       - captures screen in selection mode\n"
"               window          - captures screen in window mode\n"
"               video           - records screen in selection mode\n"
"  -t<format> image format to create, default is png (other options include pdf, jpg, tiff and other formats)\n"
"  -T<seconds> take the picture after a delay of <seconds>, default is 5\n"
"  -w         only allow window selection mode\n"
"  -W         start interaction in window selection mode\n"
"  -x         do not play sounds\n"
"  -a         do not include windows attached to selected windows\n"
"  -r         do not add dpi meta data to image\n"
"  -l<windowid> capture this windowsid\n"
"  -R<x,y,w,h> capture screen rect\n"
"  -v        capture video recording of the screen\n"
"  -V<seconds> limits video capture to specified seconds\n"
"  -g        captures audio during a video recording using default input.\n"
"  -G<id>    captures audio during a video recording using audio id specified.\n"
"  -k        show clicks in video recording mode\n"
"  -U        Show interactive toolbar in interactive mode\n"
"  -u        present UI after screencapture is complete. files passed to command line will be ignored\n"
"  files   where to save the screen capture, 1 file per screen\n";

#import "../../common/ScreenShotFile.h"

int main(int argc, char **argv) {
	@autoreleasepool {
		BOOL select = NO, clip = NO, quiet = NO, mainOnly = NO, noShadow = NO, noDPI = NO, defaults = NO, haveRect = NO, interactive = NO, toolbar = NO;
		int delay = 0, display = 0, c;
		uint32_t window = 0;
		CGRect rect = CGRectZero;
		NSString *type = nil;
		uint32_t n = 0; CGDirectDisplayID ids[16];
		CGGetActiveDisplayList(16, ids, &n);
		opterr = 0;       /* the message names the tool, not the path it was run by */
		while ((c = getopt(argc, argv, "abB:cCdD:EfF:gG:HiIJ:kl:mMnopPrR:sST:t:uUvV:wWxz:")) != -1) switch (c) {
			case 'c': clip = YES; break;
			case 'x': quiet = YES; break;
			case 'm': mainOnly = YES; break;
			case 'o': noShadow = YES; break;
			case 'r': noDPI = YES; break;
			case 'p': defaults = YES; break;
			case 'i': case 's': select = YES; break;
			case 'U': toolbar = YES; break;
			case 'w': case 'W': case 'v': interactive = YES; break;
			case 'l': window = (uint32_t)strtoul(optarg, NULL, 10); break;
			case 't': type = @(optarg); break;
			case 'T': { char *e; delay = (int)strtol(optarg, &e, 10); if (e == optarg || *e || delay < 0) return fail(@"-T requires a valid time"); break; }
			case 'D': { display = atoi(optarg); if (display < 1 || display > (int)n) return fail(n == 1 ? @"Invalid display specified. Only 1 display, the only valid value is 1." : [NSString stringWithFormat: @"Invalid display specified. Must be a number from 1-%u", n]); break; }
			case 'R': { double x, y, w, h; if (sscanf(optarg, "%lf,%lf,%lf,%lf", &x, &y, &w, &h) != 4) return fail(@"-R requires a valid rect (x,y,w,h)"); rect = CGRectMake(x, y, w, h); haveRect = YES; break; }
			case '?': fprintf(stderr, "screencapture: illegal option -- %c\n", optopt); fputs(usage_text, stderr); return 1;
			default: break;       /* -a -b -B -C -d -M -P -S -u -z ...: accepted, without effect here */
		}
		if (toolbar) {       /* -U: the toolbar of Command-Shift-5 is the program screencaptureui (apps/screencaptureui); it takes the pictures itself */
			const char *ui = getenv("PEAR_SCREENCAPTUREUI") ?: "/System/Library/CoreServices/screencaptureui.app/Contents/MacOS/screencaptureui";
			pid_t pid; char *av[] = { (char *)ui, NULL };
			if (posix_spawn(&pid, ui, NULL, NULL, av, environ)) return fail(@"cannot start screencaptureui");
			int st = 0; waitpid(pid, &st, 0);
			return WIFEXITED(st) ? WEXITSTATUS(st) : 1;
		}
		if (interactive) return fail(@"window selection, the toolbar and video capture are not written yet");
		if (!type) type = [pref(@"type") description] ?: @"png";
		NSArray *files = @[];
		for (int i = optind; i < argc && !defaults; i++) files = [files arrayByAddingObject: @(argv[i])];
		if (!clip && !defaults && !files.count) return fail(@"no file specified");
		if (delay) sleep(delay);
		if (select) {
			int control = 0;
			if (!SCSelect(&rect, &control)) return 0;       /* cancelled: nothing is written */
			haveRect = YES; window = 0;
			if (control) clip = YES;
		}

		/* what to take: one rectangle, one window, or each display */
		NSMutableArray *shots = [NSMutableArray array];       /* [image, rect] */
		NSString *kind;
		if (window) {
			kind = @"window";
			CFArrayRef info = CGWindowListCopyWindowInfo(1 << 3, window);       /* kCGWindowListOptionIncludingWindow */
			CGRect b = CGRectZero;
			if (info && CFArrayGetCount(info)) CGRectMakeWithDictionaryRepresentation(CFDictionaryGetValue(CFArrayGetValueAtIndex(info, 0), kCGWindowBounds), &b);
			CGImageRef img = grab(CGRectNull, 1 << 3, window, noShadow ? 1 : 0);       /* kCGWindowImageBoundsIgnoreFraming */
			if (!img) return fail(@"Unable to capture window image.");
			[shots addObject: @[ CFBridgingRelease(img), [NSValue valueWithRect: b] ]];
		} else if (haveRect) {
			kind = @"selection";
			CGImageRef img = grab(rect, 1, 0, 0);       /* kCGWindowListOptionOnScreenOnly */
			if (!img) {       /* pearOS: the window server answers the display capture, not yet the window list's: the same rectangle of the display */
				CGImageRef (*part)(uint32_t, CGRect) = (CGImageRef (*)(uint32_t, CGRect))dlsym(RTLD_DEFAULT, "CGDisplayCreateImageForRect");
				if (part) img = part(CGMainDisplayID(), rect);
			}
			if (!img) return fail(@"Unable to capture rect image.");
			[shots addObject: @[ CFBridgingRelease(img), [NSValue valueWithRect: rect] ]];
		} else {
			kind = @"display";
			for (uint32_t i = 0; i < n; i++) {
				if (display ? i != (uint32_t)display - 1 : (mainOnly && ids[i] != CGMainDisplayID())) continue;
				CGRect b = CGDisplayBounds(ids[i]);
				CGImageRef img = grab(b, 1, 0, 0);
				if (!img) {       /* pearOS: see above */
					CGImageRef (*whole)(uint32_t) = (CGImageRef (*)(uint32_t))dlsym(RTLD_DEFAULT, "CGDisplayCreateImage");
					if (whole) img = whole(ids[i]);
				}
				if (!img) return fail(@"Unable to capture desktop image.");
				[shots addObject: @[ CFBridgingRelease(img), [NSValue valueWithRect: b] ]];
			}
		}

		if (!quiet) {
			NSString *s = @"/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif";
			NSSound *snd = [[NSSound alloc] initWithContentsOfFile: s byReference: YES];
			if ([snd play]) usleep((useconds_t)(snd.duration * 1e6));
		}
		for (NSUInteger i = 0; i < shots.count; i++) {
			CGImageRef img = (__bridge CGImageRef)shots[i][0];
			CGRect r = [shots[i][1] rectValue];
			double dpi = noDPI || r.size.width <= 0 || window ? 72 : 72 * CGImageGetWidth(img) / r.size.width;
			if (clip) {
				NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage: img];
				NSPasteboard *pb = [NSPasteboard generalPasteboard];
				[pb clearContents];
				[pb setData: [rep representationUsingType: NSBitmapImageFileTypePNG properties: @{}] forType: NSPasteboardTypePNG];
				break;
			}
			NSString *path;
			if (defaults) path = defaultPath(type.lowercaseString, shots.count > 1 ? [NSString stringWithFormat: @"%lu", (unsigned long)i + 1] : nil);
			else if (i < files.count) path = files[i];
			else break;       /* one file per screen: screens without a name are not written */
			if (!save(img, path, uti(type), dpi)) { fprintf(stderr, "screencapture: cannot write file to intended destination, %s\n", path.UTF8String); continue; }
			mark(path, kind, r);
		}
	}
	return 0;
}
