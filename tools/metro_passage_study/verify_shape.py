"""Independent engine-geometry inspection of the exported GLBs. No gameplay or hardware claims."""
from pathlib import Path
import numpy as np, struct,json,os,sys,math
from itertools import accumulate
import vtk
from vtkmodules.util.numpy_support import numpy_to_vtk,numpy_to_vtkIdTypeArray
M=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).parent/'preview/models'
def locator(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]); bb=b[28+n:]
 def read(i):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(bb,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],offset=v['byteOffset']+a.get('byteOffset',0),count=a['count']*(3 if a['type']=='VEC3' else 1))
 tri=[];vs=[];base=0
 for m in j['meshes'][0]['primitives']:
  t=read(m['indices']).astype(np.int64).reshape(-1,3)
  a=read(m['attributes']['POSITION']).reshape(-1,3);vs.append(a);tri.append(t+base);base+=len(a)
 pts=vtk.vtkPoints();pts.SetData(numpy_to_vtk(np.vstack(vs),deep=True));tr=np.vstack(tri);arr=vtk.vtkCellArray();arr.SetData(numpy_to_vtkIdTypeArray(np.arange(len(tr)+1,dtype=np.int64)*3,deep=True),numpy_to_vtkIdTypeArray(tr.ravel(),deep=True))
 poly=vtk.vtkPolyData();poly.SetPoints(pts);poly.SetPolys(arr);tree=vtk.vtkStaticCellLocator();tree.SetDataSet(poly);tree.BuildLocator();return tree
def distance(tree,src,direction,lim):
 dst=np.asarray(src)+np.asarray(direction)*lim;t=vtk.reference(0.0);pos=[0.,0.,0.];pcoords=[0.,0.,0.];sub=vtk.reference(0);cell=vtk.reference(0)
 if tree.IntersectWithLine(src,dst,.00001,t,pos,pcoords,sub,cell):return float(t)*lim
 return None
def check(p):
 tree=locator(p);kind=p.stem.split('_')[1]
 path={'bridge':[(7,23.38),(12.09,23.38),(13.12,23.38),(13.12,45.62),(12.09,45.62),(7,45.62)],'interchange':[(20,16.18),(20,10),(40,10),(40,16.18)],'city':[(0,-7.65),(0,-9.6),(4.5,-9.6)]}[kind]
 length=[math.dist(a,b) for a,b in zip(path,path[1:])];starts=[0,*accumulate(length)];full=starts[-1];bad=[];n=0;sides=[];heads=[]
 for i,((x0,z0),(x1,z1)) in enumerate(zip(path,path[1:])):
  L=length[i];dx,dz=(x1-x0)/L,(z1-z0)/L
  for ss in np.linspace(.075,L-.075,max(2,int(L/.19))):
   s=starts[i]+ss;floor=max(0,min(s,5.09,full-s))*4.18/5.09 if kind=='bridge' else 0
   x,z=x0+ss*dx,z0+ss*dz
   for off in (-.68,0,.68):
    xx,zz=x-off*dz,z+off*dx
    if (ss<abs(off)+.05 and i) or (L-ss<abs(off)+.05 and i<len(length)-1):continue
    for name,y,d,lim,minimum in [('floor',1.50,(0,-1,0),2.1,1.22),('roof',1.58,(0,1,0),2.55,.39 if kind=='city' else .5)]:
     a=distance(tree,(xx,floor+y,zz),d,lim);n+=1
     if a is None or a<minimum:bad.append((name,round(s,2),off,None if a is None else round(a,3)))
     if name=='roof' and a is not None:heads.append(a+1.58)
   if (ss<1.46 and i) or (L-ss<1.46 and i<len(length)-1):continue
   for sign in (-1,1):
    y=1.44;d=(sign*dz,0.,-sign*dx);dist=distance(tree,(x,floor+y,z),d,2.0);n+=1
    if dist is None or dist<(.72 if kind=='city' else .90):bad.append(('wall',round(s,2),sign,None if dist is None else round(dist,3)))
    if dist:sides.append(dist)
 print(p.stem,n,'rays',len(bad),'miss/clearance',bad[:4],'side/head min',round(min(sides or [0]),2),round(min(heads),2));return len(bad)
if __name__=='__main__':sys.exit(int(sum(check(p) for p in sorted(M.glob('*.glb')))>0))
