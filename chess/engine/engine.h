/* Chess rules and a small search, written for pearOS (BSD-2-Clause).  Plain C, no dependencies, so it can be tested anywhere (test/perft.c).
 * Pieces: 1 pawn 2 knight 3 bishop 4 rook 5 queen 6 king, positive white, negative black.  Squares 0..63, a1 = 0, h1 = 7, a8 = 56. */
#ifndef PEAR_CHESS_ENGINE_H
#define PEAR_CHESS_ENGINE_H
typedef struct { signed char from, to, promo; } Move;            /* promo: 0 or 2..5 (piece type) */
typedef struct {
	signed char sq[64];
	signed char side;                                              /* 1 white to move, -1 black */
	unsigned char castle;                                          /* 1 white short, 2 white long, 4 black short, 8 black long */
	signed char ep;                                                /* en passant target square or -1 */
	int halfmove, fullmove;
} Position;
void pos_start(Position *p);
int  pos_from_fen(Position *p, const char *fen);                 /* 0 ok */
void pos_to_fen(const Position *p, char *out, int cap);
int  pos_gen_legal(const Position *p, Move *out);                /* number of legal moves */
void pos_make(Position *p, Move m);                              /* assumes m is legal */
int  pos_in_check(const Position *p);                            /* side to move */
int  pos_attacked(const Position *p, int sq, int by);            /* is sq attacked by side `by` */
/* 0 playing, 1 checkmate (side to move lost), 2 stalemate, 3 fifty-move rule, 4 insufficient material */
int  pos_status(const Position *p);
Move engine_best(const Position *p, int depth, int *score_cp, int *found);   /* alpha-beta, material + piece-square tables */
Move engine_best_timed(const Position *p, int maxdepth, double seconds, int *score_cp, int *found);
long engine_perft(const Position *p, int depth);
void move_san(const Position *p, Move m, char *out, int cap);    /* algebraic notation, e.g. Nf3, exd5, O-O, e8=Q+ */
int  move_parse(const Position *p, const char *san_or_coord, Move *m);  /* "e2e4", "e7e8q" or SAN; 1 ok */
#endif
