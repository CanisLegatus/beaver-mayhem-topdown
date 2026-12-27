import bpy, math, sys
from mathutils import Vector
from math import pi
P=sys.argv[-1]
def mat(n,c,rough=.45,metal=0):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
 return m
def clear():bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def finish(o,n,m,b=0):
 o.name=n;o.data.materials.append(m)
 if b:
  mod=o.modifiers.new('Machined softened edges','BEVEL');mod.width=b;mod.segments=3
  mod=o.modifiers.new('Surface normals','WEIGHTED_NORMAL')
 return o
def box(n,p,s,m,b=.018):
 bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.dimensions=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);return finish(o,n,m,b)
def ell(n,p,s,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,location=p);o=bpy.context.object;o.scale=s
 for f in o.data.polygons:f.use_smooth=True
 return finish(o,n,m)
def tube(n,pts,r,m):
 c=bpy.data.curves.new(n,'CURVE');c.dimensions='3D';c.resolution_u=4;c.bevel_depth=r;c.bevel_resolution=2
 s=c.splines.new('POLY');s.points.add(len(pts)-1)
 for q,p in zip(s.points,pts):q.co=(*p,1)
 o=bpy.data.objects.new(n,c);bpy.context.collection.objects.link(o);o.data.materials.append(m);return o
def export(n):
 bpy.ops.export_scene.gltf(filepath=P+'/'+n+'.glb',export_format='GLB',export_apply=True)
def place(n,x,z,h,w,m):
 box(n,(x,z,h),w,m)
clear()
walnut=mat('Smoked walnut',(.17,.067,.041));milk=mat('Vanilla lacquer',(.61,.43,.27));linen=mat('Oat wall covering',(.22,.116,.14));floor=mat('Warm herringbone oak',(.23,.105,.065));trim=mat('Champagne brass',(.58,.365,.13),.35,.76);night=mat('Midnight velvet',(.046,.025,.070),.81);wine=mat('Bordeaux velvet',(.29,.036,.091),.82);glass=mat('Smoked dressing glass',(.22,.28,.31),.10,.83);lamp=mat('Opal pearl',(.96,.76,.44));cement=mat('Stage graphite',(.051,.051,.068));white=mat('Runway shell',(.56,.49,.59),.24)
def dress_wall(x,z,dx,dz):
 box('Insulated velvet wall',(x,z,1.53),(dx,dz,3.06),linen)
 for y in [.12,2.88]:box('Walnut wall rail',(x,z+.024,y),(dx+.03,dz+.03,.075),walnut)
box('Acoustic ceiling',(0,4,3.16),(8.2,7.9,.18),night,.065)
for z in [1.4,3.3,5.25,7.14]:
 box('Recessed timber ceiling channel',(0,z,3.05),(7.7,.105,.15),walnut,.016)
 for x in [-2.7,0,2.7]:
  box('Recessed opal tile',(x,z,2.965),(.42,.14,.026),lamp,.018)
box('Dressing slab',(0,4,-.115),(8.2,7.9,.23),floor)
for i in range(-9,10):
 for j in range(5):
  x=i*.42+(j%2)*.08
  box('Oak board',(x,1.04+j*1.41,.006),(.407,1.401,.013),floor,.002)
dress_wall(-4.06,4,.21,8);dress_wall(4.06,4,.21,8);dress_wall(0,7.91,8,.24)
for x in [-2.27,2.27]:dress_wall(x,.1,3.4,.22)
# inset repeating wall panels, intentionally open arch
for x in [-3.6,-2.5,-1.4,1.4,2.5,3.6]:
 box('Raised panel',(x,7.77,1.52),(.93,.05,2.44),walnut,.035)
 box('Leather panel infill',(x,7.735,1.52),(.78,.04,2.28),linen,.032)
tube('Brass proscenium',[(-.64,.13,0),(-.64,.13,2.61),(-.42,.13,2.84),(.42,.13,2.84),(.64,.13,2.61),(.64,.13,0)],.035,trim)
for x in [-3.92,3.92]:
 for z in [1.25,3.5,5.65,7.15]:
  box('Ribbed wall panel',(x,z,1.65),(.045,.83,2.47),wine,.032)
  for q in range(7):
   box('Panel tailoring piping',(x-.026*math.copysign(1,x),z-.31+.104*q,1.65),(.025,.013,2.37),trim,.006)
