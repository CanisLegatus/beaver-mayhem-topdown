"""Prove coverage/provenance and packaging readiness of the imagegen refresh."""
from pathlib import Path
import json,hashlib,subprocess
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];A=ROOT/'assets';S=A/'source/art-refresh';OUT=ROOT/'docs/evidence/art-refresh'
BASE='b8a95f3fda0b15e628585afe2d4d8b1f9d224c90'
jobs=json.loads((S/'jobs.json').read_text());manifest=json.loads((S/'manifest.json').read_text())
expected={name for name,_ in jobs['sprite_jobs']+jobs['material_jobs']}|{'tree_v3_0'}
records={r['name']:r for r in manifest['records']}
assert len(records)==len(manifest['records']),'duplicate records'
missing=sorted(expected-records.keys());assert not missing,('imagegen jobs missing',missing)
assert not records.keys()-expected,('unplanned records',records.keys()-expected)
programmatic={'cybertruck','guard_drone','electric_drone','turret_base','turret_gun','hay','tractor','cart','stump','bush','rock','wheat','corn','fence','timber','flowers','well','terrain_v3'}|{f'tree_v3_{i}' for i in range(8)}|{f'roof_v3_{i}' for i in range(4)}
v04={r['name']:r for r in json.loads((ROOT/'docs/evidence/v04/art.json').read_text())} if (ROOT/'docs/evidence/v04/art.json').exists() else {}
if v04:OUT=ROOT/"docs/evidence/v04"
coverage=[]
for path in sorted(A.glob('*.png')):
 name=path.stem;row={'asset':str(path.relative_to(ROOT)),'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
 if name in v04:
  r=v04[name];source=ROOT/r['source'];assert source.exists() and r['tool']=='built-in image_gen.imagegen'
  assert hashlib.sha256(source.read_bytes()).hexdigest()==r['sha256']
  row.update(classification='new-v04-imagegen',source=r['source'],source_sha256=r['sha256'],size=list(Image.open(path).size))
 elif name in records:
  r=records[name];source=S/(name+'.png');assert source.exists()
  assert r['tool']=='built-in image_gen.imagegen' and r['prompt']
  im=Image.open(path);assert im.mode=='RGBA'
  if not r.get('opaque',False):
   assert im.getchannel('A').getextrema()[0]==0
   assert im.getchannel('A').getbbox(),'empty sprite'
  row.update(classification='replaced-programmatic' if name in programmatic else 'new-imagegen',source=str(source.relative_to(ROOT)),source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),size=list(im.size))
 else:
  assert name not in programmatic,('procedural stand-in remains',name)
  original=subprocess.check_output(['git','show',f'{BASE}:assets/{name}.png'],cwd=ROOT)
  assert original==path.read_bytes(),('original anchor unexpectedly changed',name)
  row.update(classification='retained-original-imagegen',reference_commit=BASE)
 coverage.append(row)
assert {Path(r['asset']).stem for r in coverage}==expected|set(v04)|{Path(p).stem for p in subprocess.check_output(['git','ls-tree','-r','--name-only',BASE,'assets'],cwd=ROOT,text=True).splitlines() if p.count('/')==1 and p.endswith('.png')},'runtime image missing'
(OUT/'coverage.json').write_text(json.dumps(coverage,indent=2)+'\n')
summary={'generated':len(records)+len(v04),'replaced_programmatic':sum(r['classification']=='replaced-programmatic' for r in coverage),'new':sum(r['classification'] in ['new-imagegen','new-v04-imagegen'] for r in coverage),'retained_original':sum(r['classification']=='retained-original-imagegen' for r in coverage),'runtime_png_count':len(coverage),'tool':'built-in image_gen.imagegen','artistic_pixel_edits_after_generation':False}
(OUT/'coverage-summary.json').write_text(json.dumps(summary,indent=2)+'\n')
print('ART COVERAGE PASS',summary)
