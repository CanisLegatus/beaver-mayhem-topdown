"""Independent triangle audit of the production GLB candidates, before native conversion.
Usage: python verify_production_geometry.py <stage>/candidate (needs numpy and vtk).
This deliberately tests complete authored geometry, not an engine debug collider or a visibility trick.
"""
from pathlib import Path
import sys,math,itertools,numpy as np
sys.path.insert(0,str(Path(__file__).parent.parent));from verify_shape import locator,distance
ROOT=Path(sys.argv[1]);total=0;bad_total=0;positive=0
for style in ['beaver','redneck','spacex','outcast','neutral']:
 for tier in ['near','far']:
  m=ROOT/style/tier;tree={p.stem:locator(p) for p in m.glob('*.glb')};bad=[];n=0;controls=0
  def check(ok,*label):
   global n
   n+=1
   if not ok:bad.append(label)
  for sign,key in [(1,'interchange'),(-1,'interchange_west')]:
   t=tree[key];path=[(20*sign,16.18),(20*sign,10),(40*sign,10),(40*sign,16.18)]
   for idx,((x0,z0),(x1,z1)) in enumerate(zip(path,path[1:])):
    L=math.hypot(x1-x0,z1-z0);dx=(x1-x0)/L;dz=(z1-z0)/L
    for s in np.linspace(.075,L-.075,max(2,int(L/.19))):
     x,z=x0+dx*s,z0+dz*s
     for off in [-.68,0,.68]:
      if idx and s<abs(off)+.05 or idx<len(path)-2 and L-s<abs(off)+.05:continue
      xx,zz=x-off*dz,z+off*dx
      for k,y,d,lim,minimum in [('floor',1.50,(0,-1,0),2.1,1.22),('roof',1.58,(0,1,0),2.55,.5)]:
       a=distance(t,(xx,y,zz),d,lim);check(a is not None and a>=minimum,key,k,xx,zz,a)
       if style=='neutral':
        dress=tree['passagedress_west' if sign<0 else 'passagedress'];r=distance(dress,(xx,y-6.4,zz),d,lim);check(r is None or r>=minimum,key,'dressing clearance',xx,zz,r)
     if idx and s<1.46 or idx<len(path)-2 and L-s<1.46:continue
     for side in [-1,1]:
      r=distance(t,(x,1.44,z),(side*dz,0.,-side*dx),2.0);check(r is not None and r>=.90,key,'side',x,z,r)
   for off in [-.8,-.4,0,.4,.8]:
    xx=20*sign+off;r=distance(tree['platform'],(xx,-4.88,16.5),(0,0,-1),3.0);check(r is None,key,'platform mouth',xx,r)
    t2=tree['shutter_west' if sign<0 else 'shutter_east'];r=distance(t2,(xx,-4.88,16.5),(0,0,-1),3.0);check(r is not None,key,'closed shutter',xx,r)
  for off in [-.64,0,.64]:
   x=4+off;r=distance(tree['entry'],(x,1.58,3.54),(0,0,1),.9);check(r is None,'direct entry',x,r)
  for z in np.linspace(4.0,50.9,100):
   y=-6.4*max(0,min(1,(z-41.78)/(50.60-41.78)))
   for off in [-.62,0,.62]:
    for key,dy,d,lim,minimum in [('floor',1.5,(0,-1,0),2.2,1.05),('roof',1.4,(0,1,0),2.55,.5)]:
     r=distance(tree['direct'],(4+off,y+dy,z),d,lim);check(r is not None and r>=minimum,'direct',key,z,off,r)
  for z in np.linspace(16,54,77):
   for x in [3.05,4,4.95]:
    p=(x,-4.8,z);d=(0,1,0);check(any(distance(tree[k],p,d,15) is not None for k in ('platform','direct_cover')),'inactive roof',x,z)
    # Active descent inside the shaft excludes this particular below-deck camera path.
    if z<44 or z>51.1:check(any(distance(tree[k],p,d,15) is not None for k in ('platform','direct')),'active roof',x,z)
  def hit(a,b):
   v=b-a;lim=np.linalg.norm(v);d=v/lim
   return any((r:=distance(tree[k],a,d,lim)) is not None and r<lim-.0001 for k in ('city','entry','city_jamb'))
  for ox,oz in itertools.product(np.linspace(-4.76,4.76,25),[-7.08,-6.5,-5.7,-4.,-2.5,-.9,.8]):
   a=np.array([ox,1.56,oz])
   for tx,ty,tz in itertools.product(np.linspace(2.7,4.9,9),[.2,.9,1.65],[-9.82,-9.6,-9.48,-9.38]):
    b=np.array([tx,ty,tz]);check(hit(a,b),'city silhouette',ox,oz,tx,ty,tz)
   for tx,ty,tz in itertools.product([3.02,4.12,5.22],[.2,.9,1.65],[-9.48]):
    b=np.array([tx,ty,tz]);check(hit(a,b),'city jitter',ox,oz,tx,ty,tz)
   if ox<0 and oz> -6 and not hit(a,np.array([2.45,.8,-4.88])):controls+=1
  check(hit(np.array([-4.363,1.56,-5.7]),np.array([2.7,.2,-9.6])),'previously visible exact ray');check(controls>0,'visible positive controls')
  j=tree['city_jamb']
  for x,z,d in [(.44,-8.5,(1,0,0)),(.44,-8.85,(1,0,0)),(1.05,-9.6,(0,0,1)),(1.4,-9.6,(0,0,1))]:
   r=distance(j,(x,.7,z),d,1.2);check(r is None or r>=.32,'NPC lane obstruction',x,z,r)
  print(style,tier,n,'rays/checks',len(bad),'errors',bad[:4],'positive controls',controls,flush=True);total+=n;positive+=controls;bad_total+=len(bad)
print('TOTAL',total,'errors',bad_total,'positive controls',positive);sys.exit(int(bad_total>0))
