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

`./match.sh` and `./tournament.sh` print an Elo table with error bars. With 100 games the
error is about ±60 Elo, so don't trust small differences. Games are saved as `.pgn` files.

### Writing an eval

```c
#include "eval.h"
int evaluate(const Position *pos);   // centipawns, POSITIVE = GOOD FOR WHITE
```

- `pos->board[sq]`: `0` empty, `+1..+6` White P N B R Q K, `-1..-6` Black. Squares: a1=0, h1=7, a8=56.
- `pos->pieces[color][type]` are bitboards (`[color][0]` = all pieces of that color), plus `pos->occupied`, `pos->king[color]` and `pos->side`.
- Helpers in [eval.h](eval.h): `file_of`, `rank_of`, `flip`, `distance`, `popcount`, `pop_square`,
  `piece_count`, `pawns_on_file`, `king_square`, `attacks_from`, `mobility`, `attackers`.
  The attack helpers are correct but slow on purpose. Writing faster ones is allowed.
- A pawn should be worth about 100. Keep scores within ±20000.
- The engine handles the side to move and checkmate/stalemate. You only score the position.
- `check` fails if your eval isn't symmetric: mirroring the board and swapping colors must negate the score.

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

## For organizers

- **Before the event**, run `./selftest.sh` (check, mate-in-one, timed move, sanitizer build, bench).
  Then do a full test: `cp -r teams/baseline teams/copy && ./tournament.sh 100`.
  Expect about 50% for each engine and no time losses. Delete `teams/copy` afterwards.
- **Final:** run it on one quiet machine. Close other programs and keep concurrency at or below the number of
  physical cores. The default is half the threads; override it with `CONC=6 ./tournament.sh 100`.
- Approximate final runtime with 200 games per pair at concurrency 7: 4 teams ≈ 20 min, 6 ≈ 45 min, 8 ≈ 1.5 h.
- Since organizers compete too, have a non-participant run the final and settle disputes.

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
