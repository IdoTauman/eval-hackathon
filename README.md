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

### Tips

**Score the long term. The search handles the next few moves.** At the end of every line, the engine runs a
quiescence search: it plays out all captures and recaptures (and escapes from check) before it uses your score.
Threats that take a quiet move first are found by the main search, up to its depth. So don't add "a knight can be
won" bonuses. The material count already gets the 300 once the capture is played, and a bonus counts it twice.
Only add terms that will still matter ~10 moves from now, after the current captures and tactics are over.

**Write one function for one side.** Put everything about a single side in `evaluate_side(pos, side)`,
written as "us" and "them". Use `flip(sq)` for Black squares, so tables and ranks are always seen from White's
side. `evaluate()` then holds only the global terms that belong to neither side:

```c
static int evaluate_side(const Position *pos, int us) {
    int them = !us, score = 0;
    uint64_t mine = pos->pieces[us][0];
    while (mine) {
        int sq = pop_square(&mine);
        int rel = us == WHITE ? sq : flip(sq);   /* square as if `us` were White */
        /* ... terms using rel, rank_of(rel), pos->pieces[them][...] ... */
    }
    return score;
}

int evaluate(const Position *pos) {
    int score = evaluate_side(pos, WHITE) - evaluate_side(pos, BLACK);
    /* ... global terms only ... */
    return score;
}
```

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
   threads, file or network access.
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
