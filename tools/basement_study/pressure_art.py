"""Original pressure archive: fictional monitoring, recording and containment equipment."""
from sump import *
def archive():
 profile('diecast_housing',0,0,0,[(0,1.30,.28,.10),(.10,1.43,.34,.12),(.45,1.43,.38,.09),(1.39,1.41,.34,.11),(1.50,1.28,.27,.11)],'iron')
 slab('vitreous_front',0,.405,.177,1.26,.085,.99,'paint')
 for x in (-.43,.09):
  slab('shock_mount',x+.145,.72,.24,.46,.085,.46,'ebony',.055)
  slab('convex_crt_face',x+.145,.755,.278,.383,.060,.377,'glass',.067)
  for n in range(13):
   xx=x-.032+n*.028
   yy=.932+.033*sin(n*.8)+(.074 if n in [5,6] else 0)
   tube('phosphor_trace',[(xx,yy,.319),(xx+.024,.932+.033*sin((n+1)*.8)+(.074 if n+1 in [5,6] else 0),.319)],.005,'ivory')
 for i in range(7):
  x=-.49+i*.154
  slab('ceramic_switch_bank',x,.510,.226,.103,.119,.10,'ebony')
  tube('metal_toggle',[(x,.565,.267),(x,.59+(i%3)*.008,.324)],.021,'brass')
 for i in range(10):
  slab('vents',-.48+i*.104,.20,.183,.059,.03,.12,'steel')
 for s in (-1,1):
  tube('service_handle',[(s*.64,.57,.17),(s*.64,.60,.28),(s*.64,1.16,.28),(s*.64,1.19,.17)],.034,'brass')
def seal():
 slab('bulkhead_socket',0,.10,0,2.38,.22,2.44,'metal',.12)
 for i in range(3):band('inspection_rings',0,1.36,.16+i*.073,.94-i*.114,'xy',['iron','brass','steel'][i],.090-i*.014)
 # Iris petals have concentric serrations and overlap their neighbours; closed deep behind lip.
 for i in range(9):
  a=i*2*pi/9;pts=[]
  for r,b in [(.15,.16),(.38,.07),(.70,0),(.72,.49),(.41,.70),(.15,.60)]:pts.append((r*cos(a+b),1.36+r*sin(a+b),.19+.016*(r/.72)))
  k.sheet('iris_leaf',[pts[:3],list(reversed(pts[3:]))],'paint' if i%2 else 'steel',.012)
 for i in range(12):
  a=i*pi/6;x=.96*cos(a);y=1.36+.96*sin(a)
  tube('radial_latch',[(x*.91,1.36+(y-1.36)*.91,.30),(x,y,.325)],.033,'brass')
 for side in (-1,1):
  for j in range(5): slab('coded_beacon',side*1.065,.51+j*.31,.147,.079,.065,.185,'amber')
if __name__=='__main__':
 author('sump_archive',archive);author('sump_iris',seal)
