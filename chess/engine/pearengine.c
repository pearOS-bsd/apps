/* pearengine: a chess engine of our own that speaks the line protocol Apple's Chess front end uses with its engine (xboard-style: xboard, confirm_moves, new, force,
 * go, setboard, sd, remove, undo, coordinate moves answered by "Legal move:" or "Illegal move:", "move e7e5", "1-0 {...}").  It replaces Apple's GPL engine, whose code is NOT used or copied.
 * Written for pearOS, BSD-2-Clause.  Variants (crazyhouse, suicide, losers) are not supported. */
#include "engine.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <ctype.h>

#define MAXH 1024
static Position hist[MAXH]; static int nh; static int force, depth = 4, over;

static void coord(Move m, char *o) { o[0] = 'a' + (m.from & 7); o[1] = '1' + (m.from >> 3); o[2] = 'a' + (m.to & 7); o[3] = '1' + (m.to >> 3); o[4] = m.promo ? "?pnbrq"[m.promo] : 0; o[5] = 0; if (!m.promo) o[4] = 0; }
static void newgame(void) { pos_start(&hist[0]); nh = 1; force = 0; over = 0; printf("tellics set 1 Sjeng pear\n"); }
static void result_if_over(void) {
	Position *p = &hist[nh - 1]; int st = pos_status(p); over = st != 0;
	if (st == 1) printf(p->side > 0 ? "0-1 {Black mates}\n" : "1-0 {White mates}\n"); else if (st == 2) printf("1/2-1/2 {Stalemate}\n"); else if (st == 3) printf("1/2-1/2 {Draw by fifty move rule}\n"); else if (st == 4) printf("1/2-1/2 {Insufficient material}\n");
}
static void play(Move m) { if (nh < MAXH) { hist[nh] = hist[nh - 1]; pos_make(&hist[nh], m); nh++; } }
static void think(void) {
	Position *p = &hist[nh - 1]; if (pos_status(p)) { result_if_over(); return; }
	int sc, f; Move m = engine_best_timed(p, depth, 4.0, &sc, &f); if (!f) { result_if_over(); return; }
	char c[8]; coord(m, c); play(m); printf("move %s\n", c); fflush(stdout); result_if_over();
}
int main(void) {
	char line[1024]; setvbuf(stdout, NULL, _IOLBF, 0); srand(12345); pos_start(&hist[0]); nh = 1;
	while (fgets(line, sizeof line, stdin)) {
		char *s = line; size_t n = strlen(s); while (n && (s[n - 1] == '\n' || s[n - 1] == '\r')) s[--n] = 0;
		while (*s == '?') s++;                                   /* "?" interrupts a search; ours is not interruptible, the prefix is dropped */
		if (!*s) continue;
		if (!strcmp(s, "xboard") || !strcmp(s, "confirm_moves") || !strcmp(s, "hard") || !strcmp(s, "easy") || !strcmp(s, "post") || !strcmp(s, "nopost") || !strncmp(s, "level", 5) || !strncmp(s, "time", 4) || !strncmp(s, "otim", 4) || !strncmp(s, "holding", 7) || !strncmp(s, "st ", 3) || !strncmp(s, "random", 6) || !strncmp(s, "protover", 8) || !strcmp(s, "white") || !strcmp(s, "black")) continue;
		if (!strcmp(s, "new")) { newgame(); continue; }
		if (!strncmp(s, "variant", 7)) { if (strstr(s, "normal")) continue; printf("Error (unsupported variant): %s\n", s); continue; }
		if (!strcmp(s, "force")) { force = 1; continue; }
		if (!strcmp(s, "go")) { force = 0; think(); continue; }
		if (!strncmp(s, "sd ", 3)) { int d = atoi(s + 3); depth = d <= 0 ? 5 : d > 8 ? 8 : d; continue; }
		if (!strncmp(s, "setboard ", 9)) { Position p; if (!pos_from_fen(&p, s + 9)) { hist[0] = p; nh = 1; over = 0; } else printf("Error (bad FEN): %s\n", s); continue; }
		if (!strcmp(s, "remove")) { if (nh >= 3) nh -= 2; else nh = 1; over = 0; continue; }
		if (!strcmp(s, "undo")) { if (nh >= 2) nh--; over = 0; continue; }
		if (!strncmp(s, "ping", 4)) { printf("pong %s\n", s + 4 + (s[4] == ' ')); continue; }
		if (!strcmp(s, "quit")) break;
		Move m; if (move_parse(&hist[nh - 1], s, &m)) {                  /* a move of the other side */
			printf("Legal move: %s\n", s); play(m); result_if_over(); if (!force && !over) think();
		} else printf("Illegal move: %s\n", s);
	}
	return 0;
}