# racks, dresser, vanity, benches; +Y is the back of studio
for x,z,n in [(-3.48,2.4,'Jacket wardrobe'),(-3.48,4.55,'Trouser commode'),(3.47,2.45,'Shoe wardrobe'),(3.47,4.65,'Wig cabinet')]:
 box(n+' back',(x+math.copysign(.395,x),z,1.03),(.086,1.53,2.06),walnut,.030)
 for q in [-.71,.71]:box(n+' side',(x,z+q,1.03),(.86,.093,2.06),walnut,.026)
 for h in [.051,.600,1.25,2.03]:
  box(n+' shelf',(x,z,h),(.86,1.53,.095),walnut,.021)
 for j in range(3):
  color=[wine,milk,night][j]
  dz=(j-1)*.39
  if n=='Jacket wardrobe':
   tube('Wardrobe hanger',[(x,z+dz-.16,1.36),(x,z+dz,1.52),(x,z+dz+.16,1.36),(x,z+dz-.16,1.36)],.011,trim)
   ell('Tailored shoulder and collar',(x,z+dz,1.37),(.12,.171,.12),color)
   box('Hanging folded coat',(x,z+dz,1.15),(.20,.29,.46),color,.071)
  elif n=='Shoe wardrobe':
   for k in [-1,1]:
    ell('Rounded loafer toe',(x-.047,z+dz+k*.076,.69),(.18,.062,.048),color)
    ell('Leather vamp',(x+.054,z+dz+k*.076,.719),(.115,.058,.062),color)
  elif n=='Trouser commode':
   box('Folded fabric',(x-.06,z+dz,.67),(.32,.23,.085),color,.029)
   tube('Trouser waistband',[(x-.24,z+dz-.10,.698),(x-.24,z+dz+.10,.698)],.009,trim)
  else:
   ell('Mannequin head',(x,z+dz,1.39),(.112,.101,.125),milk)
   ell('Styled wig',(x+.035,z+dz,1.48),(.135,.119,.086),color)
 off=x+(.46 if x<0 else -.46)
 for k in range(4):box(n+' trim',(off,z,.3+k*.48),(.045,1.34,.04),trim,.01)
 for q in [-.58,.58]:box(n+' upright',(off,z+q,1.01),(.052,.04,1.84),trim,.01)
box('Dressing mirror frame',(0,7.54,1.68),(2.09,.22,2.53),walnut,.085)
box('Dressing mirror bevel',(0,7.405,1.68),(1.89,.054,2.31),trim,.08)
box('Smoked vanity mirror',(0,7.37,1.68),(1.77,.028,2.17),glass,.075)
for x in [-1.025,1.025]:
 for i in range(6):ell('Opal globe',(x,7.29,.70+i*.375),(.062,.065,.062),lamp)
box('Stone makeup counter',(0,6.99,.9),(2.57,.79,.10),milk,.046)
for x in [-1.12,1.12]:
 box('Vanity cabinet',(x,6.99,.44),(.31,.72,.83),walnut,.05)
for i in range(9):
 x=.20+.096*i;z=6.9+.08*(i%2)
 box('Pigment case',(x,z,1.0),(.066,.065,.10+i%3*.02),[wine,night,milk][i%3],.01)
for x,z in [(-.9,5.25),(1.30,5.75)]:
 box('Pleated ottoman',(x,z,.44),(.72,.58,.23),wine,.074)
 for a in [-1,1]:
  for b in [-1,1]:box('Tapered brass foot',(x+.27*a,z+.20*b,.18),(.065,.065,.36),trim,.014)
for i in range(4):
 x=-.94+.54*i
 z=7.15
 box('Script and lookbook',(x,z,.971),(.38,.23,.043),[wine,night,milk,linen][i],.008)
 box('Gilded label',(x,z,.997),(.23,.095,.006),trim,.004)
for x,z in [(2.32,6.51),(-2.51,6.51)]:
 box('Flight suitcase',(x,z,.26),(.64,.48,.54),night,.075)
 for x1 in [-.24,.24]:box('Aluminium case bead',(x+x1,z,.35),(.039,.49,.34),trim,.011)
 tube('Luggage carry handle',[(x-.13,z,.54),(x-.10,z,.61),(x+.10,z,.61),(x+.13,z,.54)],.023,trim)
# stage from z 0 to -12, measured floor plus runway
box('Auditorium floor',(0,-6,-.125),(13,12.2,.25),cement,.08)
ramp=box('Accessible runway slope',(0,-.143,.069),(1.11,.653,.06),white,.008);ramp.rotation_euler.x=.333
box('Pearlescent runway',(0,-5.70,.107),(2.40,10.5,.20),white,.085)
for x in [-1.23,1.23]:box('Runway golden fillet',(x,-5.7,.186),(.06,10.48,.052),trim,.012)
for x in [-6.42,6.42]:box('Acoustic theatre shell',(x,-6,2.4),(.28,12,4.8),night,.125)
box('Cyclorama wall',(0,-12.1,2.45),(12.8,.31,4.9),night,.2)
for i in range(37):
 x=-6.22+i*.346
 box('Velvet pleat',(x,-11.83,.15+2.35),( .22,.20+.05*math.sin(i),4.7),wine,.098)
