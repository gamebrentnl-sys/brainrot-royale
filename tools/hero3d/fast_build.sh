#!/usr/bin/env bash
# Snelle preview-build: ~5-8 min i.p.v. 30 min
# Lagere resolutie, minder tris, minder render-samples
set -euo pipefail
HERO=${1:-solar_striker}
WORK=${2:-/tmp/hero_fast}
PY=${PY:-/tmp/bpyenv/bin/python}
cd "$(dirname "$0")"
REPO=$(cd ../.. && pwd)
NAME=$($PY -c "import sys; sys.path.insert(0, '.'); import $HERO as h; print(h.NAME)")

$PY sculpt.py 0.007 "$WORK/sculpt" "$HERO"
BAKE_RES=512 $PY bake.py "$WORK/sculpt" "$WORK/bake" "$HERO"
PAINT_RES=512 $PY paint.py "$WORK/bake" "$WORK/tex" "$HERO"
RENDER_SIZE=900 RENDER_SAMPLES=32 $PY assemble.py "$WORK/bake" "$WORK/tex" "$WORK/out" "$HERO"
$PY render_ingame.py "$WORK/out/$NAME.blend" "$WORK/out/ingame.png" "$HERO"

DEST="$REPO/assets/models/sculpted"
mkdir -p "$DEST/$NAME/textures"
cp "$WORK/out/$NAME.fbx" "$DEST/${NAME}_fast.fbx"
cp "$WORK"/tex/*.png "$DEST/$NAME/textures/"
for f in sheet face pose_test ingame ingame_zoom3x; do
  [ -f "$WORK/out/$f.png" ] && cp "$WORK/out/$f.png" "$DEST/$NAME/${f}_fast.png"
done
echo "klaar (snel): $DEST/${NAME}_fast.fbx"
