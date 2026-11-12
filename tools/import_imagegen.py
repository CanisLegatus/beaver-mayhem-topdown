"""Prepare imagegen source PNGs; never paint replacement art.
Only alpha cropping, uniform resizing and transparent padding are performed.
"""
from pathlib import Path
import argparse,json,hashlib
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
SRC=ROOT/'assets/source/art-refresh'
parser=argparse.ArgumentParser();parser.add_argument('--contact-sheet',action='store_true');args=parser.parse_args()
manifest=json.loads((SRC/'manifest.json').read_text())
results=[]
for entry in manifest['records']:
 name=entry['name'];source=SRC/(name+'.png')
 if not source.exists():continue
 im=Image.open(source).convert('RGBA')
 alpha=im.getchannel('A');lo,hi=alpha.getextrema()
 if not entry.get('opaque',False) and lo==255:raise ValueError(f'{name}: missing transparent background')
 bbox=alpha.point(lambda value:255 if value>8 else 0).getbbox()
 if not bbox:raise ValueError(f'{name}: empty sprite')
 if entry.get('opaque',False):
  im.resize((512,512),Image.Resampling.LANCZOS).save(ROOT/'assets'/(name+'.png'))
  results.append({'name':name,'source':str(source.relative_to(ROOT)),'runtime':'assets/'+name+'.png','source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'source_size':im.size,'runtime_size':[512,512],'preparation':'uniform material tile downscale only'})
  continue
 crop=im.crop(bbox)
 side=512 if name.startswith('tree_') else 384
 crop.thumbnail((int(side*.9),int(side*.9)),Image.Resampling.LANCZOS)
 out=Image.new('RGBA',(side,side));out.alpha_composite(crop,((side-crop.width)//2,(side-crop.height)//2))
 out.save(ROOT/'assets'/(name+'.png'))
 results.append({'name':name,'source':str(source.relative_to(ROOT)),'runtime':'assets/'+name+'.png','source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'source_size':im.size,'runtime_size':out.size,'alpha_bbox':bbox,'preparation':'crop, uniform downscale, transparent padding only'})
(ROOT/'docs/evidence/art-refresh/imported.json').write_text(json.dumps(results,indent=2)+'\n')
if args.contact_sheet:
 from PIL import ImageDraw
 columns=6;rows=(len(results)+columns-1)//columns
 sheet=Image.new('RGB',(columns*170,rows*190),'#233b35');d=ImageDraw.Draw(sheet)
 for i,item in enumerate(results):
  im=Image.open(ROOT/item['runtime']);im.thumbnail((145,145),Image.Resampling.LANCZOS)
  x=i%columns*170;y=i//columns*190
  sheet.paste(im,(x+(170-im.width)//2,y+8),im)
  d.text((x+7,y+160),item['name'],fill='#ebcf94')
 sheet.save(ROOT/'docs/evidence/art-refresh/sprites.jpg',quality=92)
print(f'Prepared {len(results)} generated assets; source alpha preserved')
