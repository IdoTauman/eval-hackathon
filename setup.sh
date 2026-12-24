#!/usr/bin/env bash
# One-time setup. Needs: git, make, gcc, g++
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -x fastchess/fastchess ]; then
  [ -d fastchess ] || git clone --depth 1 https://github.com/Disservin/fastchess.git
  make -C fastchess -j"$(nproc)"
fi
make
echo "Setup done. Try: ./bin/teams/baseline check"
