#include "CCAudio.h"
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <stdint.h>
#include <stdlib.h>
#include <unistd.h>

#define	FOURCC(a, b, c, d)	((uint32_t)(a) << 24 | (uint32_t)(b) << 16 | (uint32_t)(c) << 8 | (uint32_t)(d))
typedef struct { uint32_t selector, scope, element; } address;
typedef int (*getter)(uint32_t, const address *, uint32_t, const void *, uint32_t *, void *);
typedef int (*setter)(uint32_t, const address *, uint32_t, const void *, uint32_t, const void *);

static getter get;
static setter set;

/* CoreAudio, as on a Mac.  pearOS has it where its coreaudiod is installed (d/darwin/coreaudiod); without the daemon a call never returns, so the framework is not loaded there. */
void *
ccaudio_framework(void)
{
	if (access("/boot/kernel/kernel", F_OK) == 0 && (getenv("CC_NO_COREAUDIO") != NULL || access("/usr/sbin/coreaudiod", X_OK) != 0))
		return (NULL);
	return (dlopen("/System/Library/Frameworks/CoreAudio.framework/CoreAudio", RTLD_LAZY));
}

/* the default output device, 0 without CoreAudio (asked each time: the user can switch) */
static uint32_t
device(void)
{
	static int tried;
	address a = { FOURCC('d', 'O', 'u', 't'), FOURCC('g', 'l', 'o', 'b'), 0 };
	uint32_t dev = 0, size = sizeof(dev);

	if (!tried) {
		void *h = ccaudio_framework();

		tried = 1;
		if (h != NULL) {
			get = (getter)dlsym(h, "AudioObjectGetPropertyData");
			set = (setter)dlsym(h, "AudioObjectSetPropertyData");
		}
	}
	if (get == NULL || set == NULL || get(1, &a, 0, NULL, &size, &dev) != 0)
		return (0);
	return (dev);
}

int
ccaudio_volume_get(double *v)
{
	address a = { FOURCC('v', 'm', 'v', 'c'), FOURCC('o', 'u', 't', 'p'), 0 };
	uint32_t dev = device(), size = sizeof(float);
	float f = 0;

	if (dev == 0 || get(dev, &a, 0, NULL, &size, &f) != 0)
		return (0);
	*v = f;
	return (1);
}

int
ccaudio_volume_set(double v)
{
	address volume = { FOURCC('v', 'm', 'v', 'c'), FOURCC('o', 'u', 't', 'p'), 0 }, mute = { FOURCC('m', 'u', 't', 'e'), FOURCC('o', 'u', 't', 'p'), 0 };
	uint32_t dev = device(), m;
	float f = v < 0 ? 0.0f : v > 1 ? 1.0f : (float)v;

	if (dev == 0 || set(dev, &volume, 0, NULL, sizeof(f), &f) != 0)
		return (0);
	m = f <= 0.0f;
	(void)set(dev, &mute, 0, NULL, sizeof(m), &m);
	return (1);
}

typedef struct { void *in; uint32_t insize; void *out; uint32_t outsize; } AudioValueTranslation;

/* kAudioDevicePropertyDataSource and its name, else kAudioObjectPropertyName */
int
ccaudio_output_name(char *name, unsigned long size)
{
	address src = { FOURCC('s', 's', 'r', 'c'), FOURCC('o', 'u', 't', 'p'), 0 }, cfname = { FOURCC('l', 's', 'c', 'n'), FOURCC('o', 'u', 't', 'p'), 0 };
	address devname = { FOURCC('l', 'n', 'a', 'm'), FOURCC('g', 'l', 'o', 'b'), 0 };
	uint32_t dev = device(), id = 0, n = sizeof(id);
	CFStringRef s = NULL;
	int ok;

	if (dev == 0)
		return (0);
	if (get(dev, &src, 0, NULL, &n, &id) == 0) {
		AudioValueTranslation t = { &id, sizeof(id), &s, sizeof(s) };

		n = sizeof(t);
		if (get(dev, &cfname, 0, NULL, &n, &t) != 0)
			s = NULL;
	}
	n = sizeof(s);
	if (s == NULL && get(dev, &devname, 0, NULL, &n, &s) != 0)
		return (0);
	if (s == NULL)
		return (0);
	ok = CFStringGetCString(s, name, (CFIndex)size, kCFStringEncodingUTF8);
	CFRelease(s);
	return (ok);
}
