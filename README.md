# Chess Eval Hackathon

Write the strongest chess **evaluation function** in plain C. Everyone gets the same
frozen search (alpha-beta, quiescence, transposition table, null move, LMR), so the
only difference between engines is your `eval.c`.

Rules in Hebrew: [RULES_HE.md](RULES_HE.md)

## Quickstart

Needs Linux, WSL or a lab machine with `git make gcc g++`.

```bash
git clone <this repo> && cd eval-hackathon
./setup.sh                          # builds fastchess + all engines (~1 min)

cp -r teams/baseline teams/alice    # your team folder; edit teams/alice/eval.c
make                                # builds bin/teams/alice

./bin/teams/alice check             # MUST print "OK": symmetry, range, consistency
./bin/teams/alice eval "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
make debug TEAM=alice               # AddressSanitizer/UBSan build: finds bad array access

./match.sh alice                    # 100 games vs baseline (2s+0.02s per game)
./match.sh alice bob 20             # 40 games vs another team
./tournament.sh 20                  # round-robin of every team in teams/
```

`./match.sh` and `./tournament.sh` show a live standings chart that updates after every game (good on a
projector), then fastchess's Elo table with error bars. With 100 games the error is about ±60 Elo, so don't
trust small differences. Games are saved as `.pgn` files and the full output as `.log` files. Use `LIVE=0` for
plain output.

### Writing an eval

```c
#include "eval.h"
int evaluate(const Position *pos);   // centipawns, POSITIVE = GOOD FOR WHITE
```

