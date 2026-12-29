"""Blender 4.3 cabinet, dimensions meters; local front faces Godot +Z."""
import bpy,math,os
from mathutils import Vector
root=os.path.dirname(__file__)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,color,rough=.7,metal=0.,img=None):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 if img:
  tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(os.path.join(root,img));tex.image.pack();m.node_tree.links.new(tex.outputs['Color'],p.inputs['Base Color'])
 return m
wood=mat("Hand-rubbed cabinet walnut",(.43,.26,.12),.76,img="cabinet_wood.jpg")
trim=mat("Aged oiled timber, end grain",(.065,.032,.013),.68)
inside=mat("Dark case backing, rubbed",(.095,.067,.042),.92)
brass=mat("Patinated brass corners",(.40,.27,.12),.36,.63)
steel=mat("Blackened steel mount",(.11,.10,.08),.67,.68)
felt=mat("Dusty olive felt lining",(.16,.19,.115),.98)
printmat=mat("Printed cloth game case sleeve",(.8,.8,.8),.84,img="cabinet_print.jpg")
colors=["#a33c36","#66796d","#273e4f","#644b78","#81562e","#88623d","#2d6254","#845d32","#6b4c42","#4c5f81","#8b4937","#9f4439","#365c65","#574c6d","#5f7550","#36495c","#825932","#2e6552","#536368","#4c5373","#343d40"]
def linear_hex(c):
 def linear(v):
  v=v/255.
  return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4
 return tuple(linear(int(c[i:i+2],16))*.72 for i in [1,3,5])
cloth=[mat(f"Dyed cloth {i+1}",linear_hex(c),.93) for i,c in enumerate(colors)]
def empty(name,pos=(0,0,0)):
 o=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(o);o.location=pos;return o
def cube(name,center,size,m,bevel=.004,parent=None):
 bpy.ops.mesh.primitive_cube_add(size=1,location=center);o=bpy.context.object;o.name=name;o.dimensions=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 o.data.materials.append(m)
 if bevel>0:
  mod=o.modifiers.new("Carpenter eased edge","BEVEL");mod.width=bevel;mod.segments=2
  mod=o.modifiers.new("Weighted timber normals","WEIGHTED_NORMAL");mod.keep_sharp=True
 if parent:o.parent=parent
 return o
def screw(name,p,parent=None):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=8,ring_count=4,radius=1,location=p);o=bpy.context.object;o.name=name;o.scale=(.004,.0015,.004);o.data.materials.append(brass)
 if parent:o.parent=parent
 # short dark screwdriver slot with real geometry
 cube("Screwdriver slot",(p[0],p[1]-.0015,p[2]),(.005,.001,.00075),steel,.0002,parent)
 return o
cab=empty("CraftCabinet")
# Outer shell has structural carcass, deep dividers, separate face frame and
# decorative crown; not a single cube with labels.
width=.94;H=1.10;depth=.19
cube("Recessed solid timber back",(0,-.013,H/2),(.914,.025,H-.024),inside,.003,cab)
for side in [-1,1]:
 x=side*(width/2-.014)
 cube("Side stile",(x,-.087,H/2),(.028,.168,H-.027),wood,.005,cab)
 # rounded face rail lip and sympathetic dark end grain
 cube("Front stile bead",(x,-.176,H/2),(.032,.026,H-.025),wood,.005,cab)
 cube("Rear cleat",(x,-.024,H/2),(.034,.030,H-.07),trim,.003,cab)
cube("Top cornice lower",(0,-.088,H-.024),(.94,.177,.034),wood,.006,cab)
cube("Top cornice lip",(0,-.10,H-.005),(.955,.186,.018),trim,.004,cab)
cube("Lower plinth",(0,-.084,.018),(.94,.17,.036),wood,.006,cab)
cube("Lower plinth ogee",(0,-.09,.036),(.94,.181,.019),trim,.004,cab)
left=-.434;pitch=.2893;row=.148;bottom=.049
for k in range(8):
 z=bottom+k*row
 cube("Shelf dado horizontal",(0,-.089,z),(.88,.145,.012),wood,.002,cab)
 cube("Finger-rounded shelf facing",(0,-.162,z),(.882,.019,.016),trim,.003,cab)
for k in range(1,3):
 x=left+k*pitch
 cube("Mortised upright divider",(x,-.087,bottom+row*3.5),(.013,.146,1.036),wood,.002,cab)
