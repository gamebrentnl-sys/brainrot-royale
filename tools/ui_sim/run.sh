#!/bin/sh
# Tekent het homescherm uit de echte Luau-code, zonder Roblox Studio.
# Gebruik: tools/ui_sim/run.sh <scenario: mix|empty|full> <schermhoogte bij 540 breed, bv. 960>
# Nodig: luau (github.com/luau-lang/luau, zet LUAU=pad), python3 met Pillow + numpy, node met playwright.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${UI_SIM_OUT:-/tmp/ui_sim}"
export UI_SIM_OUT="$OUT"
python3 "$HERE/bundle.py" "$1" "$2"
"${LUAU:-luau}" "$OUT/bundle_$1.luau" > "$OUT/tree_$1.json"
python3 "$HERE/render.py" "$1"
node "$HERE/shot.js" "$OUT/sim_$1.html" "$OUT/sim_$1.png" "$2"
echo "$OUT/sim_$1.png"
