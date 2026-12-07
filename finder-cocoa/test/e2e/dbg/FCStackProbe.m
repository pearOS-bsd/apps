/* FCStackProbe.m: debugging aids for the Cocoa Finder on pearOS (docs/development/MENUS.md 14; build: FC_EXTRA_SRC=this file sh ../../../build-bsd.sh OUT).  All off unless a trigger file exists:
   /tmp/finder-oslog (any time)  os_log of Apple's frameworks goes nowhere on pearOS (no logd): two inline patches (os_log_type_enabled returns 1, _os_log_impl logs) write every format string, and the
                                 objects of %@ arguments, to the Finder log as "oslog[type]: ...".  This found the root cause of the menus that did not open (CoreUI exception in menu tracking).
   /tmp/finder-sample            a thread interrupts the main thread (SIGUSR2) every few ms and keeps its stack; when the file is removed the most frequent stacks are logged as image+offset frames
                                 (sym.py in this directory maps them to symbols with ipsw and the cache map).
   /tmp/finder-nx (remove it after one line of output)  what AppKit's menu bar asks Launch Services (GetFrontProcess, SameProcess, application type) and AppKit's private mouse-in-menu-bar functions (by address:
                                 macOS 26.7.2 cache, AppKit 0x7ff806d90000). */
#import "FCCommon.h"
#import <pthread.h>
#import <signal.h>
#import <sys/mman.h>
#import <errno.h>
#import <dlfcn.h>
#import <objc/message.h>

int backtrace(void **buf, int n);
@interface NSDictionary (FCProbe) - (NSArray *)keysSortedByValueUsingComparator:(NSComparator)c; @end
static pthread_t gMain; static void *gBuf[48]; static volatile int gN, gDone;
static volatile int gOnMain;
static void FCSampleSig(int s) { gOnMain = pthread_equal(pthread_self(), gMain); gN = backtrace(gBuf, 48); gDone = 1; }