for side in [-1,1]:
 for row in range(3):
  for j in range(8):
   x=side*(2.15+row*1.19);z=-1.42-j*1.26
   box('Theatre seat',(x,z,.49),(.61,.56,.14),wine,.073)
   box('Theatre seat back',(x+side*.31,z,.73),(.112,.56,.56),night,.067)
 for d in [1.35,4.2,7.3,10.35]:
  box('Light tower',(side*4.9,-d,2.74),(.10,.10,5.48),cement)
  box('Barn-door light',(side*4.9,-d,4.2),(.35,.34,.27),trim,.05)
for j in range(4):box('Cross truss',(0,-1.6-j*2.7,4.58),(10.1,.10,.10),trim,.028)
export('atelier')
clear()
for i in range(3):
 x=i*1.15
 box('Door stile',(x-.31,0,1.00),(.12,.075,1.99),walnut,.016)
 box('Door stile',(x+.31,0,1.00),(.12,.075,1.99),walnut,.016)
 for h in [.11,.72,1.21,1.91]:box('Door rail',(x,0,h),(.64,.073,.105),walnut,.014)
 for h in [.4,.97,1.58]:box('Raised velvet panel',(x,-.014,h),(.49,.045,.36),[wine,night,milk][i],.037)
 tube('Brass handle',[(x+.22,-.052,.90),(x+.22,-.099,.93),(x+.22,-.099,1.1),(x+.22,-.052,1.14)],.015,trim)
export('wardrobe')
clear()
for i,c in enumerate([(.53,.235,.10),(.045,.037,.061),(.28,.11,.064)]):
 col=mat('Hand-modelled coiffure '+str(i),c,.49)
 # +X forward in Godot maps +X Blender. Hair sits above local head pivot.
 root=bpy.data.objects.new('Wig'+str(i),None);bpy.context.collection.objects.link(root)
 parts=[]
 if i==0:
  for k in range(9):
   t=1.07+k*.41;y=.164*math.sin(t);x=.023+.115*math.cos(t)
   parts.append(ell('Tousled bohemian lock',(x,y,.231+.034*math.cos(t)),(.108,.077,.081),col))
   if k%2==0:
    for s in [-1,1]:
     ps=[(x-.022*j,s*(.137+.015*math.cos(j)),.232-.044*j) for j in range(5)]
     parts.append(tube('Curl',ps,.030,col))
 elif i==1:
  for k in range(6):
   parts.append(ell('Crest lock',(-.112+.049*k,.00,.257+.045*math.sin(k*.45)),(.065,.052,.082),col))
 else:
  for k in range(8):
   parts.append(ell('Sculpted finger wave',(-.14+.034*k,.061*math.sin(k*.63),.235+.013*math.cos(k)),(.089,.128,.077),col))
  parts.append(ell('Low bun',(-.187,0,.187),(.093,.091,.077),col))
 for a in parts:a.parent=root
export('wigs')
clear()
for i,c in enumerate([(.61,.15,.23),(.31,.345,.46),(.57,.30,.15)]):
 col=mat('Tailored detail '+str(i),c,.53,.18 if i else 0)
 root=bpy.data.objects.new('Trim'+str(i),None);bpy.context.collection.objects.link(root)
 parts=[]
 if i==0:
  for q in [-1,1]:
   parts.append(tube('Boho scarf seam',[(.012,q*.125,.079),(.100,q*.085,.054),(.159,q*.04,-.011),(.17,q*.045,-.145),(.151,q*.087,-.233)],.036,col))
 elif i==1:
  parts.append(tube('Asymmetric chain strap',[(.015,-.154,.075),(.141,-.09,.025),(.181,.0,-.076),(.155,.12,-.19)],.017,trim))
  for z in [-.19,-.24]:
   parts.append(ell('Chrome fastener',(.173,.061,z),(.011,.011,.011),trim))
 else:
  for q in [-1,1]:
   parts.append(tube('Velvet rolled lapel',[(.068,q*.122,.069),(.163,q*.083,.032),(.181,q*.03,-.126)],.027,col))
   o=ell('Bow tie wing',(.182,q*.036,.055),(.018,.048,.024),wine);o.rotation_euler.x=q*.31;parts.append(o)
  parts.append(ell('Bow tie knot',(.197,0,.057),(.022,.020,.023),wine))
 for a in parts:a.parent=root
export('tailoring')
