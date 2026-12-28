"""Re-author the municipal transfer yards. Blender Y-up meter geometry.
Uses the existing licensed concrete/brick maps; generates meshes in explicit
purpose/zone groups, not runtime boxes. Export to staging, never overwrite
a hardlinked model. Run from repository root with Blender background.
"""
from pathlib import Path
src=Path('tools/guard_sculta/rear_yard_extensions.py').read_text()
prefix=src[:src.index('# Keep new site outside')]
prefix=prefix.replace("SOURCE/(maps+'_'+suffix+'.png')","A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')")
exec(compile(prefix,'existing-materials-and-mesh-tools','exec'))
OUT=Path('.r11-work/yard').resolve()
OUT.mkdir(parents=True,exist_ok=True)
materials.update({
 'teal':mat('Weathered teal blue sheet paint',(.23,.39,.39),.72,.22,maps='rear_concrete'),
 'teal2':mat('Deep faded teal sheet enamel',(.27,.44,.44),.77,.16,maps='rear_concrete'),
 'barkwhite':mat('Pale silver birch bark',(.64,.62,.54),.85),
 'flower':mat('Rosehip coral flowers',(.76,.32,.26),.8),
 'yellowflower':mat('Wild golden flowers',(.86,.64,.20),.85),
 'lampglass':mat('Opal fixture lens',(.83,.64,.37),.42),
 'paint':mat('Faded cream traffic marking',(.68,.65,.49),.93),
 'yellow':mat('Industrial safety yellow enamel',(.71,.55,.19),.81,.08),
 'zinc':mat('Galvanized sheet with satin finish',(.46,.51,.51),.64,.52),
 'rubber':mat('Weathered dark tire rubber',(.075,.085,.081),.96),
 'red':mat('Oxide red powdercoat',(.43,.24,.18),.78,.11),
 'olive':mat('Aged forest green powdercoat',(.25,.35,.27),.79,.11),
 'white':mat('Old ivory stencil',(.66,.65,.53),.88),
 'puddle':mat('Shallow dark standing water',(.19,.21,.19),.22,.07),
 'earth':mat('Damp compacted dirt gravel',(.29,.27,.22),.96,maps='rear_concrete'),
 'asphalt':mat('Faded asphalt aggregate',(.24,.25,.23),.96,maps='rear_concrete'),
})

# A distinct asphalt and damp ground appearance, using the existing
# concrete scan's aggregate detail with separately authored tint maps.
# Embedded in GLB so the same physically mapped roughness/normal remain.
import numpy as np
def tint_asset(key,tint):
 m=materials[key]
 node=next(n for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image.name.endswith('_color.png'))
 src=node.image;width,height=src.size
 out=bpy.data.images.new('R11 '+key+' aggregate',width=width,height=height,alpha=True)
 pix=np.empty(width*height*4,dtype=np.float32);src.pixels.foreach_get(pix)
 data=pix.reshape((-1,4));data[:,:3]*=np.array(tint,dtype=np.float32)
 out.pixels.foreach_set(pix);out.pack();node.image=out
tint_asset('asphalt',(.54,.57,.60))
tint_asset('earth',(.55,.48,.36))
tint_asset('darkcon',(.55,.57,.53))
tint_asset('teal',(.39,.64,.66))
tint_asset('teal2',(.42,.72,.74))
for leaf in ['leaves','leaf2','leaf3','flower','yellowflower']:materials[leaf].use_backface_culling=False

def clear():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 batches.clear()
def export(name):
 # Static front geometry batches by material and near/far region;
 # the new detail does not cause a separate draw for every prop.
 if name=='waste-yard.glb':
  merged=defaultdict(lambda:[[],[]])
  for (site,k),(v,f) in batches.items():
   region='Fixture Glass' if k=='lampglass' else ('Street backdrop' if site.startswith('North street') or site=='Boundary green strips' else 'Front station')
   vv,ff=merged[(region,k)];start=len(vv);vv.extend(v);ff.extend(tuple(start+i for i in face) for face in f)
  batches.clear();batches.update(merged)
 for (site,k),(verts,faces) in batches.items():
  if not faces:continue
  mesh=bpy.data.meshes.new(site+' '+k)
  mesh.from_pydata([(x,-z,y) for x,y,z in verts],[],faces);mesh.update()
  obj=bpy.data.objects.new(site+' · '+k,mesh);bpy.context.collection.objects.link(obj)
  mesh.materials.append(materials[k])
  uv=mesh.uv_layers.new(name='Metre UV')
  scale=1.5 if k=='brick' else 2.1
  for poly in mesh.polygons:
   axis=max(range(3),key=lambda j:abs(poly.normal[j]))
   for li in poly.loop_indices:
    p=mesh.vertices[mesh.loops[li].vertex_index].co
    a,b=(p.y,p.z)if axis==0 else (p.x,p.z)if axis==1 else (p.x,p.y)
    uv.data[li].uv=(a/scale,b/scale)
  bpy.context.view_layer.objects.active=obj;obj.select_set(True)
  bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');obj.select_set(False)
 bpy.ops.export_scene.gltf(filepath=str(OUT/name),export_format='GLB',export_apply=True,export_yup=True)
 print(name,len(batches),sum(len(f) for v,f in batches.values()))
 clear()

