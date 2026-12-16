/* cc -O2 -o perft ../src/engine.c perft.c && ./perft : move generation checked against the published perft counts of the standard test positions. */
#include "../engine/engine.h"
#include <stdio.h>
#include <string.h>
static int bad;
static void t(const char *fen, int d, long want) { Position p; pos_from_fen(&p, fen); long g = engine_perft(&p, d); printf("%s d%d %ld %s\n", fen, d, g, g == want ? "ok" : "WRONG"); if (g != want) bad = 1; }
int main(void) {
	t("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 4, 197281);
	t("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862);
	t("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238);
	t("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467);
	t("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379);
	Position p; Move m; char s[16]; pos_start(&p); if (!move_parse(&p, "e4", &m)) bad = 1; move_san(&p, m, s, 16); printf("e4 -> %s\n", s);
	pos_from_fen(&p, "6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1"); int sc, f; m = engine_best(&p, 3, &sc, &f); move_san(&p, m, s, 16); printf("mate in one: %s score %d\n", s, sc); if (strcmp(s, "Ra8#")) bad = 1;
	return bad;
}
