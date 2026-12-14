/* Where a click lands inside a tile, in points from the tile's top left corner; the places are those that CCPanel draws.  Plain C: tested by test/hit_test.c. */
#ifndef CCHIT_H
#define CCHIT_H
#include <math.h>
/* the AirPlay button of the full-width Sound tile: a disc of 26 at (265, 42), right of the slider's track; it opens the list of outputs */
static inline int ccAirPlayHit(double dx, double dy) { return hypot(dx - 265, dy - 42) <= 13; }
/* the MediaRemote command of a click in the Now Playing tile: previous 5 at (33, 111), next 4 at (110, 111), elsewhere play / pause 2 (kMRTogglePlayPause 2, kMRNextTrack 4, kMRPreviousTrack 5) */
static inline int ccNowPlayingCommand(double dx, double dy)
{
	if (fabs(dy - 111) <= 16 && fabs(dx - 33) <= 18) return 5;
	if (fabs(dy - 111) <= 16 && fabs(dx - 110) <= 18) return 4;
	return 2;
}
#endif