def line(x,z,w,d,y=.0409,k='paint'):
 # Thin coplanar surface marking: no step or outline primitive.
 direct(k,[(x-w/2,y,z-d/2),(x+w/2,y,z-d/2),(x+w/2,y,z+d/2),(x-w/2,y,z+d/2)],[(3,2,1,0)])
def stable_crack(points,y=.0401,width=.011):
 # Fine branching fracture follows slab seams, not random block props.
 for i in range(len(points)-1):
  a,b=points[i],points[i+1];d=Vector((b[0]-a[0],0,b[1]-a[1]))
  if d.length<.001:continue
  n=Vector((-d.z,0,d.x)).normalized()*width*.5
  p=Vector((a[0],y,a[1]));q=Vector((b[0],y,b[1]))
  direct('darkcon',[tuple(p+n),tuple(q+n),tuple(q-n),tuple(p-n)],[(0,1,2,3)])
def grate(x,z,w=.55,d=.38,y=.045):
 box('darkcon',x,y-.017,z,w,.034,d,.006)
 for i in range(10):
  xx=x-w/2+.033+i*(w-.066)/9
  box('steel',xx,y+.003,z,.018,.012,d-.048,.003)
 for zz in [-1,1]:box('zinc',x,y+.003,z+zz*(d/2-.022),w,.014,.026,.004)
def seam(x,z,w,d,y=.0398):
 line(x,z,w,d,y,'darkcon')
def fence_axis(x0,z0,x1,z1):
 # Solid faded teal corrugated panels on footings with folded rails. The
 # surface is real 3D sheet profile, not a stretched mesh or flat texture.
 a=Vector((x0,0,z0));b=Vector((x1,0,z1));dv=b-a
 axis=dv.normalized();normal=Vector((-axis.z,0,axis.x));n=max(1,math.ceil(dv.length/2.0))
 for j in range(n+1):
  p=a+dv*j/n
  box('concrete',p.x,.09,p.z,.23,.18,.23,.017)
  bar('steel',(p.x,.12,p.z),(p.x,1.94,p.z),.049,8)
  box('zinc',p.x,1.94,p.z,.108,.036,.108,.008)
 for h in [.22,1.82]:bar('steel',(x0,h,z0),(x1,h,z1),.027,8)
 # Sheet face follows shallow 20 mm crests / valleys; both sides render.
 count=max(1,math.ceil(dv.length/.22))
 for j in range(count):
  p0=a+dv*j/count;p1=a+dv*(j+1)/count
  curve=[p0,p0+(p1-p0)*.20+normal*.021,p0+(p1-p0)*.80+normal*.021,p1]
  verts=[tuple(p+Vector((0,y,0))+normal*depth) for depth in [-.008,.008] for y in [.18,1.83] for p in curve]
  fs=[(k,k+1,k+5,k+4)for k in range(3)]+[(k+12,k+13,k+9,k+8)for k in range(3)]
  for k in range(3):fs.extend([(k,k+8,k+9,k+1),(k+4,k+5,k+13,k+12)])
  fs.extend([(0,4,12,8),(3,11,15,7)])
  direct('teal' if j%5 else 'teal2',verts,fs)
  if j%9==2:
   # Tiny localized lower edge wear; never repeating whole rusted panel.
   p=curve[1]
   direct('rust',[(p.x+.001,.20,p.z+.001),(curve[2].x,.20,curve[2].z),(curve[2].x,.29,curve[2].z),(p.x,.36,p.z)],[(0,1,2,3)])
 for j in range(n):
  p=a+dv*(j+.5)/n
  for y in [.23,1.8]:bar('zinc',tuple(p+Vector((0,y,0))-normal*.035),tuple(p+Vector((0,y,0))+normal*.035),.014,6)

def gooseneck(x,z,y=3.45,direction=-1.):
 # Curved neck, cast base, steel pole and spun enamel shade.
 box('concrete',x,.081,z,.25,.16,.25,.025)
 bar('steel',(x,.06,z),(x,y-.45,z),.052,12)
 pts=[(x+direction*.29*(1-math.cos(i*math.pi/12)),y-.45+.46*math.sin(i*math.pi/12),z)for i in range(7)]
 for a,b in zip(pts,pts[1:]):bar('steel',a,b,.038,10)
 cx=x+direction*.29;cy=y-.02
 def profile(k,levels):
  v=[(cx+r*math.cos(i*math.tau/16),cy+h,z+r*math.sin(i*math.tau/16))for h,r in levels for i in range(16)]
  f=[(j*16+i,j*16+(i+1)%16,(j+1)*16+(i+1)%16,(j+1)*16+i)for j in range(len(levels)-1)for i in range(16)]
  direct(k,v,f)
 profile('steel',[(.1,.035),(.07,.08),(.01,.18),(-.035,.195),(-.052,.181)])
 profile('lampglass',[(-.045,.177),(-.075,.152),(-.082,0.)])

