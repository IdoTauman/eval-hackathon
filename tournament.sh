#!/usr/bin/env bash
# Round-robin between every team in teams/.
# ./tournament.sh [rounds] [time control]   (2 games per round per pair)
# Final: ./tournament.sh 100   -> 200 games per pair
set -euo pipefail
cd "$(dirname "$0")"
ROUNDS=${1:-20}
TC=${2:-2+0.02}
THREADS=$(nproc)
CONC=${CONC:-$(( THREADS > 2 ? THREADS / 2 : 1 ))}

# Live standings chart (LIVE=0 for plain fastchess output). Raw output goes to $2.
show() {
  if [ "${LIVE:-1}" != 0 ] && command -v python3 >/dev/null && [ -t 1 ]; then
    python3 live.py "$1" "$2"
  else
    tee "$2"
  fi
}

make -k all || echo "WARNING: a team failed to compile; using its last build"

ENGINES=()
for src in teams/*/eval.c; do        # only teams that still have a folder
  name=$(basename "$(dirname "$src")")
  if [ -x "bin/teams/$name" ]; then
    ENGINES+=(-engine "cmd=./bin/teams/$name" "name=$name")
  else
    echo "WARNING: $name has never compiled; skipping it"
  fi
done
N=$(( ${#ENGINES[@]} / 3 ))
[ "$N" -ge 2 ] || { echo "Need at least 2 teams in teams/ (found $N)"; exit 1; }
TOTAL=$(( N * (N - 1) / 2 * ROUNDS * 2 ))

./fastchess/fastchess "${ENGINES[@]}" \
  -each tc="$TC" timemargin=50 \
  -openings file=book.epd format=epd order=random \
  -rounds "$ROUNDS" -games 2 -repeat -recover \
  -concurrency "$CONC" -pgnout file=games.pgn | show "$TOTAL" tournament.log
