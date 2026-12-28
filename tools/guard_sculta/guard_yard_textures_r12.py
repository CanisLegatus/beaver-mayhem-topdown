"""Prepare the ImageGen yard material/vegetation atlas derivatives, from two user-approved source images. Source originals intentionally excluded from APK. Run from repository root."""
from PIL import Image,ImageFilter,ImageEnhance,ImageOps
import numpy as np
from pathlib import Path
import sys
from scipy.ndimage import distance_transform_edt
if len(sys.argv)!=3:
 raise SystemExit('Usage: python tools/guard_sculta/guard_yard_textures_r12.py albedo_source.png transparent_foliage_source.png')
src=Path(sys.argv[1]);fol=Path(sys.argv[2])
A=Path('assets/jobs/guard/r12');A.mkdir(exist_ok=True,parents=True)
im=Image.open(src).convert('RGB');w,h=im.size
tiles={}
for k,(x,y) in {'concrete':(0,0),'asphalt':(1,0),'teal':(0,1),'green':(1,1)}.items():
 tile=im.crop((x*w//2+6,y*h//2+6,(x+1)*w//2-6,(y+1)*h//2-6)).resize((512,512),Image.Resampling.LANCZOS)
 # Make the actual material scan tileable by blending only a narrow boundary
 # against its opposite edge, preserving the nonperiodic interior.
 a=np.asarray(tile).astype(np.float32)/255
 for r in range(34):
  t=(1-r/34.)**2*.5
  l=a[:,r].copy();q=a[:,-1-r].copy()
  a[:,r]=l*(1-t)+q*t;a[:,-1-r]=q*(1-t)+l*t
 for r in range(34):
  t=(1-r/34.)**2*.5
  l=a[r].copy();q=a[-1-r].copy()
  a[r]=l*(1-t)+q*t;a[-1-r]=q*(1-t)+l*t
 tiles[k]=a
# Rust-red paint variant preserves real muted metal/chips from the actual
# green paint scan, using paint-only hue substitution.
a=tiles['green'].copy();hsv=np.asarray(Image.fromarray((a*255).astype('uint8')).convert('HSV')).copy()
mask=((hsv[:,:,0]>45)&(hsv[:,:,0]<115)&(hsv[:,:,1]>24)).astype(np.float32)
variant=hsv.copy();variant[:,:,0]=12;variant[:,:,1]=np.minimum(220,hsv[:,:,1]*1.18+13);variant[:,:,2]=np.minimum(230,hsv[:,:,2]*1.25+9)
rgb=np.asarray(Image.fromarray(variant,'HSV').convert('RGB')).astype(np.float32)/255
tiles['red']=a*(1-mask[:,:,None])+rgb*mask[:,:,None]
for k,a in tiles.items():
 Image.fromarray((a*255).astype('uint8')).save(A/(k+'_albedo.jpg'),quality=92,subsampling=0,optimize=True)
 # Height is derived from the scanned surface's local luminance detail,
 # not invented random noise. Mild strength; whole-object folds in geometry.
 lum=np.sum(a*np.array([.2126,.7152,.0722]),axis=2)
 bl=np.asarray(Image.fromarray((lum*255).astype('uint8')).filter(ImageFilter.GaussianBlur(2.2))).astype(np.float32)/255
 detail=lum-bl
 strength=1.3 if k in ['concrete','asphalt'] else .65
 dx=(np.roll(detail,-1,axis=1)-np.roll(detail,1,axis=1))*strength
 dy=(np.roll(detail,-1,axis=0)-np.roll(detail,1,axis=0))*strength
 v=np.stack((-dx,dy,np.ones_like(dx)),axis=-1);v/=np.linalg.norm(v,axis=-1,keepdims=True)
 Image.fromarray(((v*.5+.5)*255).astype('uint8')).save(A/(k+'_normal.png'),optimize=True)
 rough=.80 if k in ['concrete','asphalt'] else .61
 r=np.clip(rough-detail*.65,.35,.94)
 Image.fromarray((r*255).astype('uint8')).save(A/(k+'_rough.png'),optimize=True)
f=Image.open(fol).convert('RGBA');w,h=f.size
atlas=Image.new('RGBA',(1024,1024),(0,0,0,0))
for i,(x,y) in enumerate([(0,0),(1,0),(0,1),(1,1)]):
 tile=f.crop((x*w//2,y*h//2,(x+1)*w//2,(y+1)*h//2)).resize((492,492),Image.Resampling.LANCZOS)
 a=np.asarray(tile).copy();alpha=a[:,:,3].astype(np.float32)/255
 # Remove barely visible fringe; retain true alpha. Edges softly terminate
 # before the padded atlas boundaries, no neighboring leaf contamination.
 fade=np.minimum(np.arange(492),491-np.arange(492))/9.
 alpha*=np.clip(fade,0,1)[None,:]*np.clip(fade,0,1)[:,None]
 a[:,:,3]=(np.clip((alpha-.06)/.94,0,1)*255).astype('uint8')
 atlas.paste(Image.fromarray(a),(x*512+10,y*512+10))
# Bleed nearest opaque leaf color beneath sub-threshold alpha, independently
# per 512x512 cell so linear mip filters never sample a colored halo.
out=np.asarray(atlas).copy()
for y in range(2):
 for x in range(2):
  t=out[y*512:(y+1)*512,x*512:(x+1)*512]
  valid=t[:,:,3]>=145
  _,inds=distance_transform_edt(~valid,return_indices=True)
  colors=t[inds[0],inds[1],:3];t[:,:,:3][~valid]=colors[~valid]
Image.fromarray(out).save(A/'foliage_atlas.png',optimize=True)
print('atlas',atlas.size,'files',len(list(A.iterdir())))
