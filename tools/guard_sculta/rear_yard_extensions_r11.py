"""Authored side-yard workshop, storage garage, service lane and layered
industrial neighborhood. Blender background, repository cwd. Y-up input;
export glTF with metre-scale UVs and batches per material/site.
"""
import bpy, math, random
from pathlib import Path
from mathutils import Vector
from collections import defaultdict
R=random.Random(822)
A=Path("assets/jobs/guard/supply").resolve()
SOURCE=Path("tools/guard_sculta/rear_yard_source").resolve()
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def srgb(v):return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
def mat(name,c,rough=.8,metal=0,maps=None):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=tuple(srgb(v) for v in c)+(1,)
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=m.diffuse_color;p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if maps:
  for suffix in ['color','normal','rough']:
   node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(str(A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')),check_existing=True)
   if suffix!='color':node.image.colorspace_settings.name='Non-Color'
   if suffix=='color':m.node_tree.links.new(node.outputs['Color'],p.inputs['Base Color'])
   if suffix=='rough':m.node_tree.links.new(node.outputs['Color'],p.inputs['Roughness'])
   if suffix=='normal':
    nm=m.node_tree.nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.55;m.node_tree.links.new(node.outputs['Color'],nm.inputs['Color']);m.node_tree.links.new(nm.outputs['Normal'],p.inputs['Normal'])
 return m
materials={
 'brick':mat('Rear red stock brick',(.5,.31,.25),maps='rear_brick'),
 'concrete':mat('Weathered utility concrete',(.5,.47,.42),maps='rear_concrete'),
 'darkcon':mat('Soot-stained plinth',(.34,.32,.29),maps='rear_concrete'),
 'roof':mat('Patinated standing seam zinc',(.33,.38,.38),.58,.44),
 'roofedge':mat('Roof fascia, worn paint',(.23,.27,.25),.68,.22),
 'steel':mat('Brushed dark steel',(.27,.29,.27),.56,.5),
 'blue':mat('Weathered slate-blue enamel',(.29,.40,.42),.72,.05),
 'green':mat('Old service olive',(.37,.40,.28),.75,.05),
 'rust':mat('Oxidized steel',(.47,.27,.17),.84,.22),
 'glass':mat('Dusty warehouse glazing',(.28,.34,.36),.37,.14),
 'glass2':mat('Dirty uneven glazing',(.39,.43,.42),.44,.10),
 'black':mat('Deepest window shadows',(.10,.12,.12),.86),
 'trim':mat('Aged pale lintel and sill',(.61,.58,.49),.79),
 'wood':mat('Outdoor untreated hardwood',(.47,.32,.18),.9),
 'earth':mat('Compact gravel and earth',(.34,.33,.28),.99),
 'asphalt':mat('Old service asphalt',(.24,.25,.23),.96),
 'leaves':mat('Dull autumn shrub leaves',(.25,.37,.22),.93),
 'leaf2':mat('Dryer shrub leaves',(.39,.43,.23),.95),
 'leaf3':mat('Shade foliage',(.17,.28,.18),.94),
 'bark':mat('Rough tree trunk',(.29,.24,.18),.96),
}
batches=defaultdict(lambda:[[],[]])
zone='sideA'
def direct(k,verts,faces):
 V,F=batches[(zone,k)];start=len(V);V.extend(verts);F.extend(tuple(start+i for i in p)for p in faces)
def box(k,x,y,z,w,h,d,b=.012):
 # Chamfered profile in horizontal plane plus bevelled upper/lower rings.
 b=min(b,w*.22,h*.22,d*.22); x0=x-w/2;x1=x+w/2;y0=y-h/2;y1=y+h/2;z0=z-d/2;z1=z+d/2
 outer=[(x0+b,z0),(x1-b,z0),(x1,z0+b),(x1,z1-b),(x1-b,z1),(x0+b,z1),(x0,z1-b),(x0,z0+b)]
 inner=[(max(x0+b,min(x1-b,xx)),max(z0+b,min(z1-b,zz))) for xx,zz in outer]
 # inner ring may include duplicate corner vertices, fine except degenerate edge: use regularized offset.
 inner=[((xx-x)*.91+x,(zz-z)*.91+z) for xx,zz in outer]
 v=[(xx,yy,zz) for ring,yy in [(inner,y0),(outer,y0+b),(outer,y1-b),(inner,y1)] for xx,zz in ring]
 f=[tuple(reversed(range(8))),tuple(range(24,32))]
 for level in range(3):
  f += [(level*8+i,level*8+(i+1)%8,(level+1)*8+(i+1)%8,(level+1)*8+i) for i in range(8)]
 direct(k,v,f)
def slab(k,x,y,z,w,h,d):box(k,x,y,z,w,h,d,min(.025,h*.12))
def bar(k,a,b,r=.04,sides=8):
 a=Vector(a);b=Vector(b);axis=(b-a).normalized();u=axis.cross(Vector((0,1,0)))
 if u.length<.05:u=axis.cross(Vector((1,0,0)))
 u.normalize();v=axis.cross(u)
 verts=[tuple(p+r*(math.cos(i*math.tau/sides)*u+math.sin(i*math.tau/sides)*v))for p in [a,b]for i in range(sides)]
 faces=[tuple(reversed(range(sides))),tuple(range(sides,2*sides))]
 faces +=[(i,(i+1)%sides,(i+1)%sides+sides,i+sides) for i in range(sides)]
 direct(k,verts,faces)
def sidebox(k,sign,face,along,y,width,height,depth=.055):
 # 'along' is rearward z. Face normals point towards the yard.
 box(k,face-sign*depth*.5,y,along,depth,height,width,min(.014,depth*.13))
def window(sign,face,z,y,w,h,panes=3):
 sidebox('black',sign,face,z,y,w+.13,h+.14,.06)
 sidebox('glass',sign,face-sign*.04,z,y,w,h,.014)
 for i in range(panes):
  if i%2==1:sidebox('glass2',sign,face-sign*.053,z-w/2+(i+.5)*w/panes,y,w/panes-.04,h-.035,.008)
 for zz in [z-w/2,z+w/2]+[z-w/2+i*w/panes for i in range(1,panes)]:
  sidebox('steel',sign,face-sign*.065,zz,y,.032,h+.05,.035)
 for yy in [y-h/2,y+h/2,y]:
  sidebox('steel',sign,face-sign*.065,z,yy,w+.06,.032,.035)
 sidebox('trim',sign,face-sign*.075,z,y-h/2-.055,w+.24,.11,.13)
 sidebox('trim',sign,face-sign*.022,z,y+h/2+.065,w+.19,.10,.085)
def garage(sign,x,z,w,d,h,kind):
 # Side-oriented storage building: three-dimensional facade trims, sectional
 # shutters, masonry piers, metal eaves, ribbed roof, service entrance.
 face=x-sign*w/2
 box(kind,x,h*.5,z,w,h,d,.025)
 sidebox('darkcon',sign,face,z,.20,d,.40,.12)
 zmin=z-d/2;zmax=z+d/2
 for zz in [zmin+.16,zmax-.16]:
  sidebox('trim',sign,face,zz,h*.48,.18,h-.28,.12)
 # Garage shutter mounted within visible thick masonry reveal.
 rollz=z-.70;rw=2.2;rh=2.07
 sidebox('black',sign,face,rollz,rh/2+.17,rw+.17,rh+.11,.12)
 sidebox('blue' if sign<0 else 'green',sign,face-sign*.10,rollz,rh/2+.17,rw,rh,.025)
 for i in range(11):
  sidebox('steel',sign,face-sign*.133,rollz,.22+i*.187,rw,.018,.019)
 for zz in [rollz-rw/2-.045,rollz+rw/2+.045]:
  sidebox('steel',sign,face-sign*.15,zz,rh/2+.17,.075,rh+.07,.093)
 sidebox('trim',sign,face-sign*.10,rollz,2.38,rw+.28,.12,.16)
 sidebox('roofedge',sign,face-sign*.13,rollz,2.51,rw+.40,.10,.28)
 for zz in [rollz-.37,rollz+.37]:sidebox('rust',sign,face-sign*.16,zz,.42,.15,.046,.09)
 # Person-sized access with hinge straps, inset upper glass and physical handle.
 doorz=zmax-.72;dh=1.96;dw=.78
 sidebox('black',sign,face,doorz,dh/2+.13,dw+.12,dh+.12,.10)
 sidebox('green',sign,face-sign*.083,doorz,dh/2+.13,dw,dh,.05)
 for yy in [.45,1.05,1.73]:sidebox('steel',sign,face-sign*.122,doorz,yy,dw-.13,.035,.025)
 sidebox('glass',sign,face-sign*.133,doorz,1.66,.47,.32,.015)
 for yy in [.33,1.84]:sidebox('steel',sign,face-sign*.146,doorz-dw/2+.08,yy,.18,.07,.045)
 sidebox('rust',sign,face-sign*.16,doorz+.27,.98,.12,.035,.087)
 sidebox('concrete',sign,face-sign*.20,doorz,.084,dw+.35,.155,.38)
 if h>2.9:
  window(sign,face,z+.6,h-.49,1.1,.48,3)
 # Slightly pitched metal roof, rolled seams and gutter tube.
 rise=.42;roofwidth=w+.30;roofdepth=d+.33
 x0=x-roofwidth/2;x1=x+roofwidth/2;z0=z-roofdepth/2;z1=z+roofdepth/2
 top=[(x0,h+.04,z0),(x1,h+rise,z0),(x1,h+rise,z1),(x0,h+.04,z1)]
 direct('roof',top+[(xx,yy-.08,zz)for xx,yy,zz in top],[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)])
 for i in range(1,int(roofdepth/.29)):
  zz=z0+i*.29
  bar('roofedge',(x0,h+.055,zz),(x1,h+rise+.015,zz),.014,6)
 for xx in [x0,x1]:
  yy=h+.04+(rise if xx==x1 else 0)
  bar('roofedge',(xx,yy,z0),(xx,yy,z1),.065,8)
 zz=zmax-.19
 pipex=face-sign*.20
 bar('steel',(pipex,.26,zz),(pipex,h-.02,zz),.050)
 bar('steel',(pipex,.26,zz),(pipex-sign*.19,.12,zz),.050)
 for yy in [.48,1.74,2.63]:sidebox('roofedge',sign,face-sign*.16,zz,yy,.16,.048,.12)
 # Electrical service box with lid, latch and cable conduit.
 panelz=zmin+.47
 sidebox('roofedge',sign,face-sign*.09,panelz,1.24,.31,.39,.19)
 sidebox('blue',sign,face-sign*.277,panelz,1.24,.28,.34,.031)
 sidebox('steel',sign,face-sign*.31,panelz+.11,1.22,.04,.08,.04)
 bar('steel',(face-sign*.072,.25,panelz),(face-sign*.072,1.07,panelz),.023)
def workshop(sign,x,z,w,d,h):
 # Different morphology: multi-pane clerestories, banded brick base, broad
 # concrete lintel, vent and steel service ramp.
 face=x-sign*w/2;box('concrete',x,h*.5,z,w,h,d,.025)
 sidebox('brick',sign,face,z,.43,d,.86,.10)
 sidebox('roofedge',sign,face,z,h-.10,d+.12,.18,.13)
 zmin=z-d/2;zmax=z+d/2
 for zz in [zmin+.9,zmin+2.6,zmin+4.3]:
  window(sign,face,zz,2.13,1.32,1.13,4)
 for zz in [zmin+.1,zmin+1.75,zmin+3.45,zmax-.11]:
  sidebox('trim',sign,face,zz,h*.52,.14,h-.36,.09)
 dz=zmax-.67
 sidebox('black',sign,face,dz,1.12,.98,2.13,.14)
 sidebox('blue',sign,face-sign*.12,dz,1.12,.82,1.98,.07)
 sidebox('steel',sign,face-sign*.20,dz+.28,.93,.12,.04,.10)
 sidebox('concrete',sign,face-sign*.22,dz,.11,1.21,.20,.43)
 sidebox('roofedge',sign,face-sign*.19,dz,2.27,1.22,.10,.39)
 # Rooftop ventilation, insulated ducts, sheet ridges.
 box('roof',x,h+.08,z,w+.33,.15,d+.38,.025)
 for i in range(int(d/.35)):bar('roofedge',(x-w/2-.16,h+.17,zmin+i*.35),(x+w/2+.16,h+.17,zmin+i*.35),.017,6)
 for zz in [zmin+1.4,zmax-1.1]:
  box('steel',x,h+.41,zz,.47,.59,.56,.035)
  box('roofedge',x,h+.74,zz,.69,.11,.76,.018)
  for ii in range(5):box('black',x-w*.0,h+.24+ii*.085,zz-.29,.38,.038,.02,.004)
 bar('rust',(face-sign*.16,.23,zmin+.16),(face-sign*.16,h-.18,zmin+.16),.055,8)
 # Service lines and metal brackets below clerestory.
 for zz in [zmin+.72,zmin+2.5,zmin+4.2]:
  sidebox('roofedge',sign,face-sign*.11,zz,1.21,.18,.06,.12)
 bar('steel',(face-sign*.10,1.20,zmin+.30),(face-sign*.10,1.20,zmax-.29),.026,8)
def tree(x,z,h):
 # Branched trunks and irregular mesh foliage, not exposed sphere primitives.
 trunk=[(x,0,z),(x+.07,h*.3,z-.07),(x-.08,h*.61,z+.04),(x+.02,h*.82,z)]
 for a,b,r in zip(trunk,trunk[1:],[.11,.075,.05]):bar('bark',a,b,r,7)
 for j in range(6):
  ang=j*math.tau/6+R.uniform(-.26,.26);cy=h*R.uniform(.64,.92);rr=h*R.uniform(.15,.23)
  bx=x+math.cos(ang)*rr;bz=z+math.sin(ang)*rr
  bar('bark',(x,cy*.66,z),(bx,cy,bz),.038,6)
  # Coarse but jagged lobes, connected leaf clumps with uneven radial surface.
  for k in range(6):
   q=ang+k*2.39;rad=h*R.uniform(.10,.19);cx=bx+math.cos(q)*rad*.70;cz=bz+math.sin(q)*rad*.70;yy=cy+R.uniform(-.25,.36)
   v=[(cx,yy+rad*.9,cz),(cx,yy-rad*.75,cz)]
   for ring in [-.35,.20]:
    for i in range(7):
     a=i*math.tau/7+k*.4;sz=rad*R.uniform(.70,1.23)
     v.append((cx+sz*math.cos(a),yy+rad*ring,cz+sz*math.sin(a)))
   f=[]
   for i in range(7):
    n=(i+1)%7;f.extend([(1,2+n,2+i),(2+i,2+n,9+n,9+i),(0,9+i,9+n)])
   direct(R.choice(['leaves','leaf2','leaf3']),v,f)
def street_detail(side):
 # Utility poles, conductor catenary, modest concrete curbs. Far enough from
 # the approved courier route x≈2.7/z≈2.25.
 pole_z=[-1.7,3.50,12.9] if side==1 else [-1.7,5.6,12.9]
 for z in pole_z:
  x=side*5.45
  bar('wood',(x,-.03,z),(x+.035,3.55,z),.082,9)
  bar('steel',(x-.32,3.30,z),(x+.32,3.30,z),.035,6)
  for o in [-.23,.23]:bar('trim',(x+o,3.29,z),(x+o,3.39,z),.044,6)
 for a in range(2):
  z0=pole_z[a];span=pole_z[a+1]-z0
  for o in [-.23,.23]:
   for i in range(8):
    u=i/8;v=(i+1)/8
    bar('steel',(side*5.45+o,3.39-.35*math.sin(math.pi*u),z0+span*u),(side*5.45+o,3.39-.35*math.sin(math.pi*v),z0+span*v),.009,4)
 for z in [-2.2,-.4,1.4,3.2,5.0,6.8]:
  if side==1 and 3.8<z<7.3:continue # approved van crossing
  slab('concrete',side*4.85,.055,z,.17,.13,1.77)
 for z in [-1.6,.1,1.8,3.5,5.2]:
  slab('asphalt',side*5.64,-.025,z,1.43,.045,1.68)
 # A steel grate with rebates and slats, not a drawn pattern.
 for i in range(8):box('steel',side*5.65+i*.033-.12,.022,.73,.020,.023,.34,.004)
 for zz in [.55,.91]:box('rust',side*5.65,.025,zz,.33,.027,.035,.005)
 for zz in [-1.1,3.2,5.3]:
  if side==1 and zz>4.:continue
  for j in range(14):
   a=R.random()*math.tau;rr=R.uniform(.01,.20);x=side*4.50+math.cos(a)*rr;z=zz+math.sin(a)*rr
   direct('leaves',[(x-.025,.01,z),(x+.015,.01,z+.025),(x+math.cos(a)*.09,.12+R.random()*.13,z+math.sin(a)*.09)],[(0,1,2)])
# Keep new site outside the cabin and its delivery route. Existing front
# yard and immediate yard are untouched.
zone='West garage and service lane'
slab('earth',-10.0,-.077,3.0,14,.10,14)
garage(-1,-8.5,2.35,3.7,5.4,3.12,'blue')
for zz in [(-.20+j*.24) for j in range(22)]:bar('roofedge',(-6.64,.42,zz),(-6.64,2.91,zz),.013,5)
street_detail(-1)
tree(-11.0,-.35,4.4);tree(-10.2,7.4,5.5)
zone='East workshop and service lane'
slab('earth',10.7,-.077,3.5,13,.10,15)
garage(1,8.65,.10,3.8,6.8,3.55,'blue')
for zz in [(-3.10+j*.24) for j in range(28)]:bar('roofedge',(6.74,.44,zz),(6.74,3.24,zz),.013,5)
# Roll-up access on actual south facade, clear of the van
face=3.50;center=8.65
box('black',center,1.26,face+.012,2.72,2.50,.075,.014)
box('blue',center,1.26,face+.064,2.54,2.40,.035,.01)
for i in range(13):box('steel',center,.15+i*.184,face+.09,2.53,.022,.021,.004)
for dx in [-1.34,1.34]:box('trim',center+dx,1.25,face+.106,.13,2.52,.14,.012)
box('roofedge',center,2.56,face+.09,2.80,.14,.23,.012)
street_detail(1)
tree(11.9,-1.15,5.1);tree(12.4,7.3,4.6)
# Further layer gives a coherent skyline beyond both side complexes.
zone='West distant industrial block'
for z,h in [(-6.0,4.6),(0.8,4.9),(8.2,5.9),(16.4,4.6)]:
 x=-15.3;box('brick',x,h/2,z,5.4,h,6.7,.04);box('roof',x,h+.10,z,5.65,.20,6.96,.04)
 for i in range(3):window(-1,x+2.7,z-2.1+i*2.1,h-1.25,1.25,1.22,3)
tree(-13.0,-3.9,6.3)
zone='East distant industrial block'
for z,h in [(-8.1,4.8),(-.6,5.7),(7.7,6.8),(16.0,5.2)]:
 x=16.2;box('concrete',x,h/2,z,6,h,7.3,.04);box('roofedge',x,h+.12,z,6.24,.24,7.52,.04)
 for i in range(3):window(1,x-3,z-2.3+i*2.3,h-1.4,1.38,1.29,3)
tree(14.5,-4.2,6.2)
# Guard van's authored footprint: centre x=7.10→2.70, local z=5.015,
# shadow footprint 3.35x1.57. Keep a conservative swept body volume free.
lo=(.95,.045,4.14);hi=(8.85,2.10,5.89)
for (site,k),(v,faces) in batches.items():
 for f in faces:
  verts=[v[i] for i in f]
  if all(max(q[a] for q in verts)>lo[a] and min(q[a] for q in verts)<hi[a] for a in range(3)):
   raise RuntimeError(f"New environment obstructs courier vehicle route: {site} {k} {verts[:2]}")
print("COURIER_SWEEP_CLEAR",lo,hi)
# Each zone/material is one explicit authored mesh. Planar metre-scale UV
# projection per face; no repeating geometry at render time.
for (site,k),(v,f) in batches.items():
 if not f:continue
 coords=[(x,-z,y) for x,y,z in v]
 mesh=bpy.data.meshes.new(site+' '+k);mesh.from_pydata(coords,[],f);mesh.update()
 ob=bpy.data.objects.new(site+' · '+k,mesh);bpy.context.collection.objects.link(ob);mesh.materials.append(materials[k])
 uv=mesh.uv_layers.new(name='Metre UV')
 scale=1.50 if k=='brick' else 2.7
 for poly in mesh.polygons:
  n=poly.normal;axis=max(range(3),key=lambda j:abs(n[j]))
  for li in poly.loop_indices:
   p=mesh.vertices[mesh.loops[li].vertex_index].co
   a,b=(p.y,p.z)if axis==0 else (p.x,p.z)if axis==1 else (p.x,p.y)
   uv.data[li].uv=(a/scale,b/scale)
 # fix winding consistently from closed profile geometry before export.
 bpy.context.view_layer.objects.active=ob;ob.select_set(True)
 bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');ob.select_set(False)
bpy.ops.export_scene.gltf(filepath=str(Path('.r11-work/yard/rear_yard_extensions.glb').resolve()),export_format='GLB',export_apply=True,export_yup=True)
print('BATCHES',len(batches),'vertices',sum(len(b[0]) for b in batches.values()))
