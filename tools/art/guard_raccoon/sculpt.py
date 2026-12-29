import bpy, bmesh, math, random, os
from mathutils import Vector
from mathutils.noise import noise_vector, noise
from math import sin, cos, pi, exp, sqrt
OUT=os.path.dirname(os.path.abspath(__file__))
random.seed(719)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def smooth(t):return max(0.,min(1.,t))**2*(3-2*max(0.,min(1.,t)))
def mix(a,b,t):return tuple(x+(y-x)*t for x,y in zip(a,b))
def meshobj(name,verts,faces):
 m=bpy.data.meshes.new(name);m.from_pydata(verts,[],faces);m.update()
 bm=bmesh.new();bm.from_mesh(m);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(m);bm.free()
 o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o)
 for f in m.polygons:f.use_smooth=True
 return o
def loft(name,sections,steps=40,noise_amount=0):
 # Swept manually shaped elliptical cross sections perpendicular to local spine.
 verts=[];faces=[]
 for ix,(p,rx,rz) in enumerate(sections):
  p=Vector(p)
  tan=Vector(sections[min(ix+1,len(sections)-1)][0])-Vector(sections[max(ix-1,0)][0]);tan.normalize()
  x=Vector((1,0,0));x=(x-tan*x.dot(tan)).normalized();v=x.cross(tan).normalized()
  for j in range(steps):
   a=2*pi*j/steps;pt=p+x*(rx*cos(a))+v*(rz*sin(a))
   if noise_amount:
    pt+=(pt-p).normalized()*noise(pt*48)*noise_amount
   verts.append(pt)
 for i in range(len(sections)-1):
  for j in range(steps):
   a=i*steps+j;b=i*steps+(j+1)%steps;faces.append((a,b,b+steps,a+steps))
 faces.append(tuple(reversed(range(steps))));faces.append(tuple(range((len(sections)-1)*steps,len(sections)*steps)))
 return meshobj(name,verts,faces)
def interpolate(st,sub=4):
 # Catmull-Rom interpolation of profile, preserving small positive radii.
 rows=[]
 for i in range(len(st)-1):
  a,b,c,d=[st[max(0,min(len(st)-1,k))] for k in (i-1,i,i+1,i+2)]
  A=(*a[0],a[1],a[2]);B=(*b[0],b[1],b[2]);C=(*c[0],c[1],c[2]);D=(*d[0],d[1],d[2])
  for j in range(sub):
   t=j/sub;vals=[.5*((2*v)+(-u+w)*t+(2*u-5*v+4*w-x)*t*t+(-u+3*v-3*w+x)*t*t*t) for u,v,w,x in zip(A,B,C,D)]
   rows.append((vals[:3],max(.002,vals[3]),max(.002,vals[4])))
 rows.append(st[-1]);return rows
def shape(name,st,steps=40,grain=0):return loft(name,interpolate(st),steps,grain)
parts=[]
# Long, arched quadruped silhouette, not a biped mascot.
parts.append(shape('ribcage and hips',[
 ((0,-.254,.306),.055,.065),((0,-.195,.297),.105,.106),((0,-.08,.295),.139,.133),
 ((0,.058,.303),.156,.140),((0,.166,.305),.138,.134),((0,.255,.313),.090,.093),((0,.288,.313),.018,.027)]))
parts.append(shape('neck',[
 ((0,-.12,.315),.09,.096),((0,-.205,.327),.095,.108),((0,-.285,.345),.090,.090),((0,-.351,.349),.045,.056)]))
parts.append(shape('skull to muzzle',[
 ((0,-.205,.35),.034,.046),((0,-.256,.354),.093,.113),((0,-.322,.354),.107,.097),
 ((0,-.375,.345),.081,.067),((0,-.427,.326),.044,.037),((0,-.465,.318),.024,.021),((0,-.482,.318),.007,.010)]))
# Legs with bent joint profiles, tapered mobile limbs, flattened paws.
for side in [-1,1]:
 x=side
 parts.append(shape('foreleg',[
 ((x*.038,-.152,.320),.033,.040),((x*.083,-.163,.277),.052,.055),((x*.103,-.168,.235),.049,.045),((x*.100,-.181,.15),.033,.032),
 ((x*.097,-.203,.082),.025,.023),((x*.097,-.225,.05),.033,.022),((x*.097,-.258,.033),.029,.025),((x*.097,-.278,.031),.005,.009)]))
 parts.append(shape('hindleg',[
 ((x*.042,.14,.338),.043,.050),((x*.083,.156,.286),.072,.075),((x*.107,.17,.25),.068,.073),((x*.117,.144,.146),.044,.036),
 ((x*.109,.205,.083),.027,.023),((x*.108,.168,.044),.034,.022),((x*.108,.125,.032),.029,.024),((x*.108,.105,.032),.006,.009)]))
 # Ear lobes are cupped sheets merged into skull. Irregular rounded contour.
 parts.append(shape('ear',[
 ((x*.071,-.272,.412),.041,.035),((x*.088,-.269,.448),.038,.030),
 ((x*.090,-.266,.477),.031,.027),((x*.086,-.264,.490),.015,.014),((x*.082,-.263,.494),.003,.003)],32))
