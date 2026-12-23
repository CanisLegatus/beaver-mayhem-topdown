"""Grid rays through full physical field of every review camera, not pixel colour. Screenshots do not hide uncapped geometry."""
import sys,json,math,os
from pathlib import Path
import numpy as np
P=Path(__file__).parent;sys.path.insert(0,str(P.parent));from verify_shape import locator,distance
import vtk
M=Path(sys.argv[1]);V=json.loads(Path(os.environ.get('RUIN_VIEWS',P/'views.json')).read_text());trees=[(x.stem,locator(x)) for x in M.glob('*.glb') if not x.stem.startswith('leaf')];size=(60,36)
def unit(v):return v/np.linalg.norm(v)
def raycast(src,d):
 end=src+d*150;t=vtk.reference(0.);pos=[0.,0.,0.];pcoords=[0.,0.,0.];sub=vtk.reference(0);cell=vtk.reference(0)
 for name,tree in trees:
  height=6.4 if name in ('bridge','interchange') else 0.
  a=(src[0],src[1]+height,src[2]);b=(end[0],end[1]+height,end[2]);
  if tree.IntersectWithLine(a,b,.000001,t,pos,pcoords,sub,cell):return True
 return False
total=0
for key,(eye,aim,lens) in V['cameras'].items():
 eye=np.array(eye);forward=unit(np.array(aim)-eye);right=unit(np.cross(forward,[0,1,0]));up=np.cross(right,forward)
 fail=[]
 for px in range(size[0]):
  for py in range(size[1]):
   x=((px+.5)/size[0]-.5)*36/lens;y=((py+.5)/size[1]-.5)*36/lens*588/960;d=unit(forward+x*right+y*up)
   if not raycast(eye,d):fail.append((px,py,tuple(d.round(3))))
 print(key,len(fail),'/',np.prod(size),'uncovered rays; examples:',fail[::1+len(fail)//3][:4],flush=True);total+=len(fail)
print('total uncovered',total);sys.exit(int(total>0))
