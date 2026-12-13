#!/usr/bin/env bash
# Hele pijplijn voor één held: sculpt -> bake -> paint -> assemble -> in-game render -> assets/models/sculpted
set -euo pipefail
HERO=${1:-solar_striker}
WORK=${2:-/tmp/hero}
PY=${PY:-/tmp/bpyenv/bin/python}
cd "$(dirname "$0")"
REPO=$(cd ../.. && pwd)
NAME=$($PY -c "import sys; sys.path.insert(0, '.'); import $HERO as h; print(h.NAME)")

$PY sculpt.py 0.004 "$WORK/sculpt" "$HERO"
$PY bake.py "$WORK/sculpt" "$WORK/bake" "$HERO"
$PY paint.py "$WORK/bake" "$WORK/tex" "$HERO"
RENDER_SIZE=${RENDER_SIZE:-1400} RENDER_SAMPLES=${RENDER_SAMPLES:-96} $PY assemble.py "$WORK/bake" "$WORK/tex" "$WORK/out" "$HERO"
$PY render_ingame.py "$WORK/out/$NAME.blend" "$WORK/out/ingame.png" "$HERO"

DEST="$REPO/assets/models/sculpted"
mkdir -p "$DEST/$NAME/textures"
cp "$WORK/out/$NAME.fbx" "$DEST/$NAME.fbx"
cp "$WORK"/tex/*.png "$DEST/$NAME/textures/"
for f in sheet face pose_test ingame ingame_zoom3x; do
  cp "$WORK/out/$f.png" "$DEST/$NAME/$f.png"
done
echo "klaar: $DEST/$NAME.fbx"
