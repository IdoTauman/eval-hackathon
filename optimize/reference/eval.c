#include "eval.h"

/* SPEED CHALLENGE: make this faster WITHOUT changing any result.
   Copy this folder to optimize/<yourteam>/ and edit. */
static const int VALUE[7] = {0, 100, 300, 300, 500, 900, 0};

int evaluate(const Position *pos) {
    int score = 0;
    for (int sq = 0; sq < 64; sq++) {
        int piece = pos->board[sq];
        if (piece == EMPTY) continue;
        int color = piece > 0 ? WHITE : BLACK;
        int type = piece > 0 ? piece : -piece;
        int s = VALUE[type] + 3 * mobility(pos, sq);
        s += 5 * popcount(attackers(pos, sq, color));
        s -= 7 * popcount(attackers(pos, sq, !color));
        score += color == WHITE ? s : -s;
    }
    return score;
}