static NSString *FCFrame(void *a)
{
	Dl_info i; if (dladdr(a, &i) && i.dli_fname) return [NSString stringWithFormat: @"%s+%lx", strrchr(i.dli_fname, '/') ? strrchr(i.dli_fname, '/') + 1 : i.dli_fname, (unsigned long)((char *)a - (char *)i.dli_fbase)]; return [NSString stringWithFormat: @"?%p", a];
}
/* what AppKit's NSMenuBarPresentationInstance isMouseInMenuBar asks: the front process, whether it is this one, the application type Launch Services gives */
static void FCNXProbe(void)
{
	typedef struct { uint32_t hi, lo; } PSN; PSN front = {0, 0}, cur = {0, 0}; unsigned char same = 0;
	short (*gfp)(PSN *) = dlsym(RTLD_DEFAULT, "GetFrontProcess"), (*gcp)(PSN *) = dlsym(RTLD_DEFAULT, "GetCurrentProcess"), (*sp)(PSN *, PSN *, unsigned char *) = dlsym(RTLD_DEFAULT, "SameProcess");
	short r1 = gfp ? gfp(&front) : -1, r2 = gcp ? gcp(&cur) : -1, r3 = sp ? sp(&front, &cur, &same) : -1;
	NSLog(@"nxprobe: GetFrontProcess %d psn %u/%u; GetCurrentProcess %d psn %u/%u; SameProcess %d same %d", r1, front.hi, front.lo, r2, cur.hi, cur.lo, r3, same);
	uint64_t (*asn)(void) = dlsym(RTLD_DEFAULT, "_LSGetCurrentApplicationASN"); void *(*cp)(int, uint64_t, CFStringRef) = dlsym(RTLD_DEFAULT, "_LSCopyApplicationInformationItem"); CFStringRef *key = dlsym(RTLD_DEFAULT, "_kLSApplicationTypeKey");
	uint64_t a = asn ? asn() : 0; void *t = (cp && key) ? cp(-2, a, *key) : NULL; NSLog(@"nxprobe: LS asn %llx (%p %p %p) type %@ (-2) ", (unsigned long long)a, asn, cp, key, t);
	if (cp && key) { void *t2 = cp(-1, a, *key); NSLog(@"nxprobe: type with session -1: %@; with fffffffe: %@", t2, cp(0xfffffffe, a, *key)); }
	dispatch_async(dispatch_get_main_queue(), ^{
		NSLog(@"nxprobe: NSApp active %d mainMenu %@", (int)NSApp.isActive, NSApp.mainMenu.title);
		{ void *sl = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY); int (*get)(void) = sl ? dlsym(sl, "SLSGetAppearanceThemeLegacy") : NULL;
		  id pref = CFBridgingRelease(CFPreferencesCopyValue(CFSTR("AppleInterfaceStyle"), kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)); id ud = [[NSUserDefaults standardUserDefaults] objectForKey: @"AppleInterfaceStyle"];
		  NSLog(@"nxprobe: appearance: SLS theme %d, CFPreferences AppleInterfaceStyle %@, NSUserDefaults %@, NSApp effectiveAppearance %@", get ? get() : -1, pref, ud, [[NSApp valueForKey: @"effectiveAppearance"] valueForKey: @"name"]);
		  for (NSWindow *w in NSApp.windows) NSLog(@"nxprobe:   window %@ visible %d effectiveAppearance %@ appearance %@", NSStringFromClass([w class]), (int)w.isVisible, [[w valueForKey: @"effectiveAppearance"] valueForKey: @"name"], [[w valueForKey: @"appearance"] valueForKey: @"name"]); }
		Class pi = NSClassFromString(@"NSMenuBarPresentationInstance"); SEL fe = NSSelectorFromString(@"forEachPresentationInstance:");
		if (pi && [pi respondsToSelector: fe]) [pi performSelector: fe withObject: ^(id inst) {
			SEL im = NSSelectorFromString(@"isMouseInMenuBar"), ow = NSSelectorFromString(@"_isMenuBarOwner"), ow2 = NSSelectorFromString(@"isMenuBarOwner");
			Dl_info di; dladdr(dlsym(RTLD_DEFAULT, "NSApplicationMain"), &di); uintptr_t base = (uintptr_t)di.dli_fbase, T = 0x7ff806d90000UL;
#define AK(a) (base + ((a) - T))
			typedef char (*F0)(void); typedef char (*F1)(id);
			NSLog(@"nxprobe: AppKit base %lx: trusted %d backgroundOnly %d menuBarOwner %d activeApp %d IN-MENUBAR %d", (unsigned long)base, ((F0)AK(0x7ff80787281eUL))(), ((F0)AK(0x7ff806df6ec8UL))(), ((F1)AK(0x7ff807f37ec1UL))(inst), ((F0)AK(0x7ff806d9d3c9UL))(), ((F1)AK(0x7ff807f37c6fUL))(inst));
			{ const uintptr_t cells[] = { 0x7ff8408ee708UL, 0x7ff8408e5898UL, 0x7ff840925f48UL, 0x7ff840925f18UL, 0x7ff8408e5cb8UL }; NSMutableString *n = [NSMutableString string]; for (int i = 0; i < 5; i++) [n appendFormat: @"%s ", sel_getName(*(SEL *)AK(cells[i]))]; NSLog(@"nxprobe: selectors %@", n);
			  (void)0; }
			NSLog(@"nxprobe: instance %@ isMouseInMenuBar %d (_isMenuBarOwner %d / %d)", inst, [inst respondsToSelector: im] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(inst, im) : -1, [inst respondsToSelector: ow] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(inst, ow) : -1, [inst respondsToSelector: ow2] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(inst, ow2) : -1);
		}];
		else NSLog(@"nxprobe: no NSMenuBarPresentationInstance (%@)", pi);
		{ SEL ps = NSSelectorFromString(@"_isScreenPointInMenuBar:"), vis = NSSelectorFromString(@"_isMenuBarVisible"), fv = NSSelectorFromString(@"_isFrontMenuBarVisible"), hot = NSSelectorFromString(@"_isMouseInMenuBarHotRegion");
		  CGPoint p1 = { 126, 785 }, p2 = { 126, 400 };
		  NSLog(@"nxprobe: class: screenPointInMenuBar(126,785) %d (126,400) %d; menuBarVisible %d frontMenuBarVisible %d", [pi respondsToSelector: ps] ? (int)((BOOL (*)(id, SEL, CGPoint))objc_msgSend)(pi, ps, p1) : -1, [pi respondsToSelector: ps] ? (int)((BOOL (*)(id, SEL, CGPoint))objc_msgSend)(pi, ps, p2) : -1, [pi respondsToSelector: vis] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(pi, vis) : -1, [pi respondsToSelector: fv] ? (int)((BOOL (*)(id, SEL))objc_msgSend)(pi, fv) : -1); (void)hot; }
		for (int meta = 0; meta < 2; meta++) { unsigned n = 0; Method *ms = class_copyMethodList(meta ? object_getClass(pi) : pi, &n); NSMutableString *l = [NSMutableString string]; for (unsigned i = 0; i < n; i++) [l appendFormat: @"%s ", sel_getName(method_getName(ms[i]))]; free(ms); if (0) NSLog(@"nxprobe: %@ methods: %@", meta ? @"class" : @"instance", l); }
	});
}
static void FCPatch(const char *sym, const void *to, int retval);
static void FCOsLogImpl(void *dso, void *log, int type, const char *fmt, uint8_t *buf, uint32_t size);
static void *FCSampler(void *arg)
{
	signal(SIGUSR2, FCSampleSig); sigset_t ss; sigemptyset(&ss); sigaddset(&ss, SIGUSR2); pthread_sigmask(SIG_BLOCK, &ss, NULL);       /* the sampler thread blocks it: the signal is sent to the main thread (pthread_kill), not to whichever thread the kernel picks */
	for (;;) {
		usleep(500000);
		{ static int patched; if (!patched && access("/tmp/finder-oslog", F_OK) == 0) { patched = 1; FCPatch("os_log_type_enabled", NULL, 1); FCPatch("_os_log_impl", (const void *)FCOsLogImpl, 0); } }
		if (access("/tmp/finder-nx", F_OK) == 0) { static time_t last; if (time(NULL) - last > 3) { last = time(NULL); FCNXProbe(); } } if (access("/tmp/finder-sample", F_OK) != 0) continue;
		NSMutableDictionary *h = [NSMutableDictionary dictionary]; int total = 0;
		while (access("/tmp/finder-sample", F_OK) == 0 && total < 4000) {
			gDone = 0; pthread_kill(gMain, SIGUSR2); for (int w = 0; w < 200 && !gDone; w++) usleep(500);
			if (gDone && gOnMain) { NSMutableString *k = [NSMutableString string]; int n = gN; void *b[48]; memcpy(b, gBuf, sizeof b); for (int j = 0; j < n && j < 40; j++) [k appendFormat: @"%@ ", FCFrame(b[j])]; h[k] = @([h[k] intValue] + 1); total++; }
			usleep(10000);
		}
		NSArray *keys = [h keysSortedByValueUsingComparator: ^NSComparisonResult(id a, id b) { return [b compare: a]; }]; NSLog(@"stackprobe: %d samples, %lu distinct", total, (unsigned long)keys.count);
		for (NSUInteger j = 0; j < keys.count && j < 12; j++) NSLog(@"stackprobe: %@ x %@: %@", h[keys[j]], @(j), keys[j]);
		while (access("/tmp/finder-sample", F_OK) == 0) usleep(500000);
	}
	return NULL;
}
/* os_log of Apple's frameworks goes nowhere on pearOS (no logd): with /tmp/finder-oslog present at start the format strings of every os_log call are written to the log, which says
   which path AppKit took (e.g. "Menubar mouse down ...", "Tracking in main menu, but mouse is not in menubar").  Two inline patches: os_log_type_enabled returns 1, _os_log_impl calls this. */
