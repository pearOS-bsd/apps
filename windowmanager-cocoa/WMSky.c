/* The window server calls of the tiling agent (SkyLight, private: looked up at run time).  Own code, BSD-2-Clause. */
#include <stdint.h>
#include <dlfcn.h>
#include "WMTiling.h"
#define RTLD_DEFAULT_ ((void *)-2)
static int (*f_settags)(int, uint32_t, uint64_t *, int);
static int (*f_cid)(void), (*f_onscreen)(int, int, int, uint32_t *, int *), (*f_bounds)(int, uint32_t, WMRect *), (*f_level)(int, uint32_t, int *), (*f_owner)(int, uint32_t, int *);

int WMSkyInit(void)
{
	static int done, ok; if (done) return ok; done = 1;
	dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_NOW);
	void (*ini)(void) = dlsym(RTLD_DEFAULT_, "CGSInitialize"); if (ini) ini();
	f_cid = dlsym(RTLD_DEFAULT_, "SLSMainConnectionID"); f_onscreen = dlsym(RTLD_DEFAULT_, "SLSGetOnScreenWindowList");
	f_bounds = dlsym(RTLD_DEFAULT_, "SLSGetWindowBounds"); f_level = dlsym(RTLD_DEFAULT_, "SLSGetWindowLevel"); f_owner = dlsym(RTLD_DEFAULT_, "SLSGetWindowOwner"); f_settags = dlsym(RTLD_DEFAULT_, "SLSSetWindowTags");
	return ok = f_cid && f_onscreen && f_bounds && f_level;
}
int WMSkyWindows(uint32_t *ids, int max) { int n = 0; if (!WMSkyInit() || f_onscreen(f_cid(), 0, max, ids, &n) != 0) return 0; return n; }
int WMSkyBounds(uint32_t wid, WMRect *r) { return WMSkyInit() && f_bounds(f_cid(), wid, r) == 0; }
int WMSkyLevel(uint32_t wid) { int l = 0; return WMSkyInit() && f_level(f_cid(), wid, &l) == 0 ? l : -1000; }
int WMSkyOwner(uint32_t wid) { int o = -1; if (WMSkyInit() && f_owner) f_owner(f_cid(), wid, &o); return o; }
void WMSkySetTilingTag(uint32_t wid) { uint64_t t = 1ull << 57; if (WMSkyInit() && f_settags) f_settags(f_cid(), wid, &t, 64); }
