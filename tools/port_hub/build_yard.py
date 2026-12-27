"""Authored quay, loading sheds and moored fish tender for the Harbor site."""
from pathlib import Path
src=Path(__file__).with_name('build_exterior.py').read_text()
exec(src.split('# Foundation, approach')[0])
iron_dock=mat('tar-oiled mooring steel',(.072,.086,.084),.53,.39)
grout=mat('weathered paving aggregate',(.24,.23,.18),.75)
navy=mat('aged navy boat enamel',(.069,.164,.19),.35,.17)
hull_red=mat('red dock-boat antifouling',(.28,.071,.044),.67)
foam=mat('aged chalk wheelhouse enamel',(.50,.505,.43),.67)
gear=mat('safety ochre crane paint',(.59,.29,.035),.53)
wetwood=mat('wet grain dock timber',(.210,.151,.093),.79)
def boat(cx,cz,scale):
 # Closed cross-sectional steel shell, separate wheelhouse and spar hardware.
 section=[(-4.4,.04,.90),(-3.85,1.05,.63),(-2.0,1.50,.52),(0,1.57,.49),(2.3,1.52,.46),(4.1,1.43,.49)]
 verts=[]
 for zz,w,up in section:
  for x,y in [(-w,up),(-w*.86,.06),(-w*.49,-.41),(w*.49,-.41),(w*.86,.06),(w,up)]:
   verts.append((cx+x*scale,-(cz+zz*scale),y*scale))
 faces=[]
 for i in range(len(section)-1):
  for j in range(6):faces.append((i*6+j,i*6+(j+1)%6,(i+1)*6+(j+1)%6,(i+1)*6+j))
 faces.extend([tuple(reversed(range(6))),tuple(range((len(section)-1)*6,len(section)*6))])
 mesh=bpy.data.meshes.new('riveted fish tender hull');mesh.from_pydata(verts,[],faces);mesh.materials.append(navy);mesh.materials.append(hull_red);mesh.materials.append(wetwood)
 for i,p in enumerate(mesh.polygons):p.material_index=2 if i%6==5 else 1 if i%6 in (1,2,3) else 0
 o=bpy.data.objects.new('moored steel displacement hull',mesh);bpy.context.collection.objects.link(o)
 box('wheelhouse shell',cx,cz-1.10*scale,1.36*scale,2.13*scale,2.46*scale,1.52*scale,foam,.09)
 box('slightly overhanging shell cap',cx,cz-1.13*scale,2.18*scale,2.32*scale,2.78*scale,.19*scale,navy,.073)
 for dx in [-.67,0,.67]:
  box('rubber gasket mounted wheelhouse glass',cx+dx*scale,cz-2.37*scale,1.69*scale,.52*scale,.09,.58*scale,night,.038)
  box('rubber gasket mounted wheelhouse backlit pane',cx+dx*scale,cz+.16*scale,1.69*scale,.52*scale,.09,.56*scale,glasses[0],.035)
 for dx in [-1,1]:
  for h in [-.63,-1.69]:box('side pilothouse latent glass',cx+dx*1.08*scale,cz+h*scale,1.69*scale,.045,.58*scale,.56*scale,night,.023)
  for zz in [-3.61,-2.62,-.51,1.18,2.64,3.83]:
   cyl('knuckled deck railing',cx+dx*1.18*scale,cz+zz*scale,.96*scale,.037*scale,.78*scale,iron_dock,10)
  curve('tender protective rail',[(cx+dx*.27*scale,cz-4.12*scale,1.36*scale),(cx+dx*1.05*scale,cz-2.85*scale,1.31*scale),(cx+dx*1.40*scale,cz-.41*scale,1.33*scale),(cx+dx*1.24*scale,cz+3.89*scale,1.36*scale)],.036*scale,iron_dock)
 cyl('fishing tender mast',cx,cz-1.38*scale,3.10*scale,.058,2.20*scale,riveted if "riveted" in globals() else brass,12)
 for x0 in [-.90,.90]:curve('radar yardarm guy',[(cx+x0*scale,cz-.26*scale,.77*scale),(cx,cz-1.38*scale,4.12*scale)],.014,iron_dock)
 curve('aft sorting gear boom',[(cx,cz-1.48*scale,3.68*scale),(cx+.15*scale,cz+1.50*scale,2.68*scale),(cx+.22*scale,cz+1.62*scale,.78*scale)],.033,iron_dock)
 for j in range(3):box('stacked covered fish lug',cx+(.64 if j%2 else -.55)*scale,cz+(.51+j*.68)*scale,.74*scale,.63*scale,.51*scale,.48*scale,teal,.032)
