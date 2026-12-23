"""Proof on the authored triangles: if an optical ray reaches a culled surface before all retained surfaces, the gate is wrong.
Not a replacement for the pixel-and-draw-call native viewport test, which also includes real materials and lighting.
"""
from pathlib import Path
import numpy as np,vtk,json,sys
P=Path(__file__).parent;sys.path.insert(0,str(P.parent));from verify_shape import locator
M,V,H=map(Path,sys.argv[1:4]);views=json.loads(V.read_text())['cameras'];hides=json.loads(H.read_text());w=48;h=29
loaded={p.stem:locator(p) for p in M.glob('*.glb') if not p.stem.startswith('leaf')}
# Far ray bound for each actual static source. Moving leaves are intentionally removed in BOTH versions:
# this catches wrongly culled geometry even when it would be concealed by a temporarily closed door.
t=vtk.reference(0.);sub=vtk.reference(0);idx=vtk.reference(0);pos=[0.]*3;pc=[0.]*3
def unit(a):return a/np.linalg.norm(a)
def dists(group,a,b):
 best=2.
 for s in group:
  off=6.4 if s in ('bridge','interchange') else 0
  if loaded[s].IntersectWithLine((a[0],a[1]+off,a[2]),(b[0],b[1]+off,b[2]),.0000001,t,pos,pc,sub,idx):
   best=min(best,float(t))
 return best
total=bad=0;badshots=[]
for ky,hidden in hides.items():
 if ky not in views:continue
 hidden=set(hidden)&loaded.keys();rest=loaded.keys()-hidden
 if not hidden:continue
 eye,aim,lens=views[ky];a=np.array(eye);f=unit(np.array(aim)-a);r=unit(np.cross(f,[0,1,0]));u=np.cross(r,f)
 nb=0
 for i in range(w):
  for j in range(h):
   b=a+unit(f+((i+.5)/w-.5)*36/lens*r+((j+.5)/h-.5)*36/lens*588/960*u)*150
   d=dists(hidden,a,b);total+=1
   if d<1.10 and d<dists(rest,a,b)-.00002:nb+=1
 if nb:badshots.append([ky,nb])
 bad+=nb
print(M,'culled-front false positives',bad,'/',total,'shots',badshots,flush=True)
sys.exit(1 if bad else 0)