# Unified silhouette sculpt: remesh, smoothing and decimation. Preserve
# separate tail to allow an articulated animated implementation later.
bpy.ops.object.select_all(action='DESELECT')
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
body=bpy.context.object;body.name='Raccoon_Sculpt_Continuous'
mod=body.modifiers.new('Sculpt union','REMESH');mod.mode='VOXEL';mod.voxel_size=.0035;mod.use_smooth_shade=True
bpy.ops.object.modifier_apply(modifier=mod.name)
mod=body.modifiers.new('Sculpt relaxation','SMOOTH');mod.factor=.76;mod.iterations=23;bpy.ops.object.modifier_apply(modifier=mod.name)
mod=body.modifiers.new('Mobile mesh budget','DECIMATE');mod.ratio=.20;bpy.ops.object.modifier_apply(modifier=mod.name)
tail=shape('Raccoon_Ringed_Tail',[
 ((0,.245,.319),.052,.049),((.006,.302,.317),.069,.065),((.025,.363,.302),.073,.068),
 ((.052,.435,.279),.067,.064),((.077,.50,.251),.059,.057),((.081,.553,.226),.044,.044),
 ((.068,.593,.216),.024,.027),((.054,.615,.219),.004,.005)],48,.0025)
def material(name,color,rough=.7):
 m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough
 return m
fur=material('Coat | baked vertex pigment',(.22,.19,.16),.81)
nodes=fur.node_tree.nodes;links=fur.node_tree.links;p=nodes.get('Principled BSDF')
col=nodes.new('ShaderNodeVertexColor');col.layer_name='FurColor';links.new(col.outputs['Color'],p.inputs['Base Color'])
n=nodes.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=255;n.inputs['Detail'].default_value=3.0;n.inputs['Roughness'].default_value=.73
coord=nodes.new('ShaderNodeTexCoord');links.new(coord.outputs['Generated'],n.inputs['Vector'])
bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.34;bump.inputs['Distance'].default_value=.0035;links.new(n.outputs['Fac'],bump.inputs['Height']);links.new(bump.outputs['Normal'],p.inputs['Normal'])
p.inputs['Sheen Weight'].default_value=.24
def paint(o,is_tail=False):
 o.data.materials.append(fur)
 attr=o.data.color_attributes.new(name='FurColor',type='FLOAT_COLOR',domain='POINT')
 for v in o.data.vertices:
  x,y,z=v.co; a=abs(x)
  grain=noise(Vector((x*138,y*88,z*134)),noise_basis='PERLIN_ORIGINAL')
  mott=noise(Vector((x*16,y*11,z*16)),noise_basis='PERLIN_ORIGINAL')
  base=mix((.035,.025,.018),(.09,.068,.045),smooth((.40-z)*3+.27))
  if is_tail:
   k=(y-.26)/.355
   rings=.5+.5*cos(k*2*pi*4.9+1.6+mott*.32)
   base=mix((.006,.004,.003),(.16,.12,.08),smooth((rings-.29)/.42))
  else:
   if z<.112:base=mix((.018,.012,.008),base,smooth((z-.045)/.072))
   # Pale cheek/snout, forehead, and typical dark eye mask.
   if y<-.224 and z>.245:
    face=smooth((-.224-y)/.085);base=mix(base,(.28,.24,.18),face*.94)
    # Dark almond across side of skull and around eye; narrow muzzle/forehead stripe.
    d=sqrt(((a-.083)/.078)**2+((y+.348)/.106)**2+((z-.355)/.050)**2)
    mask=1-smooth((d-.88)/.24)
    stripe=1-smooth((a-.018)/.018)
    mask*=1-stripe*.80
    base=mix(base,(.008,.006,.005),mask*.995)
    muzzle=smooth((-.404-y)/.056)
    base=mix(base,(.38,.33,.24),muzzle*.77)
    # Ear rim pale and inner coat dark, no painted hard disk.
    if z>.422 and a>.045:
     ed=sqrt(((a-.087)/.035)**2+((z-.460)/.034)**2)
     inward=smooth((-.269-y)/.010)
     base=mix(base,(.035,.022,.018),(1-smooth((ed-.53)/.42))*inward)
   if z>.36 and y>-.19:base=mix(base,(.018,.013,.008),smooth((z-.35)/.09)*.45)
  g=.89+grain*.55+mott*.25
  attr.data[v.index].color=(*[max(.008,min(1,k*g)) for k in base],1)
