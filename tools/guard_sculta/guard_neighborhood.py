"""Model a layered urban service district surrounding the guard shift.
Reuses existing licensed brick/concrete PBR sets, with true facade surrounds,
recessed glazing, lintels, cornices, gables, shop awnings and streets.
All geometries outside the established playable perimeter; metre-scale.
"""
from pathlib import Path
existing=Path("tools/guard_sculta/rear_yard_extensions.py").read_text()
prefix=existing[:existing.index("# Keep new site outside")]
prefix=prefix.replace("SOURCE/(maps+'_'+suffix+'.png')","A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')")
exec(compile(prefix,"neighborhood-material-and-construction.py","exec"))
# Separate muted residential paint, roof, pavement. Glazed openings read as
# coherent alternating occupied/story-window rhythms.
materials.update({
 'cream':mat('Ochre mineral render',(.63,.54,.39),maps='rear_concrete'),
 'slate':mat('Cool mineral render',(.42,.49,.52),maps='rear_concrete'),
 'warm':mat('Muted red painted masonry',(.49,.30,.23),maps='rear_brick'),
 'windowlit':mat('Distant amber residential glass',(.64,.45,.25),.42),
 'roadline':mat('Worn ivory road marking',(.52,.51,.44)),
 'awning':mat('Weathered dark blue awning',(.20,.29,.34)),
})
# Rectangular planar near/far geometry is authored using a small six-face
# planar panel rather than thick bevels at dozens of distant windows.
def panel(k,verts):direct(k,verts,[(0,1,2,3)])
def block(k,x,y,z,w,h,d):
 v=[(x+sx*w/2,y+sy*h/2,z+sz*d/2) for sy in [-1,1] for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 direct(k,v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def fpanel(k,x,z,y,w,h,ang,depth=0.):
 # facade-local cross/normal transform
 nz=math.cos(ang);nx=math.sin(ang);tx=nz;tz=-nx
 panel(k,[(x+tx*u+nx*depth,yy,z+tz*u+nz*depth)for u,yy in [(-w/2,y-h/2),(w/2,y-h/2),(w/2,y+h/2),(-w/2,y+h/2)]])
def window2(x,z,y,w,h,a,seed,lit=False):
 fpanel('black',x,z,y,w+.12,h+.12,a,.018)
 fpanel('windowlit' if lit else 'glass2' if seed%3==0 else 'glass',x,z,y,w-.09,h-.09,a,.036)
 nx=math.sin(a);nz=math.cos(a);tx=nz;tz=-nx
 fpanel('trim',x,z,y-h/2-.06,w+.25,.13,a,.065)
 fpanel('steel',x,z,y,.038,h,a,.056)
 fpanel('steel',x,z,y+.12,w,.036,a,.056)
 for dx in [-w/2,w/2]:
  fpanel('trim',x+tx*dx,z+tz*dx,y,.055,h,a,.055)
 fpanel('trim',x,z,y+h/2+.065,w+.18,.115,a,.058)
def building(x,z,w,d,stories,k,roofing,shop=False):
 h=stories*2.7
 block(k,x,h/2,z,w,h,d)
 block('darkcon',x,.35,z,w+.08,.70,d+.08)
 block('trim',x,h-.15,z,w+.25,.22,d+.25)
 if roofing=='gable':
  v=[(x-w/2-.25,h,z-d/2-.2),(x+w/2+.25,h,z-d/2-.2),(x+w/2+.25,h,z+d/2+.2),(x-w/2-.25,h,z+d/2+.2),
     (x,h+1.25,z-d/2-.2),(x,h+1.25,z+d/2+.2)]
  direct('roof',v,[(0,4,5,3),(4,1,2,5),(0,1,4),(3,5,2)])
 else:
  block('roofedge',x,h+.07,z,w+.30,.14,d+.28)
  for xx in [-w*.32,w*.31]:
   block('brick',x+xx,h+.52,z-.2,.40,.96,.58)
   block('roofedge',x+xx,h+1.02,z-.2,.62,.13,.78)
 for a in [0.,math.pi/2,math.pi,-math.pi/2]:
  tx=math.cos(a);tz=-math.sin(a);nx=math.sin(a);nz=math.cos(a)
  width=w if abs(nz)>.5 else d
  depth=d if abs(nz)>.5 else w
  fx=x+nx*depth/2;fz=z+nz*depth/2
  bays=max(2,int(width/2.5));step=width/bays
  for floor in range(stories):
   yy=1.45+2.7*floor
   if floor>0:fpanel('trim',fx,fz,2.7*floor+.03,width+.14,.105,a,.035)
   for i in range(bays):
    u=-width/2+(i+.5)*step
    xx=fx+tx*u;zz=fz+tz*u
    if floor==0 and i==bays//2 and shop:
     fpanel('black',xx,zz,1.08,1.16,2.16,a,.045)
     fpanel('wood',xx,zz,1.05,1.,2.08,a,.065)
     fpanel('glass',xx,zz,1.53,.81,.76,a,.085)
     fpanel('trim',xx,zz,2.35,2.1,.38,a,.10)
     # a solid angled canopy and trim.
     pts=[(xx+u0*tx+dep*nx,yy0,zz+u0*tz+dep*nz)for u0,dep,yy0 in [(-1.1,.04,2.61),(1.1,.04,2.61),(1.1,.86,2.34),(-1.1,.86,2.34)]]
     direct('awning',pts,[(0,1,2,3),(3,2,1,0)])
    else:window2(xx,zz,yy,min(1.35,step*.73),1.38,a,i+floor+stories,(i*17+floor*7+int(x+z))%13==0)
  # vertical corner pilasters and drain pipe shading geometry
  for dx in [-width/2+.12,width/2-.12]:fpanel('trim',fx+tx*dx,fz+tz*dx,h/2,.19,h,a,.045)
# Cloud-visible ground is a coherent district, not an abrupt map edge.
zone='Ground continuity'
block('earth',0,-.165,-6,140,.18,142)
def road(x,z,w,d):
 block('asphalt',x,-.071,z,w,.06,d)
 # lane separators only in believable streets, not in side yards.
 if w>d:
  for i in range(int(w/4.5)):block('roadline',x-w/2+2+i*4.5,-.036,z,2.4,.008,.075)
 else:
  for i in range(int(d/4.5)):block('roadline',x,-.036,z-d/2+2+i*4.5,.075,.008,2.4)
def sidewalk(x,z,w,d):
 block('concrete',x,-.010,z,w,.12,d)
# North: continuation of the original street immediately behind walkers;
# in-depth second row beyond a cross street and varied rooftops.
zone='Northern continuation, pavement and blocks'
road(0,-21.65,120,5.9);sidewalk(0,-25.1,120,1.15)
road(0,-39.8,120,6.1);sidewalk(0,-36.0,119,1.25);sidewalk(0,-43.7,119,1.2)
for x,z,w,d,n,k,r,shop in [(-25,-29,12,8,3,'cream','gable',True),(-42,-30,14,9,4,'brick','flat',True),(27,-29,11,8,3,'warm','gable',True),(43,-30,15,9,4,'slate','flat',True),(-48,-50,13,9,5,'slate','flat',False),(-30,-50,14,9,4,'warm','flat',False),(-10,-50,16,10,5,'cream','flat',False),(10,-50,14,10,4,'brick','gable',False),(30,-50,15,10,5,'slate','flat',False),(48,-51,14,11,4,'cream','flat',False)]:
 building(x,z,w,d,n,k,r,shop)
for x in [-35,-19,18,35]:tree(x,-24.5,4.4)
# Side/back rows: locate around previous depot complexes, preserve near
# courtyard/van travel and established perimeter entirely.
for side in [-1,1]:
 zone='West district' if side<0 else 'East district'
 x=side*25.8
 road(x,-2,6.6,64);sidewalk(side*21.6,-2,1.2,64);sidewalk(side*30,-2,1.2,64)
 for idx,z in enumerate([-14.,1.,16.,31.]):
  building(side*(35.+(idx%2)*2),z,9.5+idx%2,11.4,3+(idx+int(side>0))%2,['warm','cream','slate','brick'][idx],'gable' if idx%2==0 else 'flat',idx%2==0)
 for z in [-22,-7,8,23,37]:tree(side*29.7,z,5.2)
 # Distant row, low silhouette with street gaps and different heights.
 for idx,z in enumerate([-18.,2.,22.,42.]):
  building(side*52,z,13,13,4+idx%2,['slate','brick','cream','warm'][idx],'flat',False)
zone='Southern residential street'
road(0,23,53,6.4);sidewalk(0,19.1,54,1.3);sidewalk(0,26.9,54,1.3)
for idx,x in enumerate([-21.,-7.,8.,22.]):
 building(x,33.2,11.5,8.5,3+idx%2,['cream','brick','slate','warm'][idx],'gable' if idx%2 else 'flat',idx in [1,2])
for idx,x in enumerate([-42.,-20,2.,23.,44.]):
 building(x,52.,14.5,11.,4+idx%2,['warm','cream','brick','slate','cream'][idx],'flat',False)
for x in [-24,-10,4,17,29]:tree(x,27.7,4.9)
# Third depth layer of joined perimeter townhouses, not a featureless wall:
# contiguous terraced buildings of variable roof height and separate openings
# close accidental aligned sightlines through the two nearer city blocks.
# At 50–70m only the inward facades need visible geometric window mullions;
# individual return walls, roofs, lintels and cornices remain real geometry.
def terrace(x,z,w,d,n,a,k,roofing):
 h=n*2.7
 block(k,x,h/2,z,w,h,d)
 block('darkcon',x,.26,z,w+.02,.52,d+.02)
 block('trim',x,h-.10,z,w+.11,.20,d+.13)
 if roofing:
  # Raised roof parapet and slightly sloped roof meshes.
  v=[(x-w/2,h,z-d/2),(x+w/2,h,z-d/2),(x+w/2,h,z+d/2),(x-w/2,h,z+d/2),(x,h+.85,z-d/2),(x,h+.85,z+d/2)]
  direct('roof',v,[(0,4,5,3),(4,1,2,5),(0,1,4),(3,5,2)])
 else:
  block('roofedge',x,h+.10,z,w+.11,.20,d+.13)
 tx=math.cos(a);tz=-math.sin(a);nx=math.sin(a);nz=math.cos(a)
 width=w if abs(nz)>.5 else d
 depth=d if abs(nz)>.5 else w
 fx=x+nx*depth/2;fz=z+nz*depth/2
 bays=max(2,int(width/3.2))
 for j in range(n):
  yy=1.44+2.7*j
  for i in range(bays):
   u=-width/2+(i+.5)*width/bays
   xx=fx+tx*u;zz=fz+tz*u
   window2(xx,zz,yy,1.30,1.43,a,i+j,(i*13+j*3+int(x+z))%17==0)
  if j>0:fpanel('trim',fx,fz,2.7*j,width,.085,a,.035)
 for dx in [-width/2+.11,width/2-.11]:fpanel('trim',fx+tx*dx,fz+tz*dx,h/2,.12,h,a,.045)
for side in [-1,1]:
 zone='Far north skyline' if side<0 else 'Far south skyline'
 z=-65. if side<0 else 61.
 for i in range(10):
  # Adjoining party walls, offset fronts, and varied roofline. This is a
  # terrace row across the far side of the street, not a uniform wall.
  x=-63.+14*i;zz=z+(i%3)*.65
  terrace(x,zz,14.05,6.7,3+(i*3+int(side>0))%3+(i%2),0. if side<0 else math.pi,['brick','cream','slate','warm'][i%4],i%3==0)
for side in [-1,1]:
 zone='Far west skyline' if side<0 else 'Far east skyline'
 for i in range(8):
  z=-50.+14*i
  terrace(side*(65.+(i%3)*.36),z,6.8,14.05,3+(i+int(side>0))%3,math.pi/2 if side<0 else -math.pi/2,['cream','warm','slate','brick'][i%4],i%3==0)
# Real pole luminaires and curb furniture; no added Omni/Spot shadows.
for x,z in [(-18,-24),(18,-24),(-31,-24),(31,-24),(-29,4),(29,4),(-29,19),(29,19),(-14,27),(14,27)]:
 bar('steel',(x,.05,z),(x,4.5,z),.055,7)
 bar('steel',(x,4.5,z),(x+.65,4.66,z),.045,7)
 block('roofedge',x+.70,4.64,z,.48,.13,.21)
 block('windowlit',x+.70,4.56,z,.39,.027,.16)
# Export actual material batched meshes. Near boundary remains entirely intact.
tail=existing[existing.index("# Each zone/material"):].replace("A/'rear_yard_extensions.glb'","A.parent/'keeper-neighborhood.glb'")
exec(compile(tail,"neighborhood-export-construction.py","exec"))
