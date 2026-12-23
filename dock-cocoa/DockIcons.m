#import "DockIcons.h"
#import <objc/message.h>
#import <dlfcn.h>
#import <unistd.h>
/* alloc + init through a cast objc_msgSend under ARC: the alloc's +1 leaves ARC and the init's result is adopted (passing [X alloc] straight in let ARC release the receiver once
 * more after the init, which over-releases the shared placeholder of a class cluster; see IconServices/agent/main.m) */
#define RETAINED_ALLOC(cls) ((__bridge_retained void *)[(cls) alloc])
#define ADOPT(p) ((__bridge_transfer id)(p))
static BOOL loaded;
static void load(void)
{
	if (loaded) return; loaded = YES;
	if (!dlopen("/System/Library/PrivateFrameworks/IconServices.framework/IconServices", RTLD_NOW)) dlopen("libIconServices.so", RTLD_NOW);   /* pearOS */
}
static CGImageRef render(id icon, CGFloat points, CGFloat scale)
{
	if (!icon) return NULL;
	Class D = NSClassFromString(@"ISImageDescriptor"); if (!D) return NULL;
	id d = ADOPT(((void *(*)(void *, SEL, CGSize, double))objc_msgSend)(RETAINED_ALLOC(D), sel_registerName("initWithSize:scale:"), CGSizeMake(points, points), scale));
	SEL s = sel_registerName("CGImageForImageDescriptor:"); if (!d || ![icon respondsToSelector: s]) return NULL;
	CGImageRef im = ((CGImageRef (*)(id, SEL, id))objc_msgSend)(icon, s, d);
	return im ? CGImageRetain(im) : NULL;
}
CGImageRef DockCopyBundleIcon(NSString *path, CGFloat points, CGFloat scale)
{
	load(); Class B = NSClassFromString(@"ISBundleIcon"); if (!B || !path) return NULL;
	id icon = ADOPT(((void *(*)(void *, SEL, id))objc_msgSend)(RETAINED_ALLOC(B), sel_registerName("initWithBundleURL:"), [NSURL fileURLWithPath: path]));
	return render(icon, points, scale);
}
CGImageRef DockCopyTypeIcon(NSString *uti, CGFloat points, CGFloat scale)
{
	load(); Class T = NSClassFromString(@"ISTypeIcon"); if (!T || !uti) return NULL;
	id icon = ADOPT(((void *(*)(void *, SEL, id))objc_msgSend)(RETAINED_ALLOC(T), sel_registerName("initWithType:"), uti));       /* ISTypeIcon initWithType: gives the folder icon for public.folder (checked on 26.7.2) */
	return render(icon, points, scale);
}

/* an image that IconServices hands out in place of the icon it could not make (its agent died with the request, the request failed): the client gives such an image to the completion as if it were the icon
 * (the generic "?" document, or a flat square), flagged as a placeholder.  The Dock must not keep it: it asks again (DockView) */
