#!/usr/bin/env bash
# Quick head-to-head: ./match.sh <team> [opponent=baseline] [rounds=50] [tc=2+0.02]
set -euo pipefail
cd "$(dirname "$0")"
A=${1:?usage: ./match.sh <team> [opponent] [rounds] [tc]}
B=${2:-baseline}
ROUNDS=${3:-50}
TC=${4:-2+0.02}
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

make "bin/teams/$A" "bin/teams/$B"
./fastchess/fastchess \
  -engine cmd="./bin/teams/$A" name="$A" -engine cmd="./bin/teams/$B" name="$B" \
  -each tc="$TC" timemargin=50 \
  -openings file=book.epd format=epd order=random \
  -rounds "$ROUNDS" -games 2 -repeat -recover \
  -concurrency "$CONC" -pgnout file="match_${A}_vs_${B}.pgn" | show $(( ROUNDS * 2 )) "match_${A}_vs_${B}.log"