# Local coordinates reference standalone quay at z -11 to -23 / waterline -.96.
for sign in [-1,1]:
 # Full flanking pier platforms. Open water slips divide independent wharves.
 x=sign*9.5
 box('massive tidal quay face',x,-25.,-.69,5.6,31.0,1.28,stone if "stone" in globals() else sand,.081)
 box('wet masonry coping fascia',x,-25.,-.12,5.85,31.14,.18,shadow,.048)
 for i in range(17):
  z=-10.-i*1.86
  box('cross-quay ashlar seam',x,z,-.022,5.72,.026,.057,grout)
  for dx in [-2.49,2.49]:
   cyl('mooring bollard with head',x+dx,z,.23,.125,.51,iron_dock)
   cyl('doubled cap at bollard shoulder',x+dx,z,.48,.151,.075,iron_dock)
  if i%4==0:
   p=x+2.53*sign
   cyl('marina pole foot',p,z,.18,.17,.37,iron_dock)
   cyl('weathered pole shaft',p,z,1.98,.075,3.42,iron_dock)
   curve('hooded lamp neck',[(p,z,3.58),(p-.37*sign,z,3.62),(p-.64*sign,z,3.43)],.062,iron_dock)
   cyl('opal downlight',p-.64*sign,z,3.40,.201,.19,amber if "amber" in globals() else frost)
 for z in [-9.2,-17.4]:
  box('saltweathered cargo shed at quay head',x,z,2.12,4.23,5.31,4.18,brick,.087)
  hip('small dock warehouse standing-copper hips',x,z,4.14,4.57,5.61,.91,copper)
  fenestration(x-.69,z-2.693,2.68,1.22,1.12,-1.,False)
  box('shed freight door',x+.81,z-2.70,1.03,1.36,.17,2.06,navy,.048)
 for j in range(7):
  z=-24-j*1.78
  for k in range(2 if j%2==0 else 1):
   box('stacked hooped fish crate',x+(.41 if j%2 else -.57),z,.25+k*.47,1.12,.87,.46,[oak,rust,teal][(j+k)%3],.038)
   for a in [-.36,.36]:box('strap around fish crate',x+a+(.41 if j%2 else -.57),z,.487+k*.47,.056,.884,.018,brass,.004)
 # Lattice lifting gantry, modeled cable and locking spreader.
 cx=x+1.28*sign;z=-31.7
 for dx in [-1,1]:
  for dz in [-.99,.99]:
   curve('inclined riveted crane leg',[(cx+dx*1.04,z+dz,.0),(cx+dx*.68,z+dz*.60,4.1),(cx,z+dz*.27,6.65)],.117,gear)
 curve('working crane jib with suspension',[(cx,z,6.56),(cx-sign*3.48,z,7.22),(cx-sign*6.28,z,6.94)],.117,gear)
 curve('gantry lifting cable',[(cx-sign*5.55,z,6.95),(cx-sign*5.55,z,2.13)],.024,iron_dock)
 box('gantry load-lifting hook block',cx-sign*5.55,z,2.11,.26,.34,.33,iron_dock,.038)
 # Dock traffic apron and breakwater foundations, no out-of-world black drop.
 box('larger shelf dockboard quay apron',sign*15.3,-4.41,-.40,13.43,28.75,.78,grout,.034)
 for j in range(14):
  zz=-39.7-j*1.79
  box('quarry stone breakwater armor block',sign*(12.5+j*.33),zz,-.42,3.07,2.38,1.74,shadow,.075)
save('harbor-yard')