static void FCOsLogImpl(void *dso, void *log, int type, const char *fmt, uint8_t *buf, uint32_t size)
{
	if (access("/tmp/finder-oslog", F_OK) != 0) return;
	NSMutableString *objs = [NSMutableString string];
	if (fmt && buf && size >= 2 && strchr(fmt, '@')) {      /* buffer: flags, count, then per argument: descriptor, size, data; a %@ argument is the object pointer */
		int n = buf[1], pos = 2, idx = 0, conv = 0; const char *c = fmt; uint8_t isobj[16] = { 0 };
		while (*c && conv < 16) { if (*c == '%') { if (c[1] == '%') { c += 2; continue; } const char *e = c + 1; if (*e == '{') { while (*e && *e != '}') e++; if (*e) e++; } while (*e && !strchr("diouxXeEfFgGaAcsSpP@", *e)) e++; isobj[conv++] = (*e == '@'); c = *e ? e + 1 : e; } else c++; }
		for (idx = 0; idx < n && pos + 2 <= (int)size; idx++) { int sz = buf[pos + 1]; if (pos + 2 + sz > (int)size) break; if (idx < conv && isobj[idx] && sz == 8) { void *ptr; memcpy(&ptr, buf + pos + 2, 8); if (ptr) { id o = (__bridge id)ptr; @try { [objs appendFormat: @" [%@]", o]; } @catch (id e) {} } } pos += 2 + sz; }
	}
	NSLog(@"oslog[%d]: %s%@", type, fmt ? fmt : "(null)", objs);
}
static void FCPatch(const char *sym, const void *to, int retval)
{
	uint8_t *f = dlsym(RTLD_DEFAULT, sym); if (!f) { NSLog(@"oslog: no %s", sym); return; }
	uintptr_t pg = (uintptr_t)f & ~(uintptr_t)4095;
	static uint8_t tmp[8192]; memcpy(tmp, (void *)pg, 8192);      /* the page of a shared cache image is mapped read only: a private anonymous copy takes its place */
	if (mmap((void *)pg, 8192, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_FIXED | MAP_PRIVATE | MAP_ANON, -1, 0) == MAP_FAILED) { NSLog(@"oslog: mmap over %s failed (errno %d)", sym, errno); return; }
	memcpy((void *)pg, tmp, 8192);
	if (to) { f[0] = 0x48; f[1] = 0xb8; memcpy(f + 2, &to, 8); f[10] = 0xff; f[11] = 0xe0; } else { f[0] = 0xb8; memcpy(f + 1, &retval, 4); f[5] = 0xc3; }
	NSLog(@"oslog: patched %s at %p", sym, f);
}
__attribute__((constructor)) static void FCStackProbeInit(void)
{
	/* the patch is made when the trigger file appears (the sampler thread looks for it), so a Finder that starts without it stays fast */
	gMain = pthread_self(); pthread_t t; pthread_create(&t, NULL, FCSampler, NULL); pthread_detach(t);
}
