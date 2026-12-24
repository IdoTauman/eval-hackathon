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

make -k all || echo "WARNING: a team failed to compile; using its last build"

ENGINES=()
for bin in bin/teams/*; do
  ENGINES+=(-engine "cmd=./$bin" "name=$(basename "$bin")")
done

./fastchess/fastchess "${ENGINES[@]}" \
  -each tc="$TC" timemargin=50 \
  -openings file=book.epd format=epd order=random \
  -rounds "$ROUNDS" -games 2 -repeat -recover \
  -concurrency "$CONC" -pgnout file=games.pgn
