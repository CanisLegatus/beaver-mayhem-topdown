"""Raincoat III: original continuous measurement-calibrated Sculta head.

The declared station planes are our own sculpt parameters, not input mesh
vertices. A licensed CC0 adult reference was measured separately to calibrate
anatomical proportions. Sculta generates all game vertices from these shapes.
"""
from math import *
import os
NEAR = os.environ.get("RAINCOAT_MOBILE")!="far"
# All units here are mm in the calibration frame, deliberately convenient.
# Columns: height, posterior axis, temporal half-width, central face depth,
# parasagittal depths at 12, 21, 33, 45, 59, and 72 mm.
# Authored profile changes: work-worn man, high pronounced left brow, dorsum
# a little hooked, heavy masseter and weak right dimple; normal skull volume.
STATIONS = [
 (1587,-77,65, 98, 91, 83, 73, 62, 42,11),    # neck/underside
 (1597,-73,67,137,129,114, 88, 65, 43,13),    # inframandibular turn
 (1605,-68,69,147,143,133,109, 84, 55,19),
 (1613,-64,70,151,147,140,126, 98, 65,25),    # menton
 (1621,-61,71,152,149,142,132,108, 72,29),
 (1628,-58,72,151,149,142,130,113, 81,33),    # lower chin
 (1634,-57,72,150,147,140,131,117, 87,35),
 (1640,-55,74,151,148,142,132,117, 90,38),    # labiomental sulcus
 (1646,-54,74,153,149,142,133,118, 91,40),
 (1651,-53,75,157,152,145,136,119, 92,41),    # lower vermilion
 (1656,-53,76,159,154,145,135,119, 95,42),
 (1660,-54,76,157,151,145,135,120, 97,44),    # narrow oral seal
 (1664,-54,76,160,154,146,136,120, 99,45),    # upper vermilion
 (1668,-55,77,159,153,146,136,121,100,47),
 (1673,-56,78,157,153,147,137,122,101,49),    # philtrum
 (1678,-57,79,161,157,150,139,123,103,50),    # alar foot
 (1682,-58,80,168,161,151,139,125,105,53),    # columella and nostril saddle
 (1686,-61,81,173,165,152,139,126,107,55),
 (1690,-62,82,175,166,153,140,128,108,57),    # prenasale / bridge begins
 (1694,-63,83,174,165,151,140,129,109,58),
 (1699,-64,84,172,162,149,138,129,110,59),
 (1705,-66,84,168,158,146,137,128,111,60),
 (1711,-69,84,164,154,143,134,126,110,60),    # infraorbital floor
 (1717,-71,83,159,150,141,132,123,109,61),
 (1722,-73,83,156,147,139,128,120,108,62),    # orbital deepest body
 (1727,-75,83,154,147,138,126,119,110,63),    # open cornea plane
 (1732,-76,83,154,149,141,130,125,114,64),
 (1737,-77,84,157,151,145,140,133,117,65),    # supraorbital rim
 (1743,-78,85,160,156,151,146,139,121,67),    # glabella
 (1750,-78,85,160,158,153,149,141,123,68),
 (1758,-78,84,158,157,154,149,142,125,68),    # forehead five-plane transition
 (1768,-76,84,155,154,152,146,139,124,67),
 (1779,-74,84,153,151,149,143,136,120,67),
 (1790,-71,83,149,148,145,140,131,116,65),    # hairline / vault
 (1804,-65,80,142,141,138,132,122,105,58),
 (1818,-57,74,133,132,128,121,107,92,49),
 (1832,-45,65,119,117,111,101,85,60,37),
 (1845,-28,53, 98, 96, 89, 76,54,38,25),
 (1855,-7,34, 80, 76, 63, 53,38,33,26),
 (1860,15,12, 52, 50, 45, 39,34,31,29),   # vertex/crown
 (1861,26,3,  37, 36, 34, 33,31,30,30),
]
YMM=[0.,12.,21.,33.,45.,59.,72.]
def g(x,x0,w):return exp(-((x-x0)/w)**2)
def hermit(X,V,x):
 i=next((i for i in range(len(X)-1) if x<=X[i+1]),len(X)-2)
 x0,z0=X[i],V[i];x1,z1=X[i+1],V[i+1]
 u=max(0.,min(1.,(x-x0)/(x1-x0)))
 il=max(0,i-1);ir=min(len(X)-1,i+2)
 m0=(z1-V[il])*(x1-x0)/(x1-X[il]);m1=(V[ir]-z0)*(x1-x0)/(X[ir]-x0)
 return (2*u*u*u-3*u*u+1)*z0+(u*u*u-2*u*u+u)*m0+(-2*u*u*u+3*u*u)*z1+(u*u*u-u*u)*m1
