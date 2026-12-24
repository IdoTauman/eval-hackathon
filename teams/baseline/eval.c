#include "eval.h"

/* Material-only baseline. Copy this folder to teams/<yourteam>/ and edit. */
static const int VALUE[7] = {0, 100, 300, 300, 500, 900, 0};

int evaluate(const Position *pos) {
    int score = 0;
    for (int sq = 0; sq < 64; sq++) {
        int piece = pos->board[sq];
        if (piece > 0) score += VALUE[piece];
        if (piece < 0) score -= VALUE[-piece];
    }
    return score;
}
