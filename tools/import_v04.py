"""Reproducible alpha crop/scale/pad of built-in imagegen sources; no painting."""
from pathlib import Path
import json,hashlib
from PIL import Image
root=Path(__file__).resolve().parents[1]
source=root/'assets/source/v04'
records=[]
for entry in json.loads((source/'prompts.json').read_text()):
 name=entry['name'];path=source/(name+'.png');im=Image.open(path).convert('RGBA')
 if name=='road_dirt':out=im.resize((512,512),Image.Resampling.LANCZOS)
 else:
  assert im.getchannel('A').getextrema()[0]==0,(name,'missing alpha')
  crop=im.crop(im.getchannel('A').point(lambda a:255 if a>8 else 0).getbbox());crop.thumbnail((460,460),Image.Resampling.LANCZOS)
  out=Image.new('RGBA',(512,512));out.alpha_composite(crop,((512-crop.width)//2,(512-crop.height)//2))
 out.save(root/'assets'/(name+'.png'))
 records.append(dict(**entry,source='assets/source/v04/'+name+'.png',sha256=hashlib.sha256(path.read_bytes()).hexdigest(),runtime='assets/'+name+'.png'))
(root/'docs/evidence/v04').mkdir(parents=True,exist_ok=True)
(root/'docs/evidence/v04/art.json').write_text(json.dumps(records,indent=2)+'\n')
print('V04 ART PASS',len(records))
