#!/usr/bin/env bash
# Organizer sanity test: ./selftest.sh   (run after setup.sh, before the event)
set -euo pipefail
cd "$(dirname "$0")"
make >/dev/null
echo "1) Eval check (symmetry, range, consistency):"
./bin/teams/baseline check
echo "2) Mate in one (expect bestmove a1a8):"
out=$(printf 'position fen 6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1\ngo depth 4\n' | ./bin/teams/baseline | tail -1)
echo "   $out"; [ "$out" = "bestmove a1a8" ]
echo "3) Timed move (expect a bestmove within ~0.1 s):"
printf 'position startpos moves e2e4\ngo wtime 2000 btime 2000 winc 20 binc 20\n' | ./bin/teams/baseline | tail -1
echo "4) Sanitizer build:"
make debug TEAM=baseline 2>&1 | tail -1
echo "5) Speed-challenge reference:"
make DIR=optimize >/dev/null && ./bin/optimize/reference bench
echo "All good. For a full test: cp -r teams/baseline teams/copy && ./tournament.sh 100  (expect ~50%, no time losses)"
