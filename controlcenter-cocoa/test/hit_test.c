/* cc -I.. hit_test.c -lm && ./a.out: the places of the buttons inside the tiles (CCHit.h) */
#include <assert.h>
#include <stdio.h>
#include "CCHit.h"
int main(void)
{
	assert(ccNowPlayingCommand(33, 111) == 5);	/* previous */
	assert(ccNowPlayingCommand(70, 111) == 2);	/* play / pause */
	assert(ccNowPlayingCommand(110, 111) == 4);	/* next */
	assert(ccNowPlayingCommand(33, 30) == 2);	/* the artwork */
	assert(ccAirPlayHit(265, 42));
	assert(ccAirPlayHit(255, 46));
	assert(!ccAirPlayHit(216, 42));			/* the end of the slider's track */
	assert(!ccAirPlayHit(231, 42));			/* the speaker.wave glyph */
	puts("hit_test: ok");
	return 0;
}
