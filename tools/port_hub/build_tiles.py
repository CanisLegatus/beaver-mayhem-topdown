"""Generate tileable material channels from the approved original atlas."""
from PIL import Image, ImageFilter
import numpy as np
from pathlib import Path
import sys
a=Image.open(sys.argv[1]).convert('RGB');w,h=a.size
target=Path(sys.argv[2]);target.mkdir(parents=True,exist_ok=True)
for name,box in {
 'brick':(0,0,w//2,h//2),'stone':(w//2,0,w,h//2),
 'copper':(0,h//2,w//2,h),'walnut':(w//2+45,h//2+31,w//2+227,h//2+360),
 'plank':(w//2+19,h//2+367,w-21,h-20)
}.items():
 # Make border transitions repeatable with a short periodic cross-fade.
 src=np.asarray(a.crop(box).resize((384,384),Image.Resampling.LANCZOS),dtype=np.float32)/255
 for j in range(12):
  k=(12-j)/24
  avg=(src[j,:,:]+src[-j-1,:,:])*.5
  src[j,:,:]=src[j,:,:]*(1-k)+avg*k;src[-j-1,:,:]=src[-j-1,:,:]*(1-k)+avg*k
  avg=(src[:,j,:]+src[:,-j-1,:])*.5
  src[:,j,:]=src[:,j,:]*(1-k)+avg*k;src[:,-j-1,:]=src[:,-j-1,:]*(1-k)+avg*k
 Image.fromarray(np.uint8(np.clip(src*255,0,255))).save(target/(name+'.webp'),quality=83)
 lum=src@np.array([.2126,.7152,.0722])
 im=Image.fromarray(np.uint8(lum*255)).filter(ImageFilter.GaussianBlur(radius=1.5))
 f=np.asarray(im,dtype=np.float32)/255
 dx=(np.roll(f,-1,1)-np.roll(f,1,1))*2.2
 dy=(np.roll(f,-1,0)-np.roll(f,1,0))*2.2
 n=np.stack((-dx,dy,np.ones(f.shape)),axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
 Image.fromarray(np.uint8(np.clip((n*.5+.5)*255,0,255))).save(target/(name+'-normal.png'),optimize=True)
 roughness={'stone':.80,'brick':.78,'copper':.55,'walnut':.62,'plank':.77}[name]
 Image.fromarray(np.uint8(np.clip((roughness+(f.mean()-f)*.35)*255,0,255))).save(target/(name+'-rough.png'),optimize=True)
