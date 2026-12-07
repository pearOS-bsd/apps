/* Debugging aid (WM_OSLOG=1): os_log of Apple's frameworks goes nowhere on pearOS (no logd).  Two inline patches (os_log_type_enabled answers yes, _os_log_impl writes the format and the %@ objects to stderr)
 * show what BoardServices says before it traps ("failure in ... : reason").  Same technique as finder-cocoa/test/e2e/dbg/FCStackProbe.m.  Own code, BSD-2-Clause. */
#import "WMPrefix.h"
#import <sys/mman.h>
#import <errno.h>

static void WMOsLogImpl(void *dso, void *log, int type, const char *fmt, uint8_t *buf, uint32_t size)
{
	NSMutableString *objs = [NSMutableString string];
	if (fmt && buf && size >= 2 && strchr(fmt, '@')) {      /* buffer: flags, count, then per argument: descriptor, size, data; a %@ argument is the object pointer */
		int n = buf[1], pos = 2, conv = 0; const char *c = fmt; uint8_t isobj[16] = { 0 };
		while (*c && conv < 16) { if (*c == '%') { if (c[1] == '%') { c += 2; continue; } const char *e = c + 1; if (*e == '{') { while (*e && *e != '}') e++; if (*e) e++; } while (*e && !strchr("diouxXeEfFgGaAcsSpP@", *e)) e++; isobj[conv++] = (*e == '@'); c = *e ? e + 1 : e; } else c++; }
		for (int idx = 0; idx < n && pos + 2 <= (int)size; idx++) {
			int sz = buf[pos + 1]; if (pos + 2 + sz > (int)size) break;
			if (idx < conv && isobj[idx] && sz == 8) { void *ptr; memcpy(&ptr, buf + pos + 2, 8); if (ptr) { id o = (__bridge id)ptr; @try { [objs appendFormat: @" [%@]", o]; } @catch (id e) { } } }
			pos += 2 + sz;
		}
	}
	fprintf(stderr, "oslog[%d]: %s%s\n", type, fmt ? fmt : "(null)", objs.UTF8String); fflush(stderr);
}
static void WMPatch(const char *sym, const void *to, int retval)
{
	uint8_t *f = dlsym(RTLD_DEFAULT, sym); if (!f) { WMLog(@"oslog: no %s", sym); return; }
	uintptr_t pg = (uintptr_t)f & ~(uintptr_t)4095;
	static uint8_t tmp[2][8192]; static int n; uint8_t *t = tmp[n++ & 1]; memcpy(t, (void *)pg, 8192);      /* the page of a shared cache image is mapped read only: a private anonymous copy takes its place */
	if (mmap((void *)pg, 8192, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_FIXED | MAP_PRIVATE | MAP_ANON, -1, 0) == MAP_FAILED) { WMLog(@"oslog: mmap over %s failed (errno %d)", sym, errno); return; }
	memcpy((void *)pg, t, 8192);
	if (to) { f[0] = 0x48; f[1] = 0xb8; memcpy(f + 2, &to, 8); f[10] = 0xff; f[11] = 0xe0; } else { f[0] = 0xb8; memcpy(f + 1, &retval, 4); f[5] = 0xc3; }
	WMLog(@"oslog: patched %s at %p", sym, f);
}
static void (*gRaiseOrig)(id, SEL);
static void (*gThrowOrig)(id);
extern int backtrace(void **, int);
static void WMThrow(id e)
{
	void *bt[24]; int n = backtrace(bt, 24); NSMutableString *st = [NSMutableString string]; for (int i = 0; i < n; i++) [st appendFormat: @" %p", bt[i]];
	fprintf(stderr, "objc_exception_throw: %s\n  frames:%s\n", [[e description] UTF8String], st.UTF8String); fflush(stderr);
	gThrowOrig(e);
}
/* an inline hook with a trampoline: the first 12 bytes of objc_exception_throw (5 instructions: push rbp; mov rbp,rsp; push r15; push r14; push r13; push r12) are copied, the function starts with a jump to ours */
static void WMHookThrow(void)
{
	uint8_t *f = dlsym(RTLD_DEFAULT, "objc_exception_throw"); if (!f || f[0] != 0x55 || f[1] != 0x48 || f[4] != 0x41 || f[5] != 0x57) { WMLog(@"hook: objc_exception_throw has another prologue"); return; }
	uint8_t *tr = mmap(NULL, 4096, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANON, -1, 0); if (tr == MAP_FAILED) return;
	memcpy(tr, f, 12); void *back = f + 12; tr[12] = 0x48; tr[13] = 0xb8; memcpy(tr + 14, &back, 8); tr[22] = 0xff; tr[23] = 0xe0;
	gThrowOrig = (void (*)(id))tr;
	uintptr_t pg = (uintptr_t)f & ~(uintptr_t)4095; static uint8_t tmp[8192]; memcpy(tmp, (void *)pg, 8192);
	if (mmap((void *)pg, 8192, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_FIXED | MAP_PRIVATE | MAP_ANON, -1, 0) == MAP_FAILED) { WMLog(@"hook: mmap failed"); return; }
	memcpy((void *)pg, tmp, 8192); void *to = (void *)WMThrow; f[0] = 0x48; f[1] = 0xb8; memcpy(f + 2, &to, 8); f[10] = 0xff; f[11] = 0xe0;
	WMLog(@"hooked objc_exception_throw at %p", f);
}
static void WMRaise(id self, SEL _cmd) { fprintf(stderr, "exception raised: %s: %s\n  %s\n", [[self name] UTF8String], [[self reason] UTF8String], [[[self callStackSymbols] description] UTF8String]); fflush(stderr); gRaiseOrig(self, _cmd); }
/* what BoardServices knows about the protocol: the method with the reply block, its last argument, the block's arguments (the reply block it builds is made from these) */
static void WMProbeProtocol(void)
{
	dlopen("/System/Library/PrivateFrameworks/WindowManagement.framework/WindowManagement", RTLD_NOW); dlopen("/System/Library/PrivateFrameworks/BoardServices.framework/BoardServices", RTLD_NOW);
	Class P = NSClassFromString(@"BSObjCProtocol"); void *pr = (__bridge void *)objc_getProtocol("WMXPCServerInterface"); if (!P || !pr) { WMLog(@"probe: BSObjCProtocol %p protocol %p", P, pr); return; }
	@try {
		id bp = [P performSelector: NSSelectorFromString(@"protocolForProtocol:") withObject: (__bridge id)pr];
		id m = [bp performSelector: NSSelectorFromString(@"methodForSelector:") withObject: nil];
		(void)m;
		for (id mm in [bp performSelector: NSSelectorFromString(@"methods")]) {
			id last = [mm performSelector: NSSelectorFromString(@"lastArgument")]; WMLog(@"probe: %@ encoding %@ last %@", [mm performSelector: NSSelectorFromString(@"name")], [mm performSelector: NSSelectorFromString(@"encoding")], last);
			if (last && [last respondsToSelector: NSSelectorFromString(@"isBlock")] && ((BOOL (*)(id, SEL))objc_msgSend)(last, NSSelectorFromString(@"isBlock"))) { id ba = [last performSelector: NSSelectorFromString(@"blockArguments")]; uintptr_t *w = (uintptr_t *)(__bridge void *)last; WMLog(@"probe:   block value %p words: %lx %lx %lx %lx %lx %lx %lx %lx %lx %lx; blockArguments %p %@", w, w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], (__bridge void *)ba, ba ? NSStringFromClass([ba class]) : @"nil"); }
		}
	} @catch (id e) { WMLog(@"probe: exception %@", e); }
}
/* what the space and menu bar calls of SkyLight answer (the menu code of AppKit takes other ways when the displays have separate Spaces) */
static void WMProbeSpaces(void)
{
	int (*mc)(void) = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); void *(*cam)(int) = dlsym(RTLD_DEFAULT, "SLSCopyActiveMenuBarDisplayIdentifier"); void *(*cms)(int) = dlsym(RTLD_DEFAULT, "SLSCopyManagedDisplaySpaces");
	uint64_t (*gas)(int) = dlsym(RTLD_DEFAULT, "SLSGetActiveSpace"); unsigned (*mdid)(void) = dlsym(RTLD_DEFAULT, "SLMainDisplayID");
	if (!mc) { WMLog(@"spaces: no SLSMainConnectionID"); return; }
	int cid = mc(); WMLog(@"spaces: cid %d main display %u active space %llu", cid, mdid ? mdid() : 0, gas ? gas(cid) : 0);
	if (cam) { id u = (__bridge_transfer id)cam(cid); WMLog(@"spaces: SLSCopyActiveMenuBarDisplayIdentifier = %@", u); }
	if (cms) { id a = (__bridge_transfer id)cms(cid); WMLog(@"spaces: SLSCopyManagedDisplaySpaces = %@", [[a description] stringByReplacingOccurrencesOfString: @"\n" withString: @" "]); }
	{ unsigned (*gdu)(void *) = dlsym(RTLD_DEFAULT, "SLSGetDisplayForUUID"); int (*gdw)(void *, int, unsigned *, int *) = dlsym(RTLD_DEFAULT, "SLSGetDisplaysWithUUID"); void *(*cdu)(unsigned) = dlsym(RTLD_DEFAULT, "SLSCopyDisplayUUID");
	  int (*gdl)(unsigned, unsigned *, unsigned *) = dlsym(RTLD_DEFAULT, "SLSGetActiveDisplayList");
	  (void)gdu;        /* SLSGetDisplayForUUID(NULL) crashes in CFUUIDGetUUIDBytes: a display identifier must be a UUID string */
	  unsigned ids[8] = { 0 }; int n = -1; if (0 && gdw) { int r = gdw(NULL, 1, ids, &n); WMLog(@"spaces: SLSGetDisplaysWithUUID(NULL, 1) = %d, count %d, first %u", r, n, ids[0]); }
	  unsigned al[8] = { 0 }, an = 0; if (gdl) { int r = gdl(8, al, &an); WMLog(@"spaces: SLSGetActiveDisplayList = %d, count %u, first %u", r, an, al[0]); }
	  if (cdu) { id u = (__bridge_transfer id)cdu(mdid ? mdid() : 1); WMLog(@"spaces: SLSCopyDisplayUUID(main) = %@", u); } }
	Class mu = NSClassFromString(@"NSMenuUtils"); if (mu) { unsigned (*ad)(id, SEL) = (void *)objc_msgSend; SEL sa = NSSelectorFromString(@"activeDisplay"); if ([mu respondsToSelector: sa]) WMLog(@"spaces: +[NSMenuUtils activeDisplay] = %u", ad(mu, sa)); }
	Class mp = NSClassFromString(@"NSMenuBarPresentationInstance"); if (mp) { SEL fv = NSSelectorFromString(@"_isFrontMenuBarVisible"), as = NSSelectorFromString(@"_activeMenuBarScreen"); if ([mp respondsToSelector: fv]) WMLog(@"spaces: _isFrontMenuBarVisible = %d", (int)((BOOL (*)(id, SEL))objc_msgSend)(mp, fv)); if ([mp respondsToSelector: as]) WMLog(@"spaces: _activeMenuBarScreen = %@", ((id (*)(id, SEL))objc_msgSend)(mp, as)); }
}
void WMDebugStart(void)
{
	if (getenv("WM_PROBE2")) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ WMProbeSpaces(); });
	if (getenv("WM_PROBE")) WMProbeProtocol();
	if (getenv("WM_LOG")) { int (*mc)(void) = dlsym(RTLD_DEFAULT, "SLSMainConnectionID"); int (*gm)(int) = dlsym(RTLD_DEFAULT, "SLSGetSpaceManagementMode"); WMLog(@"SLSGetSpaceManagementMode(main) = %d", mc && gm ? gm(mc()) : -99); }
	if (getenv("WM_LOG")) { SEL sp = NSSelectorFromString(@"_spacePerDisplay"); WMLog(@"+[NSScreen _spacePerDisplay] = %d", [NSScreen respondsToSelector: sp] ? (int)((BOOL (*)(id, SEL))objc_msgSend)([NSScreen class], sp) : -1); }
	if (!getenv("WM_OSLOG")) return;
	{ Method m = class_getInstanceMethod([NSException class], @selector(raise)); gRaiseOrig = (void (*)(id, SEL))method_getImplementation(m); method_setImplementation(m, (IMP)WMRaise); }
	WMPatch("os_log_type_enabled", NULL, 1); WMPatch("_os_log_impl", (const void *)WMOsLogImpl, 0); WMPatch("_os_log_error_impl", (const void *)WMOsLogImpl, 0); WMPatch("_os_log_fault_impl", (const void *)WMOsLogImpl, 0);
	WMHookThrow();
}
