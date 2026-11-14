"""Slice generated v0.9 atlases; preserve alpha, crop, scale and pad only."""
from pathlib import Path
from PIL import Image, ImageDraw
import json, hashlib
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/source/v090'
NAMES={
 'objects': ['item_heal','item_speed','item_resurrection','item_armor','item_damage','item_rate','elder','unused_raskolnikov','civilian_beaver','unused_spacex','unused_redneck','civilian_cook','fx_blue_fire','fx_seismic','fx_burrow','fx_repentance'],
 'buildings':['building_spacex_tavern','building_spacex_workshop','building_spacex_armory','building_beaver_tavern','building_beaver_workshop','building_beaver_armory','building_redneck_tavern','building_redneck_workshop','building_redneck_armory','building_spacex_house','building_beaver_house','building_redneck_house'],
 'terrain':['ground_beaver','ground_spacex','ground_redneck','road_beaver','road_spacex','road_redneck'],
 'humans':['raskolnikov','civilian_redneck','civilian_spacex','civilian_worker'],
 'decor':['decor_beaver_0','decor_beaver_1','decor_beaver_2','decor_beaver_3','decor_spacex_0','decor_spacex_1','decor_spacex_2','decor_spacex_3','decor_redneck_0','decor_redneck_1','decor_redneck_2','decor_redneck_3']}
results=[]
for entry in json.loads((SRC/'imagegen.json').read_text()):
 path=ROOT/entry['source'];im=Image.open(path).convert('RGBA');cols,rows=entry['grid']
 if entry['name']=='menu':
  out=im.copy();out.thumbnail((1536,1024),Image.Resampling.LANCZOS);out.save(ROOT/'assets/menu_v09.png');continue
 for i,name in enumerate(NAMES[entry['name']]):
  if name.startswith('unused_'):continue
  x=i%cols;y=i//cols
  crop=im.crop((round(x*im.width/cols),round(y*im.height/rows),round((x+1)*im.width/cols),round((y+1)*im.height/rows)))
  if entry['opaque']:
   out=crop.resize((256,256),Image.Resampling.LANCZOS)
  else:
   bbox=crop.getchannel('A').point(lambda v:255 if v>12 else 0).getbbox()
   if bbox is None:raise ValueError(name+' is empty')
   crop=crop.crop(bbox);side=384 if name.startswith('building_') else 256
   crop.thumbnail((int(side*.94),int(side*.94)),Image.Resampling.LANCZOS)
   out=Image.new('RGBA',(side,side));out.alpha_composite(crop,((side-crop.width)//2,(side-crop.height)//2))
  out.save(ROOT/'assets'/f'{name}.png',optimize=True)
  results.append(dict(name=name,source=entry['source'],cell=i,sha256=hashlib.sha256((ROOT/'assets'/f'{name}.png').read_bytes()).hexdigest(),size=out.size))
(ROOT/'docs/evidence/v090/assets.json').write_text(json.dumps(results,indent=2)+'\n')
print('Prepared',len(results),'runtime sprites/tiles with alpha preserved')
