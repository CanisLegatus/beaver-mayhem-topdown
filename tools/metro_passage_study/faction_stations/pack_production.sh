#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"; T="$ROOT/tools/metro_passage_study/faction_stations"; style=${1:?}
export RUIN_STAGE="$ROOT/extra_stage/$style" SCULTA="$T/../node_modules/.bin/sculta" HULLYEAH="$T/../node_modules/.bin/hullyeah" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
orig="$ROOT/source_stage/$style"; [[ $style != neutral ]] || orig="$ROOT/source_stage/neutral3"
# Original reviewed assets carry immutable source. Only platform, entry and new direct/transfer sections are repacked.
mkdir -p "$ROOT/candidate/$style"; cp -r "$orig/near" "$orig/far" "$orig/views.json" "$ROOT/candidate/$style/"
export ORIGINAL_STAGE="$orig" STYLE="$style"
for tier in near far;do
 export METRO_LOD=$tier RUIN_OUT="$ROOT/candidate/$style/$tier"
 if [[ $style != neutral ]];then
   python3 "$T/pack_faction.py" "$style"
   # Pack both the preserved original platform parts and amended envelope into a single material batch.
   python3 - "$T" "$style" <<'PY'
import sys,os,runpy
from pathlib import Path
T=Path(sys.argv[1]);sys.argv=[str(T/'pack_faction.py'),sys.argv[2]];os.environ['PACK_KEY']='__none__';sys.path.insert(0,str(T));g=runpy.run_path(str(T/'pack_faction.py'));f=g['f'];S=f.S
f.hull.PROTECT+=('structural_deck','walking_plank','side_gallery','direct_','vault_','coffered_ceiling','city_return')
f.model('platform',[(x) for k in ('platform','platform_replacement') for x in (S/(k+'_batches.txt')).read_text().splitlines()],False,g['rem'])
PY
 else
   python3 - "$T" <<'PY'
import sys,os,importlib.util
from pathlib import Path
P=Path(sys.argv[1]).parent/'neutral_ruins'/'finish.py';sp=importlib.util.spec_from_file_location('neutralpack',P);f=importlib.util.module_from_spec(sp);sp.loader.exec_module(f)
f.hull.PROTECT+=('structural_deck','walking_plank','side_gallery','direct_','vault_','coffered_ceiling','city_return')
r={'neutral_body':'concrete','neutral_face':'tile','neutral_dark':'iron','neutral_accent':'paint','neutral_brass':'metal','neutral_glow':'light','neutral_iron':'iron'}
for src in sorted(f.S.glob('*_batches.txt')):
 k=src.stem.removesuffix('_batches').removeprefix('neutral_')
 if k in ('platform','platform_replacement'):continue
 f.model(k,src.read_text().splitlines(),False,r if k=='interchange_west' else None)
f.model('platform',[x for k in ('platform','platform_replacement') for x in (f.S/(k+'_batches.txt')).read_text().splitlines()])
PY
 fi
 # `platform_replacement` is now part of platform; remove isolated duplicate from deployment.
 if test -f "$RUIN_OUT/platform_replacement.glb"; then mv "$RUIN_OUT/platform_replacement.glb" "$ROOT/extra_stage/$style/platform_replacement-$tier.glb";fi
done
python3 "$T/shared_pbr.py" --source "$ROOT/candidate/$style" --out "$ROOT/packed/$style" 
python3 "$T/test_shared_pbr.py" --verify "$ROOT/candidate/$style" "$ROOT/packed/$style"