static BOOL isPlaceholder(id image)
{
	static const char *const names[] = { "isPlaceholder", "placeholder" };
	for (int i = 0; i < 2; i++) { SEL s = sel_registerName(names[i]); if ([image respondsToSelector: s]) return ((BOOL (*)(id, SEL))objc_msgSend)(image, s); }
	return NO;
}
static void loadAsync(id icon, CGFloat points, CGFloat scale, DockIconCompletion done)
{
	Class D = NSClassFromString(@"ISImageDescriptor"); SEL s = sel_registerName("getCGImageForImageDescriptor:completion:"), si = sel_registerName("getImageForImageDescriptor:completion:");
	if (!icon || !D || (![icon respondsToSelector: s] && ![icon respondsToSelector: si])) { done(NULL); return; }
	id d = ADOPT(((void *(*)(void *, SEL, CGSize, double))objc_msgSend)(RETAINED_ALLOC(D), sel_registerName("initWithSize:scale:"), CGSizeMake(points, points), scale));
	if ([icon respondsToSelector: si]) {	/* the image object says whether it is a placeholder; the CGImage form does not */
		void (^cbi)(id) = ^(id image) {
			CGImageRef im = NULL; SEL cg = sel_registerName("CGImage");
			BOOL ph = image && isPlaceholder(image);
			if (image && !ph && [image respondsToSelector: cg]) im = ((CGImageRef (*)(id, SEL))objc_msgSend)(image, cg);
			if (access("/tmp/dock-debug", F_OK) == 0) NSLog(@"dock: icon image %@ placeholder %d -> %s", image ? NSStringFromClass([image class]) : @"nil", (int)ph, im ? "used" : "dropped (asked again)");
			done(im);	/* NULL for a placeholder: the caller asks again */
		};
		((void (*)(id, SEL, id, id))objc_msgSend)(icon, si, d, cbi);
		return;
	}
	void (^cb)(CGImageRef) = ^(CGImageRef im) { done(im); };
	((void (*)(id, SEL, id, id))objc_msgSend)(icon, s, d, cb);
}
void DockLoadBundleIcon(NSString *path, CGFloat points, CGFloat scale, DockIconCompletion done)
{
	load(); Class B = NSClassFromString(@"ISBundleIcon"); if (!B || !path) { done(NULL); return; }
	loadAsync(ADOPT(((void *(*)(void *, SEL, id))objc_msgSend)(RETAINED_ALLOC(B), sel_registerName("initWithBundleURL:"), [NSURL fileURLWithPath: path])), points, scale, done);
}
void DockLoadTypeIcon(NSString *uti, CGFloat points, CGFloat scale, DockIconCompletion done)
{
	load(); Class T = NSClassFromString(@"ISTypeIcon"); if (!T || !uti) { done(NULL); return; }
	loadAsync(ADOPT(((void *(*)(void *, SEL, id))objc_msgSend)(RETAINED_ALLOC(T), sel_registerName("initWithType:"), uti)), points, scale, done);
}
void DockLoadIcnsIcon(NSString *path, CGFloat points, CGFloat scale, DockIconCompletion done)
{
	load(); Class I = NSClassFromString(@"ISIcnsIcon"); if (!I || !path) { done(NULL); return; }
	loadAsync(ADOPT(((void *(*)(void *, SEL, id))objc_msgSend)(RETAINED_ALLOC(I), sel_registerName("initWithContentOfURL:"), [NSURL fileURLWithPath: path])), points, scale, done);
}

static time_t firstFailure;	/* when the failures that no answer has interrupted began (0 = none) */
static NSMutableSet *failingTiles;	/* the tiles whose request failed since the last answer */
void DockIconsAnswered(void) { @synchronized (@"DockIcons") { firstFailure = 0; [failingTiles removeAllObjects]; } }
void DockIconsFailed(NSString *tile)
{
	@synchronized (@"DockIcons") {
		time_t now = time(NULL);
		if (!failingTiles) failingTiles = [NSMutableSet set];
		[failingTiles addObject: tile ?: @""];
		if (!firstFailure) firstFailure = now;
		if (now - firstFailure < 20) return;	/* failures for 20 s with no answer in between */
		if (failingTiles.count < 2) return;	/* ONE tile that gets no icon (a bundle without a program, a stale negative answer) is not a dead agent: the Dock restarted itself for that on ISO 43 (FaceTime) and came back with blank tiles */
		int n = 0; FILE *f = fopen("/tmp/dock-icon-restarts", "r"); if (f) { if (fscanf(f, "%d", &n) != 1) n = 0; fclose(f); }
		if (n >= 3) return;
		if ((f = fopen("/tmp/dock-icon-restarts", "w"))) { fprintf(f, "%d\n", n + 1); fclose(f); }
		NSLog(@"dock: no icon from IconServices for 20 s (its agent died, the connection of this process with it is dead): restarting (%d of 3)", n + 1);
		_exit(1);
	}
}