def wheel_stack(x,z,count=3):
 for j in range(count):
  cy=.14+j*.175
  for i in range(18):
   a=i*math.tau/18;b=(i+1)*math.tau/18
   bar('rubber',(x+.27*math.cos(a),cy,z+.27*math.sin(a)),(x+.27*math.cos(b),cy,z+.27*math.sin(b)),.080,8)
def drum(x,z,k='blue'):
 cy=.06
 for yy,rr in [(cy,.27),(cy+.025,.295),(cy+.17,.30),(cy+.44,.304),(cy+.70,.30),(cy+.815,.29),(cy+.84,.27)]:
  pass
 levels=[(cy,.273),(cy+.025,.295),(cy+.17,.30),(cy+.44,.304),(cy+.70,.30),(cy+.815,.29),(cy+.84,.27)]
 v=[(x+r*math.cos(i*math.tau/20),y,z+r*math.sin(i*math.tau/20))for y,r in levels for i in range(20)]
 f=[(j*20+i,j*20+(i+1)%20,(j+1)*20+(i+1)%20,(j+1)*20+i)for j in range(len(levels)-1)for i in range(20)]
 f+=[tuple(range(120,140)),tuple(reversed(range(20)))]
 direct(k,v,f)
 for y in [cy+.17,cy+.70,cy+.84]:
  for i in range(20):
   a=i*math.tau/20;b=(i+1)*math.tau/20
   bar('zinc',(x+.306*math.cos(a),y,z+.306*math.sin(a)),(x+.306*math.cos(b),y,z+.306*math.sin(b)),.016,6)
 box('steel',x+.11,cy+.852,z,.08,.026,.07,.009)
def skip(x,z):
 # Open steel skip, genuine open shell with cut-away interior. Bent rim,
 # pressed external ribs, front lifting lugs and assorted contained scrap.
 rings=[]
 for y,w,d in [(.15,.74,.50),(1.04,.98,.70),(1.04,.92,.64),(.21,.70,.47)]:
  rings.extend([(x-w,y,z-d),(x+w,y,z-d),(x+w,y,z+d),(x-w,y,z+d)])
 f=[(r*4+i,r*4+(i+1)%4,(r+1)*4+(i+1)%4,(r+1)*4+i)for r in range(3)for i in range(4)]
 f += [(12,13,14,15),(3,2,1,0)]
 direct('red',rings,f)
 for h in [.25,.98]:
  w=.76 if h<.5 else .99;d=.52 if h<.5 else .71
  for q in [-1,1]:
   bar('rust',(x-w,h,z+q*d),(x+w,h,z+q*d),.026,8)
   bar('rust',(x+q*w,h,z-d),(x+q*w,h,z+d),.026,8)
 for dx in [-.67,-.34,0,.34,.67]:bar('rust',(x+dx,.23,z+.52),(x+dx,.97,z+.704),.025,7)
 for dx in [-.63,.63]:
  box('steel',x+dx,.10,z,.12,.17,.85,.017)
  bar('zinc',(x+dx-.09,.80,z+.70),(x+dx+.09,.80,z+.70),.03,8)
 for i in range(7):
  xx=x+R.uniform(-.63,.63);zz=z+R.uniform(-.40,.38)
  # Scrap occupies actual interior volume, never overlap walls.
  bar('wood' if i%2 else 'rust',(xx,.35+i*.02,zz),(clamp(xx+R.uniform(-.3,.3),x-.62,x+.62),.82,clamp(zz+R.uniform(-.24,.24),z-.42,z+.42)),.055,7)
def clamp(v,a,b):return max(a,min(b,v))

