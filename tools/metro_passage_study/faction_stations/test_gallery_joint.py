"""Every sample must hit a real solid high return; headroom does not hit even when standing on the original floor."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]));from verify_shape import locator,distance
import vtk
tree=locator(Path(sys.argv[1]));hits=0;bad=0;Y=-6.4
def hit(a,b):
 t=vtk.reference(0.);sub=vtk.reference(0);idx=vtk.reference(0)
 return bool(tree.IntersectWithLine(a,b,.000001,t,[0.]*3,[0.]*3,sub,idx))
for n in range(40):
 x=18.69+2.62*n/39
 for i in range(14):
  y=Y+2.82+i*.069
  for sign in (-1,1):
   a=(x,y,14.62+.51*sign);b=(x,y,14.62-.51*sign)
   hits+=1
   if not hit(a,b):bad+=1
 for h in [1.50,1.72,1.95,2.18,2.46,2.57]:
  hits+=1
  if hit((x,Y+h,14.01),(x,Y+h,15.23)):bad+=1
# Exact reverse-view regression from QA. Ray was previously clear to infinity.
a=(-8.37,-4.82,22.52);d=(.961,.066,-.268)
hits+=1
if not hit(a,tuple(a[i]+d[i]*90 for i in range(3))):bad+=1
print('Gallery lintel solid and lower headroom',hits-bad,'/',hits,'failures',bad);sys.exit(bad>0)
