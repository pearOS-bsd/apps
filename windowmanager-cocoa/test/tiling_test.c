/* host test of WMTiling.c against the numbers measured on the Mac VM (see docs/development/WINDOW-SNAPPING.md): cc -o /tmp/tt test/tiling_test.c WMTiling.c && /tmp/tt */
#include <stdio.h>
#include <math.h>
#include "../WMTiling.h"
static int fails;
static void ck(const char *n, WMRect g, double x, double y, double w, double h) { if (fabs(g.x - x) + fabs(g.y - y) + fabs(g.w - w) + fabs(g.h - h) > 0.01) { fails++; printf("FAIL %s: %g,%g %gx%g want %g,%g %gx%g\n", n, g.x, g.y, g.w, g.h, x, y, w, h); } }
static void hz(const char *n, int got, int want) { if (got != want) { fails++; printf("FAIL %s: %d want %d\n", n, got, want); } }
int main(void)
{
	WMRect s = { 0, 0, 1280, 800 }, v = wm_visible_frame(s, 30, 71), c = { 180, 64, 920, 520 }, f;
	ck("visible", v, 0, 30, 1280, 699);
	struct { const char *n; int pos; double x, y, w, h; } menu[] = {		/* Window > Move & Resize, CGWindowList bounds */
		{ "left", WM_TILE_LEFT, 0, 30, 641, 699 }, { "right", WM_TILE_RIGHT, 639, 30, 641, 699 }, { "top", WM_TILE_TOP, 0, 30, 1280, 350 }, { "bottom", WM_TILE_BOTTOM, 0, 378, 1280, 351 },
		{ "topleft", WM_TILE_TOPLEFT, 0, 30, 641, 350 }, { "topright", WM_TILE_TOPRIGHT, 639, 30, 641, 350 }, { "botleft", WM_TILE_BOTTOMLEFT, 0, 378, 641, 351 }, { "botright", WM_TILE_BOTTOMRIGHT, 639, 378, 641, 351 },
		{ "fill", WM_TILE_FILL, 0, 30, 1280, 699 } };
	for (unsigned i = 0; i < sizeof menu / sizeof *menu; i++) { if (!wm_tile_frame(menu[i].pos, v, c, 0, &f)) { fails++; printf("FAIL %s: none\n", menu[i].n); continue; } ck(menu[i].n, f, menu[i].x, menu[i].y, menu[i].w, menu[i].h); }
	struct { const char *n; int pos; double x, y, w, h; } drag[] = {		/* a drag to the edge */
		{ "left", WM_TILE_LEFT, -1, 30, 641, 699 }, { "right", WM_TILE_RIGHT, 640, 30, 641, 699 }, { "topleft", WM_TILE_TOPLEFT, -1, 30, 641, 350 }, { "topright", WM_TILE_TOPRIGHT, 640, 30, 641, 350 },
		{ "botleft", WM_TILE_BOTTOMLEFT, -1, 379, 641, 351 }, { "botright", WM_TILE_BOTTOMRIGHT, 640, 379, 641, 351 }, { "fill", WM_TILE_FILL, 0, 30, 1280, 699 } };
	for (unsigned i = 0; i < sizeof drag / sizeof *drag; i++) { wm_tile_frame(drag[i].pos, v, c, 1, &f); ck(drag[i].n, f, drag[i].x, drag[i].y, drag[i].w, drag[i].h); }
	WMRect w2 = { 0, 0, 923, 524 }; wm_tile_frame(WM_TILE_CENTER, v, w2, 0, &f); ck("center", f, 178.5, 117.5, 923, 524);
	hz("left edge", wm_hotzone(0, 400, s, 1, 1), WM_TILE_LEFT); hz("right edge", wm_hotzone(1279, 400, s, 1, 1), WM_TILE_RIGHT); hz("1 px in", wm_hotzone(1, 400, s, 1, 1), WM_TILE_NONE);
	hz("top", wm_hotzone(640, 0, s, 1, 1), WM_TILE_FILL); hz("top 100", wm_hotzone(100, 0, s, 1, 1), WM_TILE_FILL); hz("topleft 45", wm_hotzone(0, 45, s, 1, 1), WM_TILE_TOPLEFT); hz("left 50", wm_hotzone(0, 50, s, 1, 1), WM_TILE_LEFT);
	hz("botleft 780", wm_hotzone(0, 780, s, 1, 1), WM_TILE_BOTTOMLEFT); hz("left 775", wm_hotzone(0, 775, s, 1, 1), WM_TILE_LEFT); hz("bottom", wm_hotzone(640, 799, s, 1, 1), WM_TILE_NONE);
	hz("edge off", wm_hotzone(0, 400, s, 0, 1), WM_TILE_NONE); hz("top off", wm_hotzone(640, 0, s, 1, 0), WM_TILE_NONE);
	{	/* two halves: the user drags the right edge of the left window 100 points to the right: the right window follows */
		WMRect l, r, ln, rn; double xd, yd; wm_tile_frame(WM_TILE_LEFT, v, c, 1, &l); wm_tile_frame(WM_TILE_RIGHT, v, c, 1, &r); ln = l; ln.w += 100;
		if (!wm_divider_change(WM_TILE_LEFT, l, ln, &xd, &yd) || xd != 740 || yd == yd) { fails++; printf("FAIL divider: %g %g\n", xd, yd); }
		wm_follow_frame(WM_TILE_RIGHT, r, xd, yd, &rn); ck("follow right", rn, 740, 30, 541, 699); wm_follow_frame(WM_TILE_LEFT, l, xd, yd, &rn); ck("left itself", rn, -1, 30, 741, 699);
		/* four quarters: the user drags the bottom edge of the top left window 50 points up: the whole bottom row follows */
		WMRect tl, bl, bln; wm_tile_frame(WM_TILE_TOPLEFT, v, c, 1, &tl); wm_tile_frame(WM_TILE_BOTTOMLEFT, v, c, 1, &bl); ln = tl; ln.h -= 50;
		if (!wm_divider_change(WM_TILE_TOPLEFT, tl, ln, &xd, &yd) || xd == xd || yd != 330) { fails++; printf("FAIL row divider: %g %g\n", xd, yd); }
		wm_follow_frame(WM_TILE_BOTTOMLEFT, bl, xd, yd, &bln); ck("follow bottom", bln, -1, 330, 641, 400);
		{ WMRect mv = l; mv.x += 40; mv.y += 20; if (wm_divider_change(WM_TILE_LEFT, l, mv, &xd, &yd)) { fails++; printf("FAIL a move is not a divider change\n"); } }
		if (wm_divider_change(WM_TILE_LEFT, l, l, &xd, &yd)) { fails++; printf("FAIL no change reported a divider\n"); }
	}
	printf(fails ? "%d failed\n" : "all ok\n", fails); return fails != 0;
}