def birch(x,z,h,seed):
 # Tapered silver trunk, bifurcating limbs plus layered leaf sprays.
 # No coarse sphere-clusters; each leaf has distinct outline, fold and
 # shade. Batched into the established far/perimeter material groups.
 rr=random.Random(seed)
 pts=[(x,0.,z),(x+.045,h*.28,z-.027),(x+.09,h*.55,z+.015),(x+.13,h*.81,z+.055),(x+.19,h,z+.095)]
 for i in range(len(pts)-1):
  bar('barkwhite',pts[i],pts[i+1],.13*(1.-i*.22),9)
 for j in range(10):
  yy=h*(.12+j*.077);a=rr.random()*math.tau;r=.12*(1.-yy/h*.72)
  xx=x+.19*yy/h+math.cos(a)*r;zz=z+.09*yy/h+math.sin(a)*r
  bar('bark',(xx,yy,zz),(xx+.035,yy+.065,zz+.022),.018,5)
 for j in range(10):
  a=j*2.399+rr.uniform(-.28,.28);base_h=h*(.38+j*.048)
  length=(.85+.36*rr.random())*(1.-j*.037)
  origin=(x+.12*base_h/h,base_h,z+.05);mid=(x+math.cos(a)*length*.56,base_h+.34,z+math.sin(a)*length*.56)
  tip=(x+math.cos(a)*length,base_h+.63,z+math.sin(a)*length)
  bar('barkwhite',origin,mid,.037*(1-j*.047),7);bar('bark',mid,tip,.019,6)
  for b in range(4):
   aa=a+(b-1.5)*.49;cx=mid[0]+math.cos(aa)*(.36+b*.09);cz=mid[2]+math.sin(aa)*(.36+b*.09);cy=mid[1]+.18+b*.11
   bar('bark',mid,(cx,cy,cz),.009,5)
   for i in range(40):
    th=rr.random()*math.tau;rho=rr.uniform(.05,.52);yy=cy+rr.uniform(-.25,.29)
    center=Vector((cx+math.cos(th)*rho,yy,cz+math.sin(th)*rho))
    leaf_dir=Vector((math.cos(th),rr.uniform(-.35,.35),math.sin(th))).normalized()
    across=Vector((-leaf_dir.z,.22,leaf_dir.x)).normalized()
    l=rr.uniform(.095,.185);w=l*rr.uniform(.42,.55)
    v=[center-leaf_dir*l*.5,center+across*w,center+leaf_dir*l*.58,center-across*w,center+Vector((0,.012,0))]
    direct(rr.choice(['leaves','leaf2','leaf2','leaf3']),[tuple(p)for p in v],[(0,1,4),(1,2,4),(2,3,4),(3,0,4)])

def cage(x,z):
 # Reinforced steel cage pallet, contained disused rim and cables.
 box('steel',x,.12,z,1.12,.14,1.12,.015)
 for dx in [-.53,.53]:
  for dz in [-.53,.53]:bar('steel',(x+dx,.18,z+dz),(x+dx,1.05,z+dz),.028,8)
 for y in [.2,.40,.62,.82,1.05]:
  for side in [-1,1]:
   bar('zinc',(x-.53,y,z+side*.53),(x+.53,y,z+side*.53),.011,6)
   bar('zinc',(x+side*.53,y,z-.53),(x+side*.53,y,z+.53),.011,6)
 for i in range(7):
  q=-.45+i*.15
  for side in [-1,1]:
   bar('zinc',(x+q,.20,z+side*.53),(x+q,1.05,z+side*.53),.007,5)
   bar('zinc',(x+side*.53,.20,z+q),(x+side*.53,1.05,z+q),.007,5)
 for j in range(3):
  cy=.33+j*.18
  for i in range(14):
   a=i*math.tau/14;b=(i+1)*math.tau/14
   bar('rust',(x+.32*math.cos(a),cy,z+.32*math.sin(a)),(x+.32*math.cos(b),cy,z+.32*math.sin(b)),.031,6)

def planting(x,z,seed,flower=False,scale=1.):
 # Several twig branches, irregular lance leaves, and clustered flowers
 # in low bounded strips rather than freestanding clutter.
 rr=random.Random(seed)
 for i in range(26):
  angle=rr.random()*math.tau;rad=rr.uniform(.08,.38)*scale
  dx=math.cos(angle)*rad;dz=math.sin(angle)*rad;y=rr.uniform(.08,.48)*scale
  base=(x+dx*.2,.04,z+dz*.2);tip=(x+dx,y,z+dz)
  if i%4==0:bar('bark',base,tip,.008*scale,5)
  for j in range(3):
   a=angle+j*2.15;u=rr.uniform(.025,.065)*scale
   cx=x+dx+math.cos(a)*u;cz=z+dz+math.sin(a)*u;yy=y-j*.065*scale
   direct(rr.choice(['leaves','leaf2','leaf3']),[(cx-u,yy,cz),(cx,yy+.018,cz-u*.65),(cx+u,yy+.045,cz),(cx,yy+.018,cz+u*.65)],[(0,1,2,3),(3,2,1,0)])
  if flower and i%5==0:
   k='flower' if seed%2 else 'yellowflower';cx=x+dx;cz=z+dz
   for j in range(5):
    aa=j*math.tau/5;bb=(j+1)*math.tau/5
    direct(k,[(cx,y+.03,cz),(cx+math.cos(aa)*.028*scale,y+.045,cz+math.sin(aa)*.028*scale),(cx+math.cos(bb)*.028*scale,y+.045,cz+math.sin(bb)*.028*scale)],[(0,1,2),(2,1,0)])


