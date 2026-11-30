#import "DockIcons.h"
#import <objc/message.h>
#import <dlfcn.h>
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

static void loadAsync(id icon, CGFloat points, CGFloat scale, DockIconCompletion done)
{
	Class D = NSClassFromString(@"ISImageDescriptor"); SEL s = sel_registerName("getCGImageForImageDescriptor:completion:");
	if (!icon || !D || ![icon respondsToSelector: s]) { done(NULL); return; }
	id d = ADOPT(((void *(*)(void *, SEL, CGSize, double))objc_msgSend)(RETAINED_ALLOC(D), sel_registerName("initWithSize:scale:"), CGSizeMake(points, points), scale));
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
