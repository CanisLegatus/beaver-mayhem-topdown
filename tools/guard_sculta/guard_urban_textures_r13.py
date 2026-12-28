"""ImageGen architectural material scan derivatives; run from repo root.
Usage: python tools/guard_sculta/guard_urban_textures_r13.py source-atlas.png
"""
from pathlib import Path
from PIL import Image,ImageFilter
import sys,numpy as np
if len(sys.argv)!=2:raise SystemExit(__doc__)
im=Image.open(sys.argv[1]).convert('RGB');w,h=im.size
A=Path('assets/jobs/guard/r13');A.mkdir(exist_ok=True,parents=True)
for k,(x,y) in {'ochre':(0,0),'plaster':(1,0),'brick':(0,1),'roof':(1,1)}.items():
 if k=='brick':
  # Two running-bond brick repeats wide and six mortar courses high. Align
  # the periodic tile to actual source mortar, not a blurred brick collage.
  box=(int(w*.014),int(h*.554),int(w*.388),int(h*.923))
 else:box=(x*w//2+6,y*h//2+6,(x+1)*w//2-6,(y+1)*h//2-6)
 a=np.asarray(im.crop(box).resize((512,512),Image.Resampling.LANCZOS)).astype(np.float32)/255
 width=9 if k=='brick' else 28
 for r in range(width):
  t=(1-r/width)**2*.5;l=a[:,r].copy();q=a[:,-1-r].copy()
  a[:,r]=l*(1-t)+q*t;a[:,-1-r]=q*(1-t)+l*t
 for r in range(width):
  t=(1-r/width)**2*.5;l=a[r].copy();q=a[-1-r].copy()
  a[r]=l*(1-t)+q*t;a[-1-r]=q*(1-t)+l*t
 Image.fromarray((a*255).astype('uint8')).save(A/(k+'_albedo.jpg'),quality=92,subsampling=0,optimize=True)
 lum=np.sum(a*np.array([.2126,.7152,.0722]),axis=2)
 bl=np.asarray(Image.fromarray((lum*255).astype('uint8')).filter(ImageFilter.GaussianBlur(2.2))).astype(np.float32)/255
 detail=lum-bl;strength=1.35 if k=='brick' else .75
 dx=(np.roll(detail,-1,axis=1)-np.roll(detail,1,axis=1))*strength
 dy=(np.roll(detail,-1,axis=0)-np.roll(detail,1,axis=0))*strength
 n=np.stack((-dx,dy,np.ones_like(dx)),axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
 Image.fromarray(((n*.5+.5)*255).astype('uint8')).save(A/(k+'_normal.png'),optimize=True)
 rough=.77 if k!='roof' else .61
 Image.fromarray((np.clip(rough-detail*.65,.35,.94)*255).astype('uint8')).save(A/(k+'_rough.png'),optimize=True)