heights=[p[0] for p in STATIONS]
columns=list(zip(*STATIONS))
def point(height,t):
 # A seam at the occiput. NO seam on centerface, lips, nose or forehead.
 back,w,*ps=[hermit(heights,col,height) for col in columns[1:]]
 w=max(2.5,w - 10.1*g(height,1606,27)-3.4*g(height,1632,26))
 sign=1 if sin(t)>=0 else -1
 lateral=w*abs(sin(t))
 side=(back+.45*(ps[0]-back)+4*g(height,1692,52))
 if cos(t)>=0:
  samples=[(y,z) for y,z in zip(YMM,ps) if y < w-1.5]
  keys,vals=zip(*samples, (w,side))
  phase=[asin(y/w) for y in keys]
  x=hermit(phase,vals,asin(lateral/w))
 else:
  x=side+(back-side)*abs(cos(t))**.81+16.5*g(height,1595,24)*abs(cos(t))**1.5
 # Three anisotropic displacements to put physical character into the mass.
 # Zygomatic shelf and jaw depth intentionally unequal left/right.
 local=lateral
 if cos(t)>0:
  x+=(2.3 if sign>0 else 1.4)*g(height,1711,20)*g(local,43,11)
  x+= (0.44 if sign>0 else -0.31)*g(height,1742,13)*g(local,28,9)
  x-= 1.22*g(height,1660.8+1.3*cos(local*.18)+sign*.56,1.58)*g(local,9,24)
  x+= 1.19*g(height,1666.0+1.9*g(local,7,3),3.7)*g(local,8,18)
  x+= 1.01*g(height,1656+.63*cos(local*.16),3.2)*g(local,6,20)
  x-= 1.4*g(height,1671,7)*g(local,2,7)             # philtrum depression
  x+= 1.4*g(height,1671,6)*g(local,5.4,2.4)        # philtral columns
  x+= 3.1*g(height,1684,5.0)*g(local,12.7,4.0)     # alar bowls above physical nostrils
  x-= 1.3*g(height,1696,12)*g(local,19,4.5)        # alar-to-cheek transition
  x-= (.75 if sign>0 else 1.4)*g(height,1678,14)*g(local,24,4.5) # nasolabial fold
  x-= 1.9*g(height,1728,7.5)*g(local,34,14)        # soft orbital sockets
  x-= 1.3*g(height,1756+3*cos(local*.15),1.2)*g(local,22,25) # age furrow
  x-= .93*g(height,1767+.065*local,1.0)*g(local,26,20)
  if NEAR:
   # Left masseter works harder in this expression; skin is compressed into
   # the cheek corner instead of the two arcs being exact mirrors.
   x+=(1.31 if sign>0 else .60)*g(height,1644,18)*g(local,55,14)
   x-= (1.18 if sign>0 else 1.86)*g(height,1668,14)*g(local,43,9)
   x+=(1.88 if sign>0 else 1.17)*g(height,1703,24)*g(local,48,13)
   x+=(.91 if sign>0 else 1.45)*g(height,1742+sign*1.1,7)*g(local,28,12)
   outer=g(local,22.0,6.1)
   x-= .93*g(height,1661.4+sign*1.19,3.8)*outer
   x+= 1.75*g(height,1654.7+sign*.49,3.1)*g(local,8.0,17.0)
 z=1.429 + (height-1587)*.000927
 return .131 + (x-151)*.000905,sign*lateral*.00093+.0011*g(height,1658,17),z
def body_levels(nrows):
 # More ridge samples in the real face than in scalp and neck.
 if nrows is None:return heights
 return [heights[round((len(heights)-1)*i/(nrows-1))] for i in range(nrows)]
def section_at(y):
 return 1587+(y-1.429)/.000927
def front(y,z):
 h=section_at(z)
 w=max(2.5,hermit(heights,columns[2],h) - 10.1*g(h,1606,27)-3.4*g(h,1632,26))
 return point(h,asin(min(.999,abs(y)/(.00093*w)))*(1 if y>=0 else -1))[0]
def sockets():
 # On the new skull these are in the measured tarsal plane rather than
 # guesses based on the old sculpt's center.
 for sign in (-1,1):
  y=sign*.033; z=1.559 + .0013*sign
  x=front(y,z)
  dxdy=(front(y+.003,z)-front(y-.003,z))/.006
  # Local skin normal points forward and outward across the cheek.
  turn=degrees(atan2(-dxdy,1.))
  yield (x,y,z,turn,sign)
def emit_face(fmt,assign,far,mobile):
 radial=30 if far else 72 if mobile else 100
 rows=body_levels(18 if far else 31 if mobile else None)
 contours=[(point(t,0.)[2],[point(t,pi+j*2*pi/radial)[:2] for j in range(radial)]) for t in rows]
 paint="face"
 groom=f"loft({fmt(contours)})"
 if not far:
  for x,y,z,turn,s in sockets():
   # Actual open eye sockets cut from the measured single head solid.
   # The bridge is integral, with no side-by-side sculpt data or imported scan.
   tool=f"rot(scale(sphere(1,segs=22,rings=14),.020,.0165,.0067),0,0,{turn:.5f})"
   at=(x+.003,y,z-.0005)
   groom+=f" | cut({tool},at={fmt(at)})"
  for side in (-1,1):
   yy=side*.0130; zz=1.5163
   xx=front(yy,zz)+.0017
   tool=f"rot(scale(sphere(1,segs=16,rings=12),.0056,.0048,.0027),0,-20,{side*16})"
   groom+=f" | cut({tool},at={fmt((xx,yy,zz))})"
 assign("head__carved_face",groom,paint,167)
