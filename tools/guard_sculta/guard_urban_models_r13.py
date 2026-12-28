"""R13 urban architecture: exact existing street footprint and light pane contract.
Two original near apartment shell variants, authored bevels and real facade relief.
No baked textures: runtime maps are shared PBR resources; GLBs transport cheaply.
Run Blender background from repository cwd.
"""
from pathlib import Path
import math,random
src=Path('tools/guard_sculta/rear_yard_extensions.py').read_text()
prefix=src[:src.index('# Keep new site outside')]
prefix=prefix.replace("SOURCE/(maps+'_'+suffix+'.png')","A/('rear_yard_extensions_'+maps+'_'+suffix+'.png')")
# Only model geometry; no repeated texture embedding in every GLB.
prefix=prefix.replace("if maps:\n","if False and maps:\n")
exec(compile(prefix,'urban shared mesh and material routines','exec'))
OUT=Path('.r13-work/urban').resolve();OUT.mkdir(parents=True,exist_ok=True)
materials.update({
 'cream':mat('Ochre mineral render',(.63,.54,.39),.87),
 'slate':mat('Cool mineral render',(.58,.61,.60),.87),
 'warm':mat('Muted red painted masonry',(.49,.30,.23),.88),
 'trimlight':mat('Pale cast stone window surround',(.72,.67,.55),.83),
 'trimdark':mat('Weathered dark sill stone',(.45,.44,.40),.88),
 'frame':mat('Weathered painted timber sash',(.68,.65,.53),.73),
 'glass':mat('Urban blue-grey glazing',(.23,.32,.38),.33,.12),
 'glass2':mat('Dusty urban blue-grey glazing',(.32,.40,.42),.43,.07),
 'shadowglass':mat('Deep urban glazing recess',(.10,.15,.17),.48),
 'brick':mat('Rear red stock brick',(.5,.31,.25),.88),
 'green':mat('Old service olive',(.37,.40,.28),.75,.05),
 'roof':mat('Patinated standing seam zinc',(.33,.38,.38),.58,.44),
 'awning':mat('Weathered dark blue awning',(.20,.29,.34),.75),
 'railing':mat('Old enamel wrought steel',(.18,.22,.21),.55,.28),
})
def clear():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 batches.clear()
def block(k,x,y,z,w,h,d):
 v=[(x+sx*w/2,y+sy*h/2,z+sz*d/2) for sy in [-1,1] for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]]
 direct(k,v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def fbox(k,x,z,y,w,h,ang,depth,thick):
 nx,nz=math.sin(ang),math.cos(ang);tx,tz=nz,-nx
 v=[(x+tx*u+nx*dd,yy,z+tz*u+nz*dd) for dd in [depth-thick/2,depth+thick/2]for u,yy in [(-w/2,y-h/2),(w/2,y-h/2),(w/2,y+h/2),(-w/2,y+h/2)]]
 direct(k,v,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
def window(x,z,y,a,style,lit_contract=False):
 nx,nz=math.sin(a),math.cos(a);tx,tz=nz,-nx
 # The old near-house nighttime MultiMesh overlays at z=2.1555,
 # with local width .791 and height 1.030. The glazing lies 11mm behind;
 # projecting jambs/sashes/sill remain in front and are physically visible.
 fbox('shadowglass',x,z,y,.957,1.20,a,.026,.038)
 fbox('glass2' if style%3==0 else 'glass',x,z,y,.821,1.07,a,.133,.018)
 for q in [-1,1]:
  fbox('trimlight',x+tx*q*.49,z+tz*q*.49,y,.135,1.36,a,.087,.19)
  fbox('frame',x+tx*q*.416,z+tz*q*.416,y,.039,1.08,a,.171,.045)
 for q in [-1,1]:
  fbox('frame',x,z,y+q*.515,.83,.048,a,.171,.044)
 # Top pediment/lintel, projecting stone sill and deeper weather cap.
 fbox('trimlight',x,z,y+.665,1.08,.14,a,.108,.23)
 fbox('trimdark',x,z,y-.59,1.10,.10,a,.14,.29)
 fbox('frame',x,z,y+.10,.82,.039,a,.174,.042)
 fbox('frame',x+tx*.13,z+tz*.13,y,.039,1.07,a,.174,.042)
 if style%5==1:
  # Narrow external ornamental raised keystone, not painted stripe.
  fbox('trimdark',x,z,y+.68,.20,.14,a,.245,.045)
def near_shell(variant):
 global zone
 clear();zone='Apartment residence'
 main='cream' if variant==0 else 'slate'
 # Exact prior +/-7.2 x 4m depth, same actual front plane z2.00.
 # Ground plinth, split pilasters, brick string courses and real sill relief.
 block(main,0,4.,0,14.4,8.0,4.0)
 block('brick',0,.35,0,14.45,.70,4.06)
 for y in [1.99,3.75,5.51,7.77]:
  block('trimlight' if y>7 else 'trimdark',0,y,0,14.54,.12,4.16)
 block('trimlight',0,7.93,0,14.72,.23,4.26)
 # Roof silhouette split into hip/profile layers with drainage edge, two
 # chimneys, flashing, small real parapet units and standing seams.
 w=14.75;d=4.29;hh=8.02;rise=.71 if variant==0 else .30
 roof=[(-w/2,hh,-d/2),(w/2,hh,-d/2),(w/2,hh,d/2),(-w/2,hh,d/2),(-w/2+.63,hh+rise,-.08),(w/2-.63,hh+rise,-.08)]
 direct('roof',roof,[(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4)])
 for xx in range(-13,14):
  x=xx*.49
  bar('roofedge',(x,hh+.01,-d/2),(x,hh+rise+.02,-.08),.015,6)
  bar('roofedge',(x,hh+rise+.02,-.08),(x,hh+.01,d/2),.015,6)
 for x in [-5.7,.45,4.45]:
  block('brick',x,hh+rise+.31,.12,.43,.70,.54)
  block('trimdark',x,hh+rise+.69,.12,.60,.10,.70)
 for side in [-1,1]:
  bar('roofedge',(-7.35,7.98,side*2.15),(7.35,7.98,side*2.15),.049,9)
 # Facades use original window coordinates. Adjacent columns are grouped
 # by shallow pilasters with textured stone, leaving actual pane centers.
 for a in [0.,math.pi]:
  z=2. if a==0. else -2.;nx,nz=math.sin(a),math.cos(a);tx=math.cos(a)
  for c in range(9):
   x=(c-4)*1.48-.04
   for r in range(4):
    y=1.21+1.76*r
    window(x,z,y,a,c+r*3+variant,lit_contract=a==0.)
   if c in [0,3,6,8]:
    px=x-.695
    fbox('brick' if variant==0 else 'trimdark',px,z,4.16,.19,7.15,a,.047,.09)
   # Proper cantilever balcony ledge and thin open rail geometry for a
   # minority of units; glass centers remain unobscured.
   if a==0. and c in ([0,3,7] if variant==0 else [1,5,8]):
    for r in [1,2,3]:
     y=1.21+1.76*r;z0=2.0
     block('trimdark',x,y-.635,z0+.37,1.28,.14,.74)
     for dx in [-.55,.55]:
      bar('railing',(x+dx,y-.57,z0+.71),(x+dx,y+.10,z0+.71),.022,7)
      bar('railing',(x+dx,y+.10,z0+.71),(x+dx,y+.10,z0+.16),.021,7)
     for j in range(9):
      xx=x-.51+j*.128
      bar('railing',(xx,y-.54,z0+.71),(xx,y+.10,z0+.71),.010,6)
     bar('railing',(x-.56,y+.10,z0+.71),(x+.56,y+.10,z0+.71),.025,8)
     # Occasional opaque infill panel and externally mounted small trough.
     if (c+r)%3==0:block('teal' if 'teal'in materials else 'green',x,y-.23,z0+.716,1.10,.35,.024)
  for xx in [-7.04,7.04]:fbox('trimdark',xx,z,4.10,.22,7.28,a,.09,.19)
 # Rear/side windows have real jambs and identical building scale.
 for a,x in [(-math.pi/2,-7.2),(math.pi/2,7.2)]:
  for z in [-.96,.96]:
   for r in range(4):window(x,z,1.21+1.76*r,a,r+variant)
  for zz in [-1.86,1.86]:fbox('trimdark',x,zz,4.10,.18,7.30,a,.08,.17)
 # Drains, weathered utility conduits, corner rain leaders; no objects in
 # actual road envelope. Existing parent placement remains unchanged.
 for x in [-6.83,6.83]:
  bar('roofedge',(x,.18,2.105),(x,7.95,2.105),.046,9)
  bar('steel',(x,.18,2.105),(x,.12,2.20),.047,9)
  for y in [1.25,3.2,5.2,7.4]:bar('steel',(x-.08,y,2.08),(x+.08,y,2.08),.019,7)
 # Side service door in ground-level recess (front 36 panes unaltered).
 fbox('shadowglass',7.2,0.,1.02,.92,2.02,math.pi/2,.055,.10)
 fbox('blue',7.2,0.,.99,.80,1.90,math.pi/2,.119,.052)
 fbox('trimlight',7.2,0.,2.05,1.10,.15,math.pi/2,.12,.24)
 fbox('trimdark',7.2,0.,.07,1.05,.13,math.pi/2,.21,.38)
def export(name):
 for (site,k),(v,f) in batches.items():
  if not f:continue
  mesh=bpy.data.meshes.new(site+' '+k);mesh.from_pydata([(x,-z,y) for x,y,z in v],[],f);mesh.update()
  obj=bpy.data.objects.new(site+' · '+k,mesh);bpy.context.collection.objects.link(obj);mesh.materials.append(materials[k])
  uv=mesh.uv_layers.new(name='Metre UV')
  scale=.48 if k=='brick' else 1.65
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
near_shell(0);export('street-tenement-r13-a.glb')
near_shell(1);export('street-tenement-r13-b.glb')