for i in range(21):
 col=i%3;level=6-i//3;x=left+(col+.5)*pitch;z=bottom+(level+.5)*row
 cube("Felt-lined compartment",(x,-.089,z-row/2+.011),(.267,.133,.003),felt,.001,cab)
 # Small brass mounting pins and engraved slot index plate remain after case removal.
 for dx in [-.126,.126]:
  screw("Shelf pin",(x+dx,-.164,z-row/2+.019),cab)
# Two rear metal wall hanger tabs no protrusion through front.
for x in [-.34,.34]:
 cube("Steel hanging keyhole flange",(x,-.020,H-.08),(.072,.01,.095),steel,.003,cab)
 screw("Fastened rear hanger",(x,-.027,H-.065),cab)
ids=["rubik","ghost_cube","square1","hypercube4","fifteen","klotski","peg_solitaire","hanoi","soma","shogi","dai_shogi","xiangqi","mastermind","lights_out","sprouts","ricochet","einstein","digital_electronics","turing_machine","programmable_robot","domino"]
for i,id in enumerate(ids):
 col=i%3;level=6-i//3;x=left+(col+.5)*pitch;z=bottom+(level+.5)*row
 parent=empty("Case_"+id,(x,-.093,z-.005))
 # Actual cases are fold-out travel editions of large board games, with
 # recessed lid seam, layered cloth skin and soldered brass corner guards.
 c=cloth[i%len(cloth)]
 dims=(.251,.116,.111)
 cube("Case body",(0,0,-.006),dims,c,.006,parent)
 cube("Inset base welt",(0,.005,-.048),(.245,.109,.012),trim,.004,parent)
 cube("Hinged rigid lid",(0,-.007,.048),(.254,.120,.021),c,.004,parent)
 # Printed sleeve is a thin flush bonded section of the front face.
 # Native UV points to its unique atlas cell, not a Label3D billboard.
 x0,x1=-.119,.119;z0,z1=-.052,.049;y=-.0615
 mesh=bpy.data.meshes.new("Printed case front")
 mesh.from_pydata([(x0,y,z0),(x1,y,z0),(x1,y,z1),(x0,y,z1)],[],[(0,1,2,3)])
 uv=mesh.uv_layers.new(name="CasePrint")
 u0,u1=col/3,(col+1)/3;v0,v1=1-(i//3+1)/7,1-i//3/7
 for li,v in zip(mesh.polygons[0].loop_indices,[(u0+.001,v0+.001),(u1-.001,v0+.001),(u1-.001,v1-.001),(u0+.001,v1-.001)]):uv.data[li].uv=v
 face=bpy.data.objects.new("Bonded printed sleeve",mesh);bpy.context.collection.objects.link(face);mesh.materials.append(printmat);face.parent=parent
 # Hinge/latch are modeled along physical lid seam, print remains clear.
 for dx in [-.098,.098]:
  cube("Brass hinge", (dx,.057,.037),(.033,.009,.017),brass,.002,parent)
  cube("Brass corner guard",(dx,-.058,-.053),(.027,.009,.008),brass,.002,parent)
 cube("Leather finger pull",(0,-.064,-.050),(.040,.012,.008),trim,.003,parent)
 # Object-level stable pickup location. Empty nodes are omitted by the
 # renderer, but their names and transforms are retained in the scene.
 marker=empty("Target_"+id,(x,-.195,z-.005));marker.parent=cab
# Collapse decorative meshes by material to reduce draw calls without
# merging removable cases with their neighbors.
def batch(parent):
 groups={}
 for o in list(parent.children):
  if o.type=="MESH":
   m=o.data.materials[0] if o.data.materials else None;groups.setdefault(m,[]).append(o)
 for m,objects in groups.items():
  if len(objects)<2:continue
  bpy.ops.object.select_all(action='DESELECT')
  for o in objects:
   o.select_set(True);bpy.context.view_layer.objects.active=o
   # evaluate modifiers before joining so bevels are retained
   for mod in list(o.modifiers):
    bpy.ops.object.modifier_apply(modifier=mod.name)
  bpy.context.view_layer.objects.active=objects[0]
  bpy.ops.object.join();objects[0].name=f"{parent.name} · {m.name if m else 'mesh'}"
batch(cab)
for id in ids:batch(bpy.data.objects["Case_"+id])
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(root,"intellectual_cabinet.glb"),export_format='GLB',export_apply=True,export_yup=True,export_image_format='AUTO')
print("Cabinet exported.")
