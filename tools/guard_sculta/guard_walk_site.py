"""Model the playable side service paths with the existing licensed material
library and authored chamfered/pipe/mortar construction. No visual collider boxes.
Run Blender in the root of the repository, after approved guard rear yard."""
from pathlib import Path
existing=Path("tools/guard_sculta/rear_yard_extensions.py").read_text()
# Execute modeling functions only, preserving all established external meshes.
prefix=existing[:existing.index("# Keep new site outside")]
prefix=prefix.replace("SOURCE/(maps+'_'+suffix+'.png')","A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')")
exec(compile(prefix,"rear-yard-material-and-construction.py","exec"))
zone="Booth wrapped flagstone access"
# This actual surface spans the old front paving to the rear apron; existing
# door path and all other yard objects remain where they were authored.
for s in [-1,1]:
 for i in range(13):
  z=-6.93+i*.43
  for j in range(3):
   x=s*(1.68+j*.52+.26)
   slab('concrete',x,-.011,z,.504,.069,.421)
 # thin gravel shoulder and physical edging, below foot clearance
 for i in range(10):
  slab('darkcon',s*3.59,.015,-6.82+i*.55,.16,.085,.536)
 # Utilities outside the route: old metal pipe and ground supports.
 for y in [.14,.27]:
  bar('steel',(s*4.15,y,-5.85),(s*4.15,y,-2.16),.036,10)
 for z in [-5.62,-4.05,-2.45]:
  slab('concrete',s*4.15,.048,z,.40,.130,.27)
  for y in [.14,.27]:
   bar('rust',(s*4.15-.04,y,z-.067),(s*4.15+.04,y,z+.067),.043,8)
 # Detail enough to read up close: secured perimeter, worn rails, wire.
 for z in [-6.25,-4.90,-3.55,-2.20]:
  x=s*6.92
  box('concrete',x,.18,z,.34,.36,.33,.024)
  bar('roofedge',(x,.34,z),(x,1.97,z),.059,8)
  for u in [.46,1.70]:bar('steel',(x,u,z),(x,u,z+1.35),.022,8)
  for j in range(7):
   zz=z+j*.19
   bar('steel',(x,.51,zz),(x,1.64,zz+.31),.008,6)
   bar('steel',(x,1.64,zz),(x,.51,zz+.31),.008,6)
 # A wind-fallen loading pallet, brick ledge/planter and clusters of grass.
 for i in range(7):
  box('wood',s*4.63,.133,-3.02+i*.16,.73,.081,.142,.008)
 for z in [-2.94,-2.04]:
  box('wood',s*4.63,.060,z,.64,.12,.105,.008)
 for zz in [-5.40,-4.62,-3.90]:
  box('brick',s*5.61,.10,zz,.28,.20,.64,.025)
  for i in range(10):
   dx=R.uniform(-.13,.13);dz=R.uniform(-.27,.27)
   direct('leaves',[(s*5.60+dx-.018,.18,zz+dz),(s*5.60+dx+.018,.18,zz+dz),(s*5.60+dx+.071,.25+R.random()*.15,zz+dz+.05)],[(0,1,2)])
# Wide rear shoulder and small inset drain, leaving real doorway clear.
for x in [-2.95,-2.40,-1.85,1.85,2.4,2.95]:
 slab('concrete',x,-.018,-.93,.535,.062,.61)
for i in range(7):bar('steel',(-2.87+i*.036,.013,-1.22),(-2.87+i*.036,.013,-.97),.009,6)
# Long peripheral roof/fence view gains street furniture without cutting the
# existing courier sweep or brightening the accepted desk composition.
for side in [-1,1]:
 zone='Walkside spare industrial details '+str(side)
 z=-6.05;x=side*5.7
 box('darkcon',x,.085,z,.74,.17,.72,.020)
 for h in [.14,.30,.46]:
  box('brick',x,h,z,.56,.14,.56,.012)
 box('concrete',x,.61,z,.78,.105,.73,.024)
 for y in [.77,1.95]:bar('steel',(x,y,z),(x,y+.10,z),.095,10)
 bar('roofedge',(x,.66,z),(x,2.0,z),.041,12)
 for y in [.97,1.33,1.71]:bar('steel',(x,y,z),(x+.032,y,z),.067,10)
# Make the walk boundary visible: closed mesh gates bridge the two old
# open front fence spans; the rear service fence stands behind all vehicle paths.
for x0,x1,z in [(-6.80,-2.80,-18.68),(2.80,6.80,-18.68),(-7.75,7.75,5.63)]:
 zone='Walkable service perimeter '+str(x0)+' '+str(z)
 span=x1-x0
 for i in range(math.ceil(span/1.48)+1):
  x=x0+min(span,i*1.48)
  box('concrete',x,.13,z,.16,.26,.20,.012)
  bar('steel',(x,.18,z),(x,1.78,z),.038,10)
 for y in [.40,1.67]:
  bar('roofedge',(x0,y,z),(x1,y,z),.028,8)
 for i in range(int(span/.21)+1):
  x=x0+i*.21
  if x+.18>x1:continue
  bar('steel',(x,.41,z),(x+.18,1.64,z),.007,6)
  bar('steel',(x,1.64,z),(x+.18,.42,z),.007,6)
 # The plates and latch are actual small solids anchored to the gate.
 for x in [x0+.2,x1-.2]:
  box('rust',x,1.01,z-.029,.12,.19,.021,.005)
  for y in [.70,1.28]:
   bar('steel',(x-.048,y,z-.045),(x+.05,y,z-.045),.018,8)
# Distant screen-wings conceal both pedestrian stage entry/exit points.
# The path remains behind the main front yard fence, not inside the playable lane.
for side in [-1,1]:
 zone='Street service gate screens '+str(side)
 x=side*17.05
 slab('concrete',x,-.035,-19.35,3.8,.12,1.3)
 box('brick',x,1.27,-18.95,3.20,2.54,.22,.036)
 box('darkcon',x,.185,-18.81,3.23,.37,.12,.02)
 for dx in [-1.46,1.46]:
  box('brick',x+dx,1.33,-18.89,.36,2.66,.35,.024)
  box('trim',x+dx,2.71,-18.91,.44,.12,.43,.018)
 box('trim',x,2.58,-18.92,3.34,.12,.34,.02)
 box('steel',x,1.60,-18.80,.84,.30,.047,.015)
 for dx in [-.36,.36]:
  bar('steel',(x+dx,1.48,-18.77),(x+dx,1.72,-18.77),.022,8)
# Reuse same explicit material-batched geometry exporter.
tail=existing[existing.index("# Each zone/material"):].replace("A/'rear_yard_extensions.glb'","A.parent/'keeper-walk-site.glb'")
exec(compile(tail,"rear-yard-export-construction.py","exec"))