def container(x,z,k):
 # Folded tapered shell, open interior rim, four wheel assemblies, lid
 # hinge barrels/handles and physical folds. Not a solid rectangular prop.
 y0=.20;y1=1.12;w0=.73;w1=.94;d0=.54;d1=.71
 rings=[]
 for y,w,d in [(y0,w0,d0),(y1,w1,d1),(y1,w1-.042,d1-.042),(y0+.045,w0-.055,d0-.055)]:
  rings.extend([(x-w,y,z-d),(x+w,y,z-d),(x+w,y,z+d),(x-w,y,z+d)])
 faces=[]
 for ring in range(3):
  for i in range(4):faces.append((ring*4+i,ring*4+(i+1)%4,(ring+1)*4+(i+1)%4,(ring+1)*4+i))
 faces.extend([(12,13,14,15),(3,2,1,0)])
 direct(k,rings,faces)
 for q in [-1,1]:
  for dx in [-.63,.63]:
   xx=x+dx;zz=z+q*.47
   box('steel',xx,.19,zz,.21,.07,.22,.012)
   bar('rubber',(xx-.06,.106,zz),(xx+.06,.106,zz),.102,14)
   bar('zinc',(xx-.066,.106,zz),(xx+.066,.106,zz),.047,12)
 for dx in [-.63,-.31,0,.31,.63]:
  bar(k,(x+dx,.29,z+.555),(x+dx,1.055,z+.727),.029,6)
 for zz in [-1,1]:
  bar('zinc',(x-.94,1.12,z+zz*.71),(x+.94,1.12,z+zz*.71),.029,10)
 for dx in [-.47,.47]:
  # two sloped lids with molded reinforcing ribs, hinge and pull
  v=[(x+dx-.44,1.14,z-.704),(x+dx+.44,1.14,z-.704),(x+dx+.44,1.215,z+.70),(x+dx-.44,1.215,z+.70)]
  direct('black',v+[(a,b-.045,c) for a,b,c in v],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
  for i in range(3):
   xx=x+dx-.26+i*.26;bar('steel',(xx,1.16,z-.51),(xx,1.224,z+.49),.014,6)
  bar('zinc',(x+dx-.15,1.24,z+.50),(x+dx+.15,1.24,z+.50),.025,10)
 for xx in [x-.66,x+.66]:bar('zinc',(xx-.11,1.14,z-.72),(xx+.11,1.14,z-.72),.04,10)
 box('white',x,.84,z+.690,.42,.12,.028,.005)
 for i in [-1,1]:box('red',x+i*.14,.84,z+.714,.07,.113,.012,.003)

def pallet(x,z,k='wood',y=.06):
 for xx in [-.43,0,.43]:box(k,x+xx,y+.042,z,.095,.086,.82,.007)
 for zz in [-.30,0,.30]:
  box(k,x,y+.10,z+zz,1.02,.04,.10,.006)
 for i in range(7):
  box(k,x-.451+i*.15,y+.155,z,.122,.045,.84,.008)

def hoop(x,z):
 # Welded U stand, chainable, leg anchored to paved ground.
 for xx in [x-.25,x+.25]:box('steel',xx,.075,z,.14,.035,.16,.012)
 pts=[(x-.25,.075,z),(x-.25,.72,z),(x-.17,.81,z),(x+.17,.81,z),(x+.25,.72,z),(x+.25,.075,z)]
 for a,b in zip(pts,pts[1:]):bar('zinc',a,b,.027,10)
def bicycle(x,z,k):
 # Meter-scale frame in x/y, continuous tube triangles, rims, tires, hub,
 # spokes, saddle, pedals, fork. Parked only at designated rack.
 def wheel(cx,cy):
  for i in range(24):
   a=i*math.tau/24;b=(i+1)*math.tau/24
   for r,m,radius in [(.315,'rubber',.029),(.279,'zinc',.012)]:
    bar(m,(cx+math.cos(a)*r,cy+math.sin(a)*r,z),(cx+math.cos(b)*r,cy+math.sin(b)*r,z),radius,6)
   if i%2==0:
    bar('steel',(cx,cy,z+.035*(1 if i%4==0 else -1)),(cx+math.cos(a)*.276,cy+math.sin(a)*.276,z),.004,4)
  bar('steel',(cx,cy,z-.065),(cx,cy,z+.065),.035,10)
 a=(x-.56,.36,z);b=(x+.56,.36,z);seat=(x-.18,.90,z);head=(x+.35,.86,z);crank=(x-.06,.34,z)
 for p,q in [(a,seat),(seat,head),(head,crank),(crank,seat),(crank,a)]:
  bar(k,p,q,.024,10)
 for dz in [-.055,.055]:
  bar('zinc',(head[0],head[1],z+dz),(b[0],b[1],z+dz),.019,8)
 bar('steel',seat,(seat[0]-.035,1.01,z),.018,8)
 box('rubber',seat[0]-.065,1.025,z,.22,.055,.14,.024)
 bar('steel',head,(head[0]+.048,1.015,z),.018,8)
 bar('steel',(head[0]+.048,1.015,z-.21),(head[0]+.048,1.015,z+.21),.018,8)
 for dz in [-1,1]:bar('rubber',(head[0]+.048,1.015,z+.14*dz),(head[0]+.048,1.015,z+.24*dz),.025,8)
 wheel(a[0],a[1]);wheel(b[0],b[1])
 for dz in [-1,1]:
  bar('steel',crank,(crank[0]+dz*.13,.34,z+dz*.10),.018,8)
  box('rubber',crank[0]+dz*.13,.34,z+dz*.12,.10,.035,.09,.007)

# FRONT: a central loading apron, collection bay, two container bays,
# industrial frontage and a real street. Do not scatter props on aprons.
zone='Front site foundation'
slab('earth',0,-.165,-14,36,.28,25.1)
slab('concrete',0,.010,-12.63,15.92,.059,12.12)
slab('asphalt',0,.035,-21.70,34.,.08,4.60)
for z in [-19.17,-24.12]:
 slab('concrete',0,.075,z,34,.10,.26)
for x in range(-16,17,3):line(x,-21.7,1.35,.067,.076,'paint')
# Existing six sack anchors: y=.061, not generic datum. Collection island
# is flush within 21.5mm of slab; remove old raised earth mound clutter.
zone='Sack reception marked sorting pad'
slab('darkcon',0,.05025,-10.65,2.4,.0215,1.56)
for side in [-1,1]:
 line(side*1.215,-10.65,.060,1.62,.063)
 line(side*1.04,-11.45,.35,.066,.063)
 line(side*1.04,-9.85,.35,.066,.063)
# Expansion joints and two longitudinal lane boundaries read as a working
# yard without speed bumps or invisible geometry across actor trajectories.
zone='Front circulation and drainage'
for z in [-7.15,-9.45,-11.73,-14.0,-16.30,-18.54]:
 if z==-11.73 or z==-9.45:seam(0,z,15.80,.018)
 else:seam(0,z,15.80,.015)
for x in [-5.37,-2.16,2.16,5.37]:seam(x,-12.6,.015,11.86)
for cx,cz in [(-5.37,-16.3),(2.16,-14.0),(-2.16,-11.73),(5.37,-9.45),(-5.37,-7.15),(2.16,-7.15)]:
 pts=[(cx,cz),(cx+.22,cz+.12),(cx+.38,cz+.30),(cx+.47,cz+.52),(cx+.62,cz+.67)]
 stable_crack(pts);stable_crack(pts[2:3]+[(cx+.23,cz+.60),(cx+.25,cz+.78)],width=.007)

for side in [-1,1]:
 for z in [-17.2,-15.0,-12.8,-10.75]:
  line(side*2.39,z,.075,.68,.041,'paint')
 grate(side*6.86,-9.50,.66,.42)
 grate(side*6.86,-16.86,.66,.42)
 # low wheel stop/curb is completely outside the playable central path
 slab('concrete',side*7.58,.075,-12.66,.25,.12,10.66)
 # Purpose-oriented separate refuse bays. Two green wheelie bins
 # west; an open scrap skip and metal cage east. Clear central approach.
 zone='West refuse bay' if side<0 else 'East refuse bay'
 x=side*4.74;z=-13.30
 for xx in [x-2.02,x+2.02]:line(xx,z,.075,2.14,.041,'yellow')
 for dz in [-1.07,1.07]:line(x,z+dz,4.07,.072,.041,'yellow')
 if side<0:
  container(x-1.0,z,'olive');container(x+1.0,z,'olive')
 else:
  skip(x-.80,z);cage(x+1.11,z)
 # Low corner posts and discrete material stack at the perimeter.
 for xx in [x-1.92,x+1.92]:
  box('concrete',xx,.092,z-1.06,.23,.184,.23,.018)
  bar('yellow',(xx,.16,z-1.06),(xx,.73,z-1.06),.039,10)
zone='West segregated empty packaging pallet bay'
pallet(-6.19,-9.92);pallet(-6.19,-9.92,y=.259)
wheel_stack(-7.20,-14.45,3)
drum(7.13,-14.42,'blue')
# Front perimeter and gate retain established moving right leaf/left static
# leaves in keeper-walk-site. Central closed mesh vehicle gate is separate.
zone='Front industrial fence'
for side in [-1,1]:
 # Side access concealed from central yard by offset solid screen.
 # Both actor routes cross the exact 1.23 m gap; playable guard x is
 # clamped to ±7.75 and cannot leave the shift here.
 fence_axis(side*8,-18.68,side*8,-16.88)
 fence_axis(side*8,-15.58,side*8,-6.82)
 fence_axis(side*9.18,-19.05,side*9.18,-15.46)
 slab('concrete',side*8.57,.010,-17.30,1.10,.059,3.55)

fence_axis(-8,-18.68,4.54,-18.68)
fence_axis(5.76,-18.68,8,-18.68)
zone='Refuse task fixture pole'
gooseneck(2.65,-9.55,3.45,-1.)
# Real warm gate lamp; model only. Runtime lighting uses lens material,
# and the physical light sits at its modeled head.
gooseneck(5.47,-18.43,2.40,-1.)
gooseneck(-7.5,-19.58,3.80,1.)
gooseneck(7.5,-19.58,3.80,-1.)
# Exterior skyline anchored behind asphalt. Real street workshops with
# corrugated roof, differentiated garage doors, rails and concrete plinth.
for x,w,h,z in [(-11.1,7.2,3.5,-26.85),(10.4,8.2,4.2,-27.10)]:
 zone='North street depot west' if x<0 else 'North street depot east'
 face=z+1.9
 box('brick',x,h*.5,z,w,h,3.8,.035)
 box('darkcon',x,.25,face+.03,w,.50,.10,.015)
 box('roof',x,h+.11,z,w+.36,.22,4.22,.025)
 for i in range(int(w/.38)):
  xx=x-w/2+.17+i*.38
  bar('roofedge',(xx,h+.225,z-2.05),(xx,h+.225,z+2.05),.018,6)
 doorx=x-w*.24
 box('black',doorx,1.14,face+.035,2.35,2.23,.10,.02)
 box('blue',doorx,1.14,face+.09,2.2,2.14,.043,.012)
 for i in range(12):box('steel',doorx,.22+i*.167,face+.12,2.18,.019,.021,.003)
 for xx in [doorx-1.13,doorx+1.13]:box('trim',xx,1.16,face+.12,.11,2.34,.14,.012)
 for xx in [x+.45,x+1.88]:
  box('black',xx,1.79,face+.04,1.02,.97,.08,.008)
  box('glass',xx,1.79,face+.09,.88,.84,.018,.004)
  for yy in [1.40,1.79,2.18]:box('steel',xx,yy,face+.115,.92,.035,.045,.005)
  for dx in [-.43,0,.43]:box('steel',xx+dx,1.79,face+.115,.035,.88,.045,.005)
  box('trim',xx,1.31,face+.15,1.10,.12,.22,.014)
 for zz in [face+.14]:bar('steel',(x+w/2-.24,.22,zz),(x+w/2-.24,h-.13,zz),.047,10)
# Trees outside the fence only; preserve sightline through the window.
zone='Boundary green strips'
for ix,(x,z) in enumerate([(-9.10,-14.5),(9.05,-14.1),(-9.5,-8.7),(9.4,-8.5),(-9.5,-18.1),(9.6,-18.0)]):birch(x,z,3.8+R.random()*.7,211+ix)
for x,z in [(-13.8,-17.5),(13.8,-17.2),(-15.6,-25.5),(15.5,-25.5)]:tree(x,z,3.4+R.random()*1.1)
for side in [-1,1]:
 for j in range(31):
  planting(side*((9.40 if j<9 else 8.18)+R.random()*.50),-18.40+j*.36,j+100*side,j%4==0,1.08+R.random()*.65)
 for j in range(10):
  if side>0 and 2<=j<=6:continue # staff gate actual approach
  planting(side*(3.25+j*.45),-19.02,j+73*side,j%3==0,.82)
# Small greenery under perimeter fence posts, never in the gameplay lane.
for j in range(14):
 if j not in [11,12,13]:planting(-7.5+j*1.05,-18.31,190+j,j%3==0,.74)

export('waste-yard.glb')

# REAR: service court floor, little threshold and physical external lamp.
# Court mount offset is (0,0,-.765) therefore local z+0.765 = desired world z.
zone='Rear continuous hardstand'
slab('concrete',0,-.018,3.08,15.48,.078,7.58)
slab('earth',0,-.07,8.5,23.,.09,4.0)
slab('concrete',0,-.018,8.5,3.08,.078,4.0)
# links to side paths and van-route floor. No raised edges on route.
slab('asphalt',3.65,-.003,5.015,8.90,.048,1.88)
for z in [1.45,3.0,4.47,6.20]:seam(-1.75,z,11.85,.016,.022)
for cx,cz in [(-3.3,1.45),(-5.2,3.0),(1.2,3.0),(5.3,6.0),(-4.1,4.47)]:
 stable_crack([(cx,cz),(cx+.17,cz+.12),(cx+.32,cz+.22),(cx+.41,cz+.38),(cx+.57,cz+.51)],.0223,.012)

slab('concrete',.055,.016,.295,.88,.032,.87)
grate(-1.83,1.39,.51,.37,.025)
grate(4.93,6.00,.65,.42,.025)
# paint only (courier van swept region x .95..8.85, local z4.14..5.89)
for side in [-1,1]:line(2.70,5.015+side*.98,3.94,.075,.023,'paint')
line(.73,5.015,.075,1.98,.023,'paint')
zone='Service entry wall lamp'
box('steel',.54,1.99,.030,.19,.24,.065,.019)
bar('steel',(.54,1.99,.065),(.54,2.11,.16),.024,10)
bar('steel',(.54,2.11,.16),(.54,2.03,.25),.025,10)
# lathed industrial enamel shade and recessed opal glass.
def cap(k,cx,cy,cz,profile):
 v=[(cx+r*math.cos(i*math.tau/20),cy+h,cz+r*math.sin(i*math.tau/20)) for h,r in profile for i in range(20)]
 f=[(j*20+i,j*20+(i+1)%20,(j+1)*20+(i+1)%20,(j+1)*20+i)for j in range(len(profile)-1)for i in range(20)]
 direct(k,v,f)
cap('green',.54,1.94,.25,[(.10,.060),(.067,.093),(.02,.132),(-.025,.163),(-.04,.158),(-.031,.137)])
cap('white',.54,1.94,.25,[(-.032,.137),(-.062,.081),(-.072,0.)])
export('court.glb')

# REAR DETAIL: organized asset group on WEST industrial wall only;
# entirely separated from client walking and van backing lanes.
zone='West tool and bicycle hardstanding'
slab('concrete',-5.22,.035,2.32,1.98,.07,3.28)
for z in [1.20,2.36]:
 hoop(-5.65,z); bicycle(-5.58,z+.16,'blue' if z<2. else 'red')
# Functional open maintenance stand, galvanized frame, timber work top,
# shelf lower with two empty bins; stand is tucked adjacent to service wall.
zone='West sheltered maintenance rack'
x=-5.87;z=3.38
for xx in [x-.30,x+.30]:
 for zz in [z-.37,z+.37]:
  bar('steel',(xx,.06,zz),(xx,1.28,zz),.029,8)
for y in [.24,.76,1.23]:
 for xx in [x-.30,x+.30]:bar('steel',(xx,y,z-.37),(xx,y,z+.37),.023,8)
 for zz in [z-.37,z+.37]:bar('steel',(x-.30,y,zz),(x+.30,y,zz),.023,8)
 box('wood',x,y+.026,z,.62,.042,.76,.006)
# Lean two hand tools against back, both heads at slab.
for zz,k in [(z-.20,'steel'),(z+.17,'zinc')]:
 bar('wood',(x-.32,.18,zz),(x-.22,1.19,zz+.05),.024,10)
 box(k,x-.33,.13,zz,.054,.21,.17,.018)
# Old plastic tool tote, actual open tray walls.
for yy,zz in [(.32,z-.19),(.32,z+.19)]:
 box('green',x,yy,zz,.30,.028,.27,.004)
 for xx in [x-.15,x+.15]:box('green',xx,yy+.075,zz,.027,.15,.27,.007)
 for dz in [-1,1]:box('green',x,yy+.075,zz+dz*.14,.30,.15,.027,.007)
 # molded tray grip
 bar('steel',(x-.11,yy+.15,zz+.14),(x+.11,yy+.15,zz+.14),.018,8)
zone='West wall side workbench'
x=-5.85;z=-.05
for xx in [x-.29,x+.29]:
 for zz in [z-.38,z+.38]:bar('steel',(xx,.07,zz),(xx,.86,zz),.027,8)
box('wood',x,.88,z,.70,.08,.86,.012)
box('wood',x,.21,z,.65,.045,.78,.009)
# Vise body, fixed and moving jaws, screw and handle.
box('blue',x+.19,.96,z+.19,.24,.14,.21,.019)
for zz in [z+.11,z+.28]:box('zinc',x+.19,1.055,zz,.21,.06,.055,.006)
bar('steel',(x+.19,.97,z+.25),(x+.19,.97,z+.43),.022,10)
bar('zinc',(x+.08,.97,z+.43),(x+.30,.97,z+.43),.012,8)
# Wall-side coiled hose: 3 continuous concentric flexible steel-backed loops.
for loop in range(3):
 r=.23+loop*.034
 for i in range(20):
  a=i*math.tau/20;b=(i+1)*math.tau/20
  bar('green',(-6.34,1.25+r*math.cos(a),z+.75+r*math.sin(a)),(-6.34,1.25+r*math.cos(b),z+.75+r*math.sin(b)),.015,7)
bar('zinc',(-6.30,.98,z+.74),(-6.30,.87,z+.82),.02,8)
zone='Rear planted service corners'
for cx,cz in [(-6.21,.83),(-6.21,4.28),(-6.92,5.84),(6.67,6.18),(-7.35,6.15)]:
 for j in range(5):planting(cx+R.uniform(-.3,.3),cz+R.uniform(-.22,.22),130+j,j%2==0,.95)
# No permanent fake water. Rain-linked puddles come from GuardWeather's
# authoritative forecast on the same concrete surface.
export('court_detail.glb')
