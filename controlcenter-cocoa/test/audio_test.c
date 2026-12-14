/* The slider's level through CoreAudio.  Needs CoreAudio with an output device (the Mac, or pearOS with coreaudiod): prints the level, sets two levels and zero, restores.
 * cc -o audio_test test/audio_test.c CCAudio.c && ./audio_test */
#include "../CCAudio.h"
#include <math.h>
#include <stdio.h>

int
main(void)
{
	double before, v;
	int bad = 0;

	if (!ccaudio_volume_get(&before)) {
		printf("audio_test: no CoreAudio output\n");
		return (2);
	}
	for (double want = 0.25; want <= 0.75; want += 0.5) {
		int ok = ccaudio_volume_set(want) && ccaudio_volume_get(&v);

		printf("set %.2f: %s, reads %.2f\n", want, ok ? "ok" : "refused", ok ? v : -1.0);
		bad += !ok || fabs(v - want) > 0.02;
	}
	bad += !ccaudio_volume_set(0) || !ccaudio_volume_get(&v) || v > 0.01;
	ccaudio_volume_set(before);
	printf("audio_test: %s\n", bad ? "FAIL" : "ok");
	return (bad != 0);
}
