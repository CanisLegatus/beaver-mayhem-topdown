#!/usr/bin/env python3
"""Bake vertically integrated optical-depth layers from the existing 48³ density volume.
No new atmospheric model or photo; preserve the real sky lookup and ephemeris.
Cumulus/stratus/towering density uses the original integrator's threshold, height
profile and fine-scale field. The fourth channel is a decorrelated cirrus slice.
Run from project root, using NumPy/SciPy/Pillow. Output is deterministic.
"""
from pathlib import Path
import base64, io, re
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

root=Path(__file__).resolve().parents[2]
src=(root/'scripts/jobs/guard_science_data.gd').read_text()
encoded=src.split('const CLOUD_DENSITY := (',1)[1].split('\n)',1)[0]
raw=base64.b64decode(''.join(re.findall(r'"([^"]+)"',encoded)))
volume=np.asarray(Image.open(io.BytesIO(raw)).convert('L'),dtype=np.float32).reshape(48,48,48)/255.
n=512
z,x=np.mgrid[0:n,0:n].astype(np.float32)/n*48
def sample(z,y,x):
 return map_coordinates(volume,[z,y,x],order=1,mode='grid-wrap',prefilter=False)
def smooth(lo,hi,x):
 f=np.clip((x-lo)/(hi-lo),0.,1.);return f*f*(3-2*f)
channels=[]
for mode in (0,1,2):
 depth=np.zeros((n,n),dtype=np.float32)
 levels=28
 for v in (np.arange(levels)+.5)/levels:
  profile=smooth(.01,.20,v)*(1-smooth(.38 if mode==1 else .55,.99,v))
  layer=np.full_like(x,(v*.71+.12)*48)
  humidity=sample(z,layer,x)
  fine=sample(z*2.7+.43*48,layer*2.7+.29*48,x*2.7+.11*48)
  field=humidity+.20*(fine-humidity)
  threshold=(.575 if mode==0 else .44 if mode==1 else .41)+.13*abs(v-.42)
  depth+=smooth(threshold,threshold+.14,field)*profile
 # Integrate vertically, scale by typical cloud layer thickness (km).
 channels.append(np.clip(depth/levels/0.48,0,1))
ice=sample(z,np.full_like(x,.863*48),x)
channels.append(ice)
rgba=np.stack(channels,-1)
img=Image.fromarray(np.round(rgba*255).astype('uint8'),'RGBA')
dst=root/'assets/jobs/guard/r14/cloud_optical_layers.png'
img.save(dst,optimize=True)
print(dst.name, dst.stat().st_size, [(float(a.min()),float(a.mean()),float(a.max())) for a in channels])
