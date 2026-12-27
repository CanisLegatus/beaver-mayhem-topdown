"""Small inhabited B1 commons, shell archive, hatchery and gate alcoves."""
from pathlib import Path
lines=Path(__file__).with_name('build_fitout.py').read_text()
exec(lines.split('# A separate structural')[0])
TAU=math.tau
jade=mat('dull marine glass',(.085,.207,.194),.50)
muc=mat('subdued tidal amber',(.45,.25,.085),.49,0,.19)
silver=mat('salt-coated coldworked metal',(.26,.35,.32),.58,.42)
def shell(name,x,z,y,p,scale=1.):
 verts=[];uv=[];sides=10
 for i in range(31):
  d=i/30.;a=d*2.7*math.pi;r=scale*(.016+.102*d);k=scale*(.009+.028*d)
  for j in range(sides):
   u=TAU*j/sides
   rr=r+math.cos(u)*k*(1.+.10*math.cos(a*4.))
   verts.append((x+rr*math.cos(a),-(z+rr*math.sin(a)),y+math.sin(u)*k+.024*d))
   uv.append((d,float(j)/sides))
 faces=[]
 for i in range(30):
  for j in range(sides):
   faces.append((i*sides+j,i*sides+(j+1)%sides,(i+1)*sides+(j+1)%sides,(i+1)*sides+j))
 a=bpy.data.meshes.new(name);a.from_pydata(verts,[],faces);a.materials.append(p)
 o=bpy.data.objects.new(name,a);bpy.context.collection.objects.link(o)
 for poly in a.polygons:poly.use_smooth=True
def relic_table(x,z,w,d):
 box('wet basalt leg keyed to substrate',x,z,.44,w*.39,d*.30,.83,basalt2,.035)
 box('rough stone tabletop worn edges',x,z,.87,w,d,.19,basalt,.049)
 for i in range(5):shell('family fossil seal',x-.39+i*.18,z-.24,.97,bone,.62)
def alcove_back():
 box('sea-smoothed basalt core',0,2.52,1.08,4.96,.29,2.16,basalt,.061)
 for i in range(5):
  x=(i-2)*.82
  box('basalt recess shade panel',x,2.351,1.31,.68,.069,1.29,basalt2,.041)
  for s in [-1,1]:
   box('carved recess fragmented pilaster',x+s*.37,2.322,1.30,.111,.16,1.53,bone,.025)
  curve('barrel-arch edge of display recess',[(x-.37,2.307,1.92),(x-.22,2.302,2.11),(x+.22,2.302,2.11),(x+.37,2.307,1.92)],.045,bone)
  box('archive basalt low shelf',x,2.31,.55,.69,.36,.15,basalt2,.029)
  shell('carefully stored ancestral shell',x+.04,2.18,.68,bone,.92+float(i%2)*.11)
  curve('old pictograph line',[(x-.14,2.277,1.29),(x+.05,2.286,1.45),(x+.19,2.274,1.30)],.022,bone)
def seat(x,z,angled=0.):
 a=box('deep rock bench with lichened edge',x,z,.30,.71,.46,.54,basalt2,.064);a.rotation_euler.z=angled
 a=box('traveller woven leather mat',x,z,.592,.63,.40,.058,robe_mat,.025);a.rotation_euler.z=angled
robe_mat=mat('salt-worn wrapping leather',(.18,.12,.074),.85)
for role in ['records','commons','hatchery','guard']:
 alcove_back()
 if role=='records':
  for x in [-1.34,1.22]:
   relic_table(x,.41,1.53,1.07);seat(x,-.62)
   for j in range(3):
    q=x-.54+j*.50
    box('fragment of inscribed slate',q,.56,1.019,.31,.162,.13,jade,.022)
    for dz in [-.04,.04]:curve('bone record cut',[(q-.104,.56+dz,1.093),(q-.012,.602+dz,1.093),(q+.109,.555+dz,1.093)],.009,pearl if 'pearl' in globals() else bone)
 elif role=='commons':
  relic_table(0,.66,2.13,1.53)
  for x in [-1.2,0,1.2]:seat(x,-.52)
  for x in [-1.56,1.56]:seat(x,.88,math.pi*.5)
  for j in range(6):
   a=TAU*j/6
   cyl('shaped council oath seal',.55*math.cos(a),.66+.48*math.sin(a),1.011,.089,.092,[muc,jade,bone][j%3],12)
 else:
  for x in [-1.28,1.29]:
   cyl('rock-cut brine vessel',x,.26,.42,.55,.82,basalt2,18)
   cyl('saltwater visible pool',x,.26,.819,.49,.037,jade,22)
   for i in range(3):shell('living shell brood',x-.24+i*.22,.29,.86 if role=='hatchery' else .887,bone if i%2 else jade,.82)
   for j in [-1,1]:curve('mouth-ground iron siphon tubing',[(x+j*.48,.30,.333),(x+j*.62,.51,.41),(x+j*.60,.80,1.03),(x+j*.43,.89,1.13)],.039,silver)
   if role=='guard':
    for z in [.84,1.21,1.58]:
     cyl('salt dried shell lamp',x,z,.792,.084,.173,muc,14)
  seat(0,-1.34)
 for s in [-1,1]:
  cyl('handmade braided tide lantern base',s*2.21,-.91,.29,.26,.55,basalt2,14)
  cyl('tinted lantern lens shell',s*2.21,-.91,.71,.116,.22,muc,12)
  for a in range(6):
   k=TAU*a/6
   curve('beaten bronze wick guard',[(s*2.21+.135*math.cos(k),-.91+.135*math.sin(k),.61),(s*2.21+.164*math.cos(k),-.91+.164*math.sin(k),.78),(s*2.21+.080*math.cos(k),-.91+.080*math.sin(k),.88)],.014,silver)
 save('tide-'+role)
