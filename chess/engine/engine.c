/* See engine.h.  Own implementation (mailbox board, pseudo-legal generation + legality filter, negamax with alpha-beta). */
#include "engine.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <ctype.h>
#include <time.h>

static const int KN[8][2] = {{1,2},{2,1},{2,-1},{1,-2},{-1,-2},{-2,-1},{-2,1},{-1,2}};
static const int KG[8][2] = {{1,0},{1,1},{0,1},{-1,1},{-1,0},{-1,-1},{0,-1},{1,-1}};
#define F(s) ((s) & 7)
#define R(s) ((s) >> 3)
#define ON(f, r) ((f) >= 0 && (f) < 8 && (r) >= 0 && (r) < 8)

void pos_start(Position *p) { pos_from_fen(p, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"); }

int pos_from_fen(Position *p, const char *fen) {
	memset(p, 0, sizeof *p); p->ep = -1; int f = 0, r = 7; const char *c = fen;
	for (; *c && *c != ' '; c++) {
		if (*c == '/') { r--; f = 0; } else if (isdigit((unsigned char)*c)) f += *c - '0';
		else { const char *k = strchr("pnbrqk", tolower((unsigned char)*c)); if (!k || !ON(f, r)) return 1; int t = (int)(k - "pnbrqk") + 1; p->sq[r * 8 + f] = isupper((unsigned char)*c) ? t : -t; f++; }
	}
	if (*c == ' ') c++; p->side = *c == 'b' ? -1 : 1; while (*c && *c != ' ') c++; if (*c) c++;
	for (; *c && *c != ' '; c++) { if (*c == 'K') p->castle |= 1; if (*c == 'Q') p->castle |= 2; if (*c == 'k') p->castle |= 4; if (*c == 'q') p->castle |= 8; }
	if (*c) c++; if (*c && *c != '-' && c[1]) p->ep = (c[1] - '1') * 8 + (c[0] - 'a'); while (*c && *c != ' ') c++; if (*c) c++;
	p->halfmove = *c ? atoi(c) : 0; while (*c && *c != ' ') c++; p->fullmove = *c ? atoi(c) : 1; if (p->fullmove < 1) p->fullmove = 1;
	return 0;
}

void pos_to_fen(const Position *p, char *o, int cap) {
	char b[128]; int n = 0;
	for (int r = 7; r >= 0; r--) { int e = 0; for (int f = 0; f < 8; f++) { int v = p->sq[r * 8 + f]; if (!v) { e++; continue; } if (e) b[n++] = '0' + e, e = 0; char ch = "pnbrqk"[abs(v) - 1]; b[n++] = v > 0 ? toupper(ch) : ch; } if (e) b[n++] = '0' + e; if (r) b[n++] = '/'; }
	b[n++] = ' '; b[n++] = p->side > 0 ? 'w' : 'b'; b[n++] = ' ';
	if (!p->castle) b[n++] = '-'; else { if (p->castle & 1) b[n++] = 'K'; if (p->castle & 2) b[n++] = 'Q'; if (p->castle & 4) b[n++] = 'k'; if (p->castle & 8) b[n++] = 'q'; }
	b[n++] = ' '; if (p->ep < 0) b[n++] = '-'; else { b[n++] = 'a' + F(p->ep); b[n++] = '1' + R(p->ep); }
	b[n] = 0; snprintf(o, cap, "%s %d %d", b, p->halfmove, p->fullmove);
}

int pos_attacked(const Position *p, int sq, int by) {
	int f = F(sq), r = R(sq);
	int pr = r - by;                                                /* a pawn of `by` stands one rank behind the target as seen from `by` */
	for (int d = -1; d <= 1; d += 2) if (ON(f + d, pr) && p->sq[pr * 8 + f + d] == by) return 1;
	for (int i = 0; i < 8; i++) { int ff = f + KN[i][0], rr = r + KN[i][1]; if (ON(ff, rr) && p->sq[rr * 8 + ff] == 2 * by) return 1; }
	for (int i = 0; i < 8; i++) { int ff = f + KG[i][0], rr = r + KG[i][1]; if (ON(ff, rr) && p->sq[rr * 8 + ff] == 6 * by) return 1; }
	for (int i = 0; i < 8; i++) {
		int diag = (KG[i][0] && KG[i][1]);
		for (int ff = f + KG[i][0], rr = r + KG[i][1]; ON(ff, rr); ff += KG[i][0], rr += KG[i][1]) {
			int v = p->sq[rr * 8 + ff]; if (!v) continue;
			if (v == 5 * by || v == (diag ? 3 : 4) * by) return 1; break;
		}
	}
	return 0;
}

static int king_sq(const Position *p, int side) { for (int i = 0; i < 64; i++) if (p->sq[i] == 6 * side) return i; return -1; }
int pos_in_check(const Position *p) { int k = king_sq(p, p->side); return k >= 0 && pos_attacked(p, k, -p->side); }

static void add(Move *o, int *n, int from, int to, int promo) { o[*n].from = from; o[*n].to = to; o[*n].promo = promo; (*n)++; }

static int gen_pseudo(const Position *p, Move *o) {
	int n = 0, s = p->side;
	for (int sq = 0; sq < 64; sq++) {
		int v = p->sq[sq]; if (!v || (v > 0) != (s > 0)) continue; int t = abs(v), f = F(sq), r = R(sq);
		if (t == 1) {
			int r1 = r + s, last = (s > 0 ? 7 : 0);
			if (ON(f, r1) && !p->sq[r1 * 8 + f]) {
				if (r1 == last) for (int pr = 5; pr >= 2; pr--) add(o, &n, sq, r1 * 8 + f, pr); else add(o, &n, sq, r1 * 8 + f, 0);
				int start = s > 0 ? 1 : 6; if (r == start && !p->sq[(r + 2 * s) * 8 + f]) add(o, &n, sq, (r + 2 * s) * 8 + f, 0);
			}
			for (int d = -1; d <= 1; d += 2) if (ON(f + d, r1)) {
				int to = r1 * 8 + f + d, tv = p->sq[to];
				if ((tv && (tv > 0) != (s > 0)) || (!tv && to == p->ep)) { if (r1 == last) for (int pr = 5; pr >= 2; pr--) add(o, &n, sq, to, pr); else add(o, &n, sq, to, 0); }
			}
		} else if (t == 2 || t == 6) {
			for (int i = 0; i < 8; i++) { int ff = f + (t == 2 ? KN[i][0] : KG[i][0]), rr = r + (t == 2 ? KN[i][1] : KG[i][1]); if (!ON(ff, rr)) continue; int tv = p->sq[rr * 8 + ff]; if (!tv || (tv > 0) != (s > 0)) add(o, &n, sq, rr * 8 + ff, 0); }
			if (t == 6) {                                           /* castling: squares empty, king not in check, not through or into check */
				int base = s > 0 ? 0 : 56, ks = s > 0 ? 1 : 4, qs = s > 0 ? 2 : 8;
				if (sq == base + 4 && !pos_attacked(p, sq, -s)) {
					if ((p->castle & ks) && p->sq[base + 7] == 4 * s && !p->sq[base + 5] && !p->sq[base + 6] && !pos_attacked(p, base + 5, -s) && !pos_attacked(p, base + 6, -s)) add(o, &n, sq, base + 6, 0);
					if ((p->castle & qs) && p->sq[base] == 4 * s && !p->sq[base + 1] && !p->sq[base + 2] && !p->sq[base + 3] && !pos_attacked(p, base + 3, -s) && !pos_attacked(p, base + 2, -s)) add(o, &n, sq, base + 2, 0);
				}
			}
		} else {
			for (int i = 0; i < 8; i++) {
				int diag = KG[i][0] && KG[i][1]; if (t == 3 && !diag) continue; if (t == 4 && diag) continue;
				for (int ff = f + KG[i][0], rr = r + KG[i][1]; ON(ff, rr); ff += KG[i][0], rr += KG[i][1]) { int tv = p->sq[rr * 8 + ff]; if (tv && (tv > 0) == (s > 0)) break; add(o, &n, sq, rr * 8 + ff, 0); if (tv) break; }
			}
		}
	}
	return n;
}

void pos_make(Position *p, Move m) {
	int v = p->sq[m.from], t = abs(v), s = p->side, cap = p->sq[m.to];
	if (t == 1 && m.to == p->ep && !cap) p->sq[m.to - 8 * s] = 0;     /* en passant capture */
	p->sq[m.to] = m.promo ? m.promo * s : v; p->sq[m.from] = 0;
	if (t == 6 && abs(m.to - m.from) == 2) { int base = s > 0 ? 0 : 56; if (m.to == base + 6) { p->sq[base + 5] = p->sq[base + 7]; p->sq[base + 7] = 0; } else { p->sq[base + 3] = p->sq[base]; p->sq[base] = 0; } }
	p->ep = (t == 1 && abs(m.to - m.from) == 16) ? (m.from + m.to) / 2 : -1;
	if (t == 6) p->castle &= s > 0 ? ~3 : ~12;
	if (m.from == 0 || m.to == 0) p->castle &= ~2; if (m.from == 7 || m.to == 7) p->castle &= ~1;
	if (m.from == 56 || m.to == 56) p->castle &= ~8; if (m.from == 63 || m.to == 63) p->castle &= ~4;
	p->halfmove = (t == 1 || cap) ? 0 : p->halfmove + 1; if (s < 0) p->fullmove++; p->side = -s;
}

int pos_gen_legal(const Position *p, Move *out) {
	Move ps[256]; int n = gen_pseudo(p, ps), k = 0;
	for (int i = 0; i < n; i++) { Position q = *p; pos_make(&q, ps[i]); int ks = king_sq(&q, p->side); if (ks >= 0 && !pos_attacked(&q, ks, -p->side)) out[k++] = ps[i]; }
	return k;
}

int pos_status(const Position *p) {
	Move m[256]; int n = pos_gen_legal(p, m);
	if (!n) return pos_in_check(p) ? 1 : 2;
	if (p->halfmove >= 100) return 3;
	int minor = 0, other = 0; for (int i = 0; i < 64; i++) { int t = abs(p->sq[i]); if (t == 2 || t == 3) minor++; else if (t && t != 6) other++; }
	if (!other && minor <= 1) return 4;
	return 0;
}

long engine_perft(const Position *p, int depth) {
	if (!depth) return 1; Move m[256]; int n = pos_gen_legal(p, m); if (depth == 1) return n; long t = 0;
	for (int i = 0; i < n; i++) { Position q = *p; pos_make(&q, m[i]); t += engine_perft(&q, depth - 1); }
	return t;
}

/* ---- evaluation: material and piece-square tables (own values, simplified) ---- */
static const int VAL[7] = {0, 100, 320, 330, 500, 900, 0};
static const int PST[7][64] = {
	{0},
	{ 0,0,0,0,0,0,0,0,  5,10,10,-20,-20,10,10,5,  5,-5,-10,0,0,-10,-5,5,  0,0,0,20,20,0,0,0,  5,5,10,25,25,10,5,5,  10,10,20,30,30,20,10,10,  50,50,50,50,50,50,50,50,  0,0,0,0,0,0,0,0 },
	{ -50,-40,-30,-30,-30,-30,-40,-50,  -40,-20,0,5,5,0,-20,-40,  -30,5,10,15,15,10,5,-30,  -30,0,15,20,20,15,0,-30,  -30,5,15,20,20,15,5,-30,  -30,0,10,15,15,10,0,-30,  -40,-20,0,0,0,0,-20,-40,  -50,-40,-30,-30,-30,-30,-40,-50 },
	{ -20,-10,-10,-10,-10,-10,-10,-20,  -10,5,0,0,0,0,5,-10,  -10,10,10,10,10,10,10,-10,  -10,0,10,10,10,10,0,-10,  -10,5,5,10,10,5,5,-10,  -10,0,5,10,10,5,0,-10,  -10,0,0,0,0,0,0,-10,  -20,-10,-10,-10,-10,-10,-10,-20 },
	{ 0,0,0,5,5,0,0,0,  -5,0,0,0,0,0,0,-5,  -5,0,0,0,0,0,0,-5,  -5,0,0,0,0,0,0,-5,  -5,0,0,0,0,0,0,-5,  -5,0,0,0,0,0,0,-5,  5,10,10,10,10,10,10,5,  0,0,0,0,0,0,0,0 },
	{ -20,-10,-10,-5,-5,-10,-10,-20,  -10,0,5,0,0,0,0,-10,  -10,5,5,5,5,5,0,-10,  0,0,5,5,5,5,0,-5,  -5,0,5,5,5,5,0,-5,  -10,0,5,5,5,5,0,-10,  -10,0,0,0,0,0,0,-10,  -20,-10,-10,-5,-5,-10,-10,-20 },
	{ 20,30,10,0,0,10,30,20,  20,20,0,0,0,0,20,20,  -10,-20,-20,-20,-20,-20,-20,-10,  -20,-30,-30,-40,-40,-30,-30,-20,  -30,-40,-40,-50,-50,-40,-40,-30,  -30,-40,-40,-50,-50,-40,-40,-30,  -30,-40,-40,-50,-50,-40,-40,-30,  -30,-40,-40,-50,-50,-40,-40,-30 },
};
static int eval(const Position *p) {                              /* from the side to move */
	int s = 0; for (int i = 0; i < 64; i++) { int v = p->sq[i]; if (!v) continue; int t = abs(v); if (v > 0) s += VAL[t] + PST[t][i]; else s -= VAL[t] + PST[t][(7 - R(i)) * 8 + F(i)]; }
	return p->side > 0 ? s : -s;
}
#define MATE 30000
static long g_nodes; static double g_deadline; static int g_abort;
static double now_s(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static int order_key(const Position *p, Move m) { int cap = abs(p->sq[m.to]); int k = cap ? 10 * VAL[cap] - VAL[abs(p->sq[m.from])] : 0; if (m.promo) k += VAL[m.promo]; return k; }
static int cmp_ctx_pos_dummy;
static int search(const Position *p, int depth, int alpha, int beta, int ply) {
	if ((++g_nodes & 2047) == 0 && g_deadline > 0 && now_s() > g_deadline) g_abort = 1;
	if (g_abort) return 0;
	Move m[256]; int n = pos_gen_legal(p, m);
	if (!n) return pos_in_check(p) ? -MATE + ply : 0;
	if (p->halfmove >= 100) return 0;
	if (depth <= 0) {                                             /* quiescence: captures only */
		int st = eval(p); if (st >= beta) return st; if (st > alpha) alpha = st;
		for (int i = 0; i < n; i++) { if (!p->sq[m[i].to] && !(abs(p->sq[m[i].from]) == 1 && m[i].to == p->ep)) continue; Position q = *p; pos_make(&q, m[i]); int sc = -search(&q, depth - 1 < -4 ? -4 : depth - 1, -beta, -alpha, ply + 1); if (depth < -3) sc = -eval(&q); if (sc >= beta) return sc; if (sc > alpha) alpha = sc; }
		return alpha;
	}
	int keys[256]; for (int i = 0; i < n; i++) keys[i] = order_key(p, m[i]);
	for (int i = 0; i < n; i++) { int b = i; for (int j = i + 1; j < n; j++) if (keys[j] > keys[b]) b = j; Move tm = m[i]; m[i] = m[b]; m[b] = tm; int tk = keys[i]; keys[i] = keys[b]; keys[b] = tk; }
	int best = -MATE - 1;
	for (int i = 0; i < n; i++) { Position q = *p; pos_make(&q, m[i]); int sc = -search(&q, depth - 1, -beta, -alpha, ply + 1); if (sc > best) best = sc; if (sc > alpha) alpha = sc; if (alpha >= beta) break; }
	return best;
}

Move engine_best(const Position *p, int depth, int *score, int *found) {
	Move m[256], none = {0, 0, 0}; int n = pos_gen_legal(p, m); if (found) *found = n > 0; if (!n) return none;
	int keys[256]; for (int i = 0; i < n; i++) keys[i] = order_key(p, m[i]) + (rand() & 7);
	int bi = 0, alpha = -MATE - 1;
	for (int i = 0; i < n; i++) { int b = i; for (int j = i + 1; j < n; j++) if (keys[j] > keys[b]) b = j; Move tm = m[i]; m[i] = m[b]; m[b] = tm; int tk = keys[i]; keys[i] = keys[b]; keys[b] = tk; }
	for (int i = 0; i < n; i++) { Position q = *p; pos_make(&q, m[i]); int sc = -search(&q, depth - 1, -MATE - 1, -alpha, 1); if (sc > alpha || i == 0) { alpha = sc; bi = i; } }
	if (score) *score = alpha; (void)cmp_ctx_pos_dummy; return m[bi];
}

void move_san(const Position *p, Move m, char *o, int cap) {
	char b[16]; int n = 0, v = p->sq[m.from], t = abs(v), isCap = p->sq[m.to] || (t == 1 && m.to == p->ep);
	if (t == 6 && abs(m.to - m.from) == 2) { snprintf(b, sizeof b, m.to > m.from ? "O-O" : "O-O-O"); n = (int)strlen(b); }
	else {
		if (t != 1) { b[n++] = "?PNBRQK"[t]; Move l[256]; int k = pos_gen_legal(p, l), amb = 0, sf = 0, sr = 0;
			for (int i = 0; i < k; i++) if ((l[i].from != m.from) && l[i].to == m.to && abs(p->sq[l[i].from]) == t) { amb = 1; if (F(l[i].from) == F(m.from)) sf = 1; if (R(l[i].from) == R(m.from)) sr = 1; }
			if (amb) { if (!sf) b[n++] = 'a' + F(m.from); else if (!sr) b[n++] = '1' + R(m.from); else { b[n++] = 'a' + F(m.from); b[n++] = '1' + R(m.from); } } }
		else if (isCap) b[n++] = 'a' + F(m.from);
		if (isCap) b[n++] = 'x'; b[n++] = 'a' + F(m.to); b[n++] = '1' + R(m.to);
		if (m.promo) { b[n++] = '='; b[n++] = "?PNBRQK"[m.promo]; }
	}
	b[n] = 0; Position q = *p; pos_make(&q, m); int st = pos_status(&q); if (st == 1) strcat(b, "#"); else if (pos_in_check(&q)) strcat(b, "+");
	snprintf(o, cap, "%s", b);
}

int move_parse(const Position *p, const char *s, Move *out) {
	Move l[256]; int k = pos_gen_legal(p, l);
	if (strlen(s) >= 4 && s[0] >= 'a' && s[0] <= 'h' && s[1] >= '1' && s[1] <= '8' && s[2] >= 'a' && s[2] <= 'h' && s[3] >= '1' && s[3] <= '8') {
		int fr = (s[1] - '1') * 8 + s[0] - 'a', to = (s[3] - '1') * 8 + s[2] - 'a', pr = 0; if (s[4]) { const char *c = strchr("pnbrqk", tolower((unsigned char)s[4])); if (c) pr = (int)(c - "pnbrqk") + 1; }
		for (int i = 0; i < k; i++) if (l[i].from == fr && l[i].to == to && (l[i].promo == pr || (!pr && l[i].promo == 5))) { *out = l[i]; return 1; }
		return 0;
	}
	char want[16], got[16], t[16]; size_t n = 0; for (const char *c = s; *c && n < 15; c++) if (*c != '+' && *c != '#' && *c != '!' && *c != '?') t[n++] = *c; t[n] = 0; snprintf(want, sizeof want, "%s", t);
	for (int i = 0; i < k; i++) { move_san(p, l[i], got, sizeof got); size_t g = strlen(got); if (g && (got[g-1] == '+' || got[g-1] == '#')) got[g-1] = 0; if (!strcmp(got, want)) { *out = l[i]; return 1; } }
	return 0;
}

/* Iterative deepening with a time limit (seconds, 0 = none): the result of the last finished depth. */
Move engine_best_timed(const Position *p, int maxdepth, double seconds, int *score, int *found) {
	Move best = {0, 0, 0}; int sc = 0, f = 0; g_abort = 0; g_nodes = 0; g_deadline = seconds > 0 ? now_s() + seconds : 0;
	for (int d = 1; d <= maxdepth; d++) {
		int s2, f2; Move m = engine_best(p, d, &s2, &f2); if (g_abort && d > 1) break;
		best = m; sc = s2; f = f2; if (!f2 || s2 > MATE - 100 || s2 < -MATE + 100) break;
	}
	g_deadline = 0; g_abort = 0; if (score) *score = sc; if (found) *found = f; return best;
}