paint(body);paint(tail,True)
# Eyes seated in orbital sockets; small highlights and black nose molded in
# custom loft profile, subdued physical materials instead of flat primitives.
black=material('Nose and claws',(.026,.019,.016),.37)
eye_mat=material('Iris | dark amber',(.078,.039,.013),.24)
pupil=material('Pupil | glassy black',(.005,.004,.003),.13)
nose=shape('Tactile nose',[((0,-.455,.319),.022,.018),((0,-.477,.321),.028,.018),((0,-.491,.317),.016,.011),((0,-.494,.317),.003,.003)],32)
nose.data.materials.append(black)
def ellipsoid(name,center,scale,mat):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=28,ring_count=14,location=center)
 o=bpy.context.object;o.name=name;o.scale=scale
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 o.data.materials.append(mat)
 for f in o.data.polygons:f.use_smooth=True
 return o
for side in (-1,1):
 # Eyes are positioned on lateral visible orbital surface.
 eye=ellipsoid('Eye '+str(side),(side*.071,-.369,.366),(.016,.017,.014),pupil)
 # Sparse whiskers modeled as tapered visible strands.
 for i in range(5):
  start=Vector((side*.034,-.444+i*.002,.317+i*.006))
  end=Vector((side*(.073+i*.004),-.466+i*.008,.307+i*.010))
  strand=shape('whisker',[(start,.0004,.0004),(start.lerp(end,.48)+Vector((0,-.006,.003)),.00025,.00025),(end,.00010,.00010)],6)
  strand.data.materials.append(black)
 # Five small dark claws on each elongated, raccoon-like forepaw.
 for yy in (-.258,.121):
  for i in range(4):
   xx=side*(.097 if yy<0 else .108)+(i-1.5)*.010
   claw=shape('Digit nail',[((xx,yy,.028),.0052,.004),((xx,yy-.017,.022),.0038,.0038),((xx,yy-.024,.018),.001,.001)],12)
   claw.data.materials.append(black)
# Lower the body and head by shortening the leg segment rather than globally
# flattening anatomy. Transform all mesh data in a common world space.
for o in bpy.context.scene.objects:
 if o.type!='MESH':continue
 inv=o.matrix_world.inverted()
 for v in o.data.vertices:
  w=o.matrix_world@v.co
  w.z-=.055*smooth((w.z-.04)/.20)
  v.co=inv@w
# Export the modeled animal only. Blender scene is separate from application.
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,'raccoon-sculpt.glb'),export_format='GLB',use_selection=True,export_vertex_color='ACTIVE')
print('RACCOON mesh',sum(len(o.data.polygons) for o in bpy.context.selected_objects if o.type=='MESH'))
# Neutral presentation stage, soft physical lighting, two actual renders.
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,.001));floor=bpy.context.object;floor.name='Studio floor';floor.data.materials.append(material('Studio slate',(.065,.083,.086),.83))
def aim(o,pt):o.rotation_euler=(Vector(pt)-o.location).to_track_quat('-Z','Y').to_euler()
def light(name,at,power,size,col):
 bpy.ops.object.light_add(type='AREA',location=at);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.data.color=col;aim(o,(0,0,.25))
light('Key',(-1.3,-1.7,2.1),105,1.3,(1.,.83,.65))
light('Fill',(1.3,-.6,1.25),65,1.0,(.72,.84,1.))
light('Rim',(.5,1.8,1.5),105,.95,(1.,.92,.78))
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=48;scene.cycles.use_denoising=False
scene.world.color=(.20,.20,.20)
scene.render.resolution_x=1000;scene.render.resolution_y=720;scene.render.resolution_percentage=100
scene.view_settings.view_transform='AgX'
bpy.ops.object.camera_add(location=(1.35,-1.46,1.04));cam=bpy.context.object;scene.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=1.32;aim(cam,(0,.055,.219))
scene.render.filepath=os.path.join(OUT,'raccoon-front.png')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT,'raccoon-sculpt.blend'))
bpy.ops.render.render(write_still=True)
cam.location=(1.55,.93,.87);cam.data.ortho_scale=1.30;aim(cam,(0,.06,.22));scene.render.filepath=os.path.join(OUT,'raccoon-side.png')
bpy.ops.render.render(write_still=True)