- `pos->board[sq]`: `0` empty, `+1..+6` White P N B R Q K, `-1..-6` Black. Squares: a1=0, h1=7, a8=56.
- `pos->pieces[color][type]` are bitboards (`[color][0]` = all pieces of that color), plus `pos->occupied`, `pos->king[color]` and `pos->side`.
- Helpers are in [eval.h](eval.h); see the [helper reference](#helper-reference) below.
- A pawn should be worth about 100. Keep scores within ±20000.
- The engine handles the side to move and checkmate/stalemate. You only score the position.
- `check` fails if your eval isn't symmetric: mirroring the board and swapping colors must negate the score.

### Helper reference

A **bitboard** is a `uint64_t` with one bit per square: bit `sq` is set if the square is in the set.
Squares are `0..63`: a1=0, b1=1, ..., h1=7, a2=8, ..., h8=63. Colors are `WHITE`/`BLACK`; piece types are
`PAWN KNIGHT BISHOP ROOK QUEEN KING` (1..6).

**Position fields**

| Field | Meaning |
|---|---|
| `board[sq]` | Piece on `sq`: `0` empty, `+type` White, `-type` Black |
| `pieces[color][type]` | Bitboard of that color's pieces of that type; `pieces[color][0]` = all of that color's pieces |
| `occupied` | Bitboard of every piece on the board |
| `king[color]` | King square |
| `side` | Side to move (`WHITE` or `BLACK`) |

**Squares and bitboards** (fast)

| Helper | Returns |
|---|---|
| `file_of(sq)` | File `0..7` (a..h) |
| `rank_of(sq)` | Rank `0..7` (1..8) |
| `flip(sq)` | The same square seen from the other side: e1 ↔ e8, c2 ↔ c7. Use it to write tables once, from White's side |
| `distance(a, b)` | King moves from `a` to `b`: 0..7. `distance(a1, h8) = 7` |
| `bit(sq)` | A bitboard with only `sq` set |
| `popcount(bb)` | Number of squares in `bb` |
| `pop_square(&bb)` | Lowest square in `bb`, and removes it from `bb`. `bb` must not be 0. Loop with `while (bb) { int sq = pop_square(&bb); ... }` |

**Always copy a bitboard before popping it.** `pop_square` empties the bitboard you give it, so never pass a field
of `pos`. Copy it into a local variable first:

```c
uint64_t pawns = pos->pieces[us][PAWN];   /* copy */
while (pawns) {
    int sq = pop_square(&pawns);          /* empties the copy, not the position */
    ...
}
```

Passing `&pos->pieces[...]` directly is a compile error here (`-Werror=discarded-qualifiers`), because the
position would be wiped for the rest of your eval.

**Counting** (fast)

| Helper | Returns |
|---|---|
| `king_square(pos, color)` | Same as `pos->king[color]` |
| `piece_count(pos, color, type)` | How many pieces of that type the color has |
| `pawns_on_file(pos, file, color)` | How many of the color's pawns are on file `0..7` |

**Attacks** (correct but **slow on purpose**; faster versions in your `eval.c` are allowed)

| Helper | Returns |
|---|---|
| `attacks_from(pos, sq)` | Bitboard of squares the piece on `sq` attacks. Sliding pieces stop at the first piece in each direction, and that square is included whatever its color. Pawns: only their two diagonal captures, not pushes. Empty square: `0` |
| `mobility(pos, sq)` | Number of squares in `attacks_from(pos, sq)` not occupied by the piece's own side (empty squares + enemy pieces) |
| `attackers(pos, sq, color)` | Bitboard of `color`'s pieces that attack `sq`. It calls `attacks_from` for every piece of that color, so it's the slowest helper |
| `step_attack(sq, df, dr)` | Bitboard with the square `df` files and `dr` ranks away, or `0` if that's off the board |
| `ray_attack(pos, sq, df, dr)` | Bitboard of squares from `sq` in direction (`df`, `dr`), up to and including the first piece |

### Tips

**Score the long term. The search handles the next few moves.** At the end of every line, the engine runs a
quiescence search: it plays out all captures and recaptures (and escapes from check) before it uses your score.
Threats that take a quiet move first are found by the main search, up to its depth. So don't add "a knight can be
won" bonuses. The material count already gets the 300 once the capture is played, and a bonus counts it twice.
Only add terms that will still matter ~10 moves from now, after the current captures and tactics are over.

**Write one function for one side.** Put everything about a single side in `evaluate_side(pos, side)`,
written as "us" and "them". Use `flip(sq)` for Black squares, so tables and ranks are always seen from White's
side. `evaluate()` then holds only the global terms that belong to neither side. Example with one term of each kind:

```c
#include "eval.h"

static const int VALUE[7] = {0, 100, 300, 300, 500, 900, 0};  /* by type: -, P, N, B, R, Q, K */

/* Extra value for a pawn on each rank, counted from its own side (rank 1 = start, rank 6 = about to promote). */
static const int ADVANCE[8] = {0, 0, 5, 10, 20, 35, 60, 0};

/* Knights, bishops, rooks and queens left on the board, both sides (14 at the start). */
static int pieces_left(const Position *pos) {
    int pawns = popcount(pos->pieces[WHITE][PAWN] | pos->pieces[BLACK][PAWN]);  /* popcount: number of set bits */
    return popcount(pos->occupied) - pawns - 2;                                   /* - 2 kings */
}

/* PER-SIDE TERMS: everything here is from `us`'s point of view. */
static int evaluate_side(const Position *pos, int us) {
    int score = 0;
    int left = pieces_left(pos);
    if (left > 14) left = 14;                     /* promotions can push it above 14 */

    uint64_t mine = pos->pieces[us][0];           /* bitboard of all our pieces */
    while (mine) {
        int sq = pop_square(&mine);               /* take the next square out of the bitboard */
        int type = pos->board[sq] < 0 ? -pos->board[sq] : pos->board[sq];  /* PAWN..KING, ignore color */
        score += VALUE[type];

        if (type == PAWN) {
            int rel = us == WHITE ? sq : flip(sq);  /* flip: mirror a Black square to White's side */
            int rank = rank_of(rel);                /* rank_of: 0..7, counted from our back rank */
            /* Advanced pawns matter more as pieces come off: x1 with all 14 pieces, x2 with none. */
            score += ADVANCE[rank] * (28 - left) / 14;
        }
    }
    return score;
}

/* GLOBAL TERMS: things about the whole position, not one side. */
int evaluate(const Position *pos) {
    int score = evaluate_side(pos, WHITE) - evaluate_side(pos, BLACK);

    /* No pawns for the side ahead, and ahead by less than a rook: usually a draw (e.g. rook vs bishop). */
    int stronger = score > 0 ? WHITE : BLACK;
    int lead = score > 0 ? score : -score;
    if (pos->pieces[stronger][PAWN] == 0 && lead < VALUE[ROOK])
        score /= 4;                               /* shrink toward 0; C division rounds toward 0, so it stays symmetric */

    return score;
}
```

This example eval (material, plus one per-side term and one global term) beats the material-only baseline by
about +300 Elo. It shows the structure; it is not a strong eval.

You write each term once, and your eval is symmetric by construction, so `check` passes. Mirror with `flip()`
(`sq ^ 56`), not `sq ^ 63`: `check` mirrors the board top to bottom, not by rotating it.

### Speed challenge

```bash
cp -r optimize/reference optimize/alice     # edit optimize/alice/eval.c
make DIR=optimize
./bin/optimize/alice bench                  # prints ns/eval and checksum
```

Your checksum must match the reference exactly: `f45cc9e758c547fa`. The lowest ns/eval wins.

## Rules

**Goal:** the strongest `evaluate()` in C. The search is identical for everyone.

**Submitting**
- Teams of 2. Each team submits exactly one file: `teams/<team>/eval.c`.
- Do not change `engine.cpp`, `eval.h`, the Makefile or the compiler flags.
- Your eval must pass `check`. Positive = good for White, pawn ≈ 100.

**Not allowed**
- AI of any kind, for ideas, code or debugging. Turn off Copilot and AI autocomplete.
- Chess *programming* sources: chess programming wiki, tutorials, other engines' code, ready-made piece values or tables.
- Neural networks and automated weight tuning. Choose and adjust numbers by hand.
- Searching moves inside the eval.
- Extra threads or processes. The engine must run as **one single-threaded process**: no `fork`, `pthread`,
  OpenMP or `system()`. The harness runs several games at once, one core per game, so extra threads would
  steal time from other games and make results unfair.
  **This is enforced by a seccomp sandbox:** the engine blocks threads, new processes, `exec`, opening files
  and network access. A forbidden call stops the engine with `SANDBOX: forbidden system call #N` or
  `Bad system call`, and in a match that loses the game. `make debug` runs without the sandbox, because
  the sanitizers need threads and files, so always test with the normal build too.
- Asking a chess engine to score positions. Engines may be opponents, not advisers.

**Allowed**
- Every helper in `eval.h`, and faster versions of them written in your `eval.c`.
- C documentation, your own chess knowledge, books and sites about *playing* chess.
- Debuggers, sanitizers, prints, and help from organizers or other teams.
- Test games against the baseline and other teams.
- Precomputed tables, bitboards, SIMD, and caches (for example a pawn hash) up to 16 MB in total.

**Tournament**
- Full round-robin, 200 games per pair (`./tournament.sh 100`), all on one machine.
- Time control: 2 s per game + 0.02 s per move. A slow eval is allowed, but it costs search depth.
- Every opening is played twice with colors swapped.
- A crash or time loss loses the game. If your file doesn't compile, your last working version plays.
- No code changes after the deadline.

**Prizes**
- 🏆 **Strongest eval:** first place in the tournament.
- ⚡ **Fastest code:** speed up `optimize/reference` with an identical checksum. Lowest ns/eval wins. No caching of whole-position results.
- 💡 **Most original idea:** participant vote. You can't vote for your own team.

**Explain your code:** each team explains its eval in 2 minutes at the end. A term the team can't explain is removed and its games are replayed.

When in doubt, ask an organizer *before* using something.

## Suggested schedule

| Time      | What                                                     |
|-----------|----------------------------------------------------------|
| 30 min    | Rules, `./setup.sh`, everyone's `check` passes           |
| 3-4 hours | Coding; organizer runs `./tournament.sh 20` every hour   |
| 15 min    | Code freeze, run `check` on every submission             |
| 30-60 min | `./tournament.sh 100`, watch the best games, 2-min talks |

## Operator instructions

The operator runs the event machine. Ideally that's someone who isn't competing.

**Before the event**
1. Pick one machine for all official matches: Linux or WSL, as many physical cores as possible, nothing else running.
2. `./setup.sh && ./selftest.sh`. Every step should pass.
3. Run a full test: `cp -r teams/baseline teams/copy && ./tournament.sh 100`. Expect ~50% each, and no
   `time forfeit` or `illegal move` in `games.pgn`. Then `rm -rf teams/copy`.
4. Freeze the kit: tag it (`git tag event-v1 && git push --tags`) and give everyone access at the same moment.

**During the event**
- Collect each team's `eval.c` (USB, email or a pull request) into `teams/<team>/eval.c`. Use short
  lowercase team names without spaces.
- Every hour, run `./tournament.sh 20` (up to ~9 min for 6 teams) and show the table on a projector.
- Keep the last working file of every team: `cp teams/<team>/eval.c teams/<team>/eval.c.ok`. If a new
  file fails to compile or fails `check`, restore the `.ok` copy.

**Code freeze**
1. Copy all final files in, then `make`. Fix nothing yourself; a failing team plays its `.ok` version.
2. For every team, run `./bin/teams/<team> check`. A team that fails plays its last version that passed.
3. Check memory: `printf 'position startpos\ngo movetime 1000\n' | /usr/bin/time -f "%M KB" ./bin/teams/<team>`.
   Baseline is ~21 MB, so anything above ~37 MB breaks the 16 MB cache rule.
4. Skim each `eval.c` for banned things: calls into the search or movegen, `#include` of other files,
   threads or extra processes (`fork`, `pthread`, `system`), file or network access. The sandbox blocks these
   anyway, but a team that relies on them would only find out when its games crash.
5. Commit the submissions (`git add teams && git commit -m "Final submissions"`) so the results can be reproduced.

**Final**
- `CONC=<physical cores - 1> ./tournament.sh 100`. That's 200 games per pair. It takes ~20 min for 4 teams,
  ~45 min for 6 and ~1.5 h for 8. Don't use the machine while it runs.
- Rank by Elo in the final table. If two teams' error bars overlap heavily, call it a tie or play
  `./match.sh a b 200` between them.
- Open `games.pgn` in any PGN viewer (for example lichess.org/paste) to show the best games.

**Speed challenge**
- Copy each entry to `optimize/<team>/eval.c`, then `make DIR=optimize`.
- Run `./bin/optimize/<team> bench` 3 times per entry and take the best ns/eval.
  The checksum must be `f45cc9e758c547fa`.
- Read the code. Caching whole-position results is banned, because the benchmark repeats positions.

**Original-idea prize:** after the 2-minute talks, hold an anonymous vote. To check that an idea really
gains Elo, copy the team's eval without that term to `teams/<team>_no_idea/` and run
`./match.sh <team> <team>_no_idea 100`, then delete that folder.

## Repo layout

```
engine.cpp               frozen search + UCI + check/bench/eval tools
eval.h                   Position struct + helpers (frozen)
chess.hpp                move generation (Disservin/chess-library, MIT)
book.epd                 20k balanced openings (sample of Stockfish popularpos_lichess_v3)
teams/baseline/eval.c    material-only baseline
optimize/reference/eval.c  speed-challenge reference
setup.sh match.sh tournament.sh selftest.sh
```
