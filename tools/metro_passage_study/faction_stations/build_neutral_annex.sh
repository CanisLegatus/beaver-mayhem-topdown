#!/usr/bin/env bash
# Existing V6 path remains unchanged; optional additive annex makes two openings in the east concourse wall only.
set -euo pipefail
cd "$(dirname "$0")"; ROOT="$(cd .. && pwd)"; export RUIN_STAGE="${RUIN_STAGE:-$(mktemp -d)}" METRO_LOD="${METRO_LOD:-near}"
export SCULTA="${SCULTA:-$ROOT/node_modules/.bin/sculta}" HULLYEAH="${HULLYEAH:-$ROOT/node_modules/.bin/hullyeah}"
export RUIN_OUT="${RUIN_OUT:-$RUIN_STAGE/$METRO_LOD}" ; mkdir -p "$RUIN_OUT"
if [ -z "${APPROVED_NEUTRAL:-}" ]; then
 APPROVED_NEUTRAL="$RUIN_STAGE/v6/$METRO_LOD"; RUIN_STAGE="$RUIN_STAGE/v6" RUIN_OUT="$APPROVED_NEUTRAL" bash ../neutral_ruins/build.sh
fi
for k in shaft platform bridge interchange city passagedress; do cp "$APPROVED_NEUTRAL/$k.glb" "$RUIN_OUT/$k.glb"; done
if [ "${PACK_ONLY:-0}" != 1 ]; then
 RUIN_ONLY_ENTRY=1 RUIN_ANNEX=1 python3 ../neutral_ruins/author_ruins.py
 python3 neutral_annex.py
 python3 gallery_joint.py neutral
fi
python3 - <<'PY'
from pathlib import Path
import sys;sys.path.insert(0,str(Path('../neutral_ruins').resolve()));import finish as f
for key in ('concourse','galleryjoint','facilities','leafpublic','leafcubicle','leafjanitor'):
 f.model('entry' if key=='concourse' else key,(f.S/(key+'_batches.txt')).read_text().splitlines())
PY
python3 views.py neutral "$RUIN_STAGE/views.json"
