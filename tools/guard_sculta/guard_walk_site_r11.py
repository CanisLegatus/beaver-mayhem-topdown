"""Re-author the physical site gate, side paths and rear boundary in R11.
Staff gate geometry is independently named for the live hinge controller.
"""
from pathlib import Path
src=Path('tools/guard_sculta/guard_transfer_yard_r11.py').read_text()
exec(compile(src[:src.index('# FRONT:')],'authored-yard-materials','exec'))
zone='Side flagstone access'
for side in [-1,1]:
 for i in range(13):
  z=-6.93+i*.43
  for j in range(3):
   x=side*(2.94+j*.38+.19)
   slab('concrete',x,-.011,z,.366,.069,.421)
 for i in range(10):slab('darkcon',side*4.19,.015,-6.82+i*.55,.16,.085,.536)
 # Fixed water pipes on their supports, clear of the expanded cabin and path.
 for y in [.14,.27]:bar('steel',(side*4.57,y,-5.85),(side*4.57,y,-2.16),.036,10)
 for z in [-5.62,-4.05,-2.45]:
  slab('concrete',side*4.57,.048,z,.40,.130,.27)
  for y in [.14,.27]:bar('rust',(side*4.53,y,z-.067),(side*4.61,y,z+.067),.043,8)
# Connected front-rear boundary. Real eastern vehicle corridor stays open.
zone='Side extension solid enclosure'
fence_axis(-8,-6.82,-7.75,-1.8);fence_axis(-7.75,-1.8,-7.75,5.63)
fence_axis(8,-6.82,7.75,-1.8);fence_axis(7.75,-1.8,7.75,3.10)
# Actual staff gate at x4.54…5.76, no fixed metal reparented.
# Its hinge and handle remain clearly legible at real geometry scale.
# Fixed jambs are the end posts of the front enclosure, no duplicates.
zone='Guard gate leaf'
# independent leaf solid corrugation, vertical stiles and rails
x0,x1,z=4.56,5.76,-18.68
for i in range(7):
 a=x0+(x1-x0)*i/7;b=x0+(x1-x0)*(i+1)/7
 v=[(a,.20,z),(a+.025,.20,z+.018),(b-.025,.20,z+.018),(b,.20,z),
    (a,1.82,z),(a+.025,1.82,z+.018),(b-.025,1.82,z+.018),(b,1.82,z)]
 v=v+[(xx,yy,zz-.016)for xx,yy,zz in v]
 fs=[(j,j+1,j+5,j+4)for j in range(3)]+[(j+12,j+13,j+9,j+8)for j in range(3)]
 for j in range(3):fs.extend([(j,j+8,j+9,j+1),(j+4,j+5,j+13,j+12)])
 fs.extend([(0,4,12,8),(3,11,15,7)])
 direct('teal' if i%4 else 'teal2',v,fs)
for x in [x0+.025,x1-.025]:bar('steel',(x,.18,z),(x,1.85,z),.027,8)
for y in [.19,1.83]:bar('steel',(x0,y,z),(x1,y,z),.026,8)
for y in [.37,1.57]:bar('zinc',(x1-.06,y-.05,z),(x1-.06,y+.05,z),.027,10)
for face in [-1,1]:
 box('steel',x0+.14,.99,z+face*.045,.095,.18,.025,.007)
 bar('zinc',(x0+.09,1.03,z+face*.066),(x0+.20,1.03,z+face*.066),.025,10)
# Rear double service gate is modeled in its open stop position. Actual
# deliveries keep their existing east-side service vehicle swept path.
zone='Rear perimeter solid fence'
fence_axis(-7.75,5.63,-1.53,5.63);fence_axis(1.53,5.63,7.75,5.63)
zone='Rear double gate leaves open'
fence_axis(-1.53,5.63,-2.18,6.94);fence_axis(1.53,5.63,2.18,6.94)
zone='Rear corner planting strips'
for side in [-1,1]:
 for j in range(12):
  planting(side*(2.9+j*.41),5.87+R.random()*.22,80+j,j%3==0,.82)
 for j in range(11):planting(side*(8.06+R.random()*.32),-6.1+j*.68,100+j,j%4==0,.94)
# Distant masonry entry screens retain pedestrian concealment.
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
export('keeper-walk-site.glb')
