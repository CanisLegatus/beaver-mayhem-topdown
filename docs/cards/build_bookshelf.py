"""Rebuild the library rack. python3 build_bookshelf.py OUTPUT.glb (Blender 4.3+, Pillow, DejaVu).
Blender source X/Y/Z -> glTF X/Z/-Y; front of shelf is positive glTF Z; origin centre bottom.
All textures and ornaments authored here, raster illustrations do not enter the APK separately.
"""
import math,sys,os,subprocess,tempfile,random
from pathlib import Path
NAMES=['ЭНЦИКЛОПЕДИЯ','КОСЫНКА','СВОБОДНАЯ ЯЧЕЙКА','ПАУК','ЮКОН','ПИРАМИДА','ТРИ ПИКА','СКОРПИОН','СОРОК РАЗБОЙНИКОВ','КЭНФИЛД','ГОЛЬФ','ВИСТ','БРИДЖ','ПРЕФЕРАНС','ХОЛДЕМ','ПОКЕР С ОБМЕНОМ','ПОДКИДНОЙ','ПЕРЕВОДНОЙ']
COLORS=['224b4b','74562f','354c63','47354e','31504c','765d3b','3e536d','6d493e','634332','774956','405d3c','4a4b70','374e68','573f53','6e4141','695234','36534d','4b5369']
def atlas(path):
 from PIL import Image,ImageDraw,ImageFont
 rng=random.Random(243)
 # 18 rectangular bindings packed into 1024 x 1024; spare horizontal band is quarter-sawn oak.
 im=Image.new('RGB',(1024,1024),(35,40,33))
 f='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
 for i,(name,col) in enumerate(zip(NAMES,COLORS)):
  x=(i%9)*112+2;y=(i//9)*416+2
  strip=Image.new('RGB',(108,412)); pix=strip.load();rgb=tuple(bytes.fromhex(col))
  for t in range(412):
   for j in range(108):
    noise=rng.uniform(-3,3)+1.2*math.cos(j*2.7)+.9*math.sin(t*2.0)+min(j,108-j)*.03
    pix[j,t]=tuple(max(0,min(255,round(v+noise))) for v in rgb)
  d=ImageDraw.Draw(strip)
  gold=(219,185,115);muted=(167,140,90)
  for pos in (10,15,62,69,338,345,395,400):
   d.line((7,pos,101,pos),fill=gold if pos in (15,62,345,395) else muted,width=2)
  # Individual binding foil ornaments, colour-coordinated with the cover volumes.
  sides=3+(i%6); rr=16
  poly=[(54+rr*math.cos(a*2*math.pi/sides-math.pi/2),40+rr*math.sin(a*2*math.pi/sides-math.pi/2)) for a in range(sides)]
  d.polygon(poly,outline=gold,width=2);d.ellipse((48,34,60,46),outline=gold,width=2)
  for j in range(i%3+1):d.line((33,86+j*5,75,86+j*5),fill=muted)
  band=Image.new('RGBA',(232,62),(0,0,0,0));bd=ImageDraw.Draw(band)
  size=25
  while True:
   font=ImageFont.truetype(f,size)
   if bd.textlength(name,font=font)<221:break
   size-=1
  bd.text((116,31),name,font=font,fill=gold,anchor='mm')
  band=band.rotate(90,expand=True);strip.paste(band,(23,94),band)
  d.text((54,370),str(i+1).zfill(2),font=ImageFont.truetype(f,24),fill=gold,anchor='mm')
  im.paste(strip,(x,y))
 px=im.load()
 for y in range(840,1024):
  for x in range(1024):
   knot=.027*(y-924)+math.sin(x*.007+y*.048)
   v=4*math.sin(y*.6+3*math.sin(x*.014)+knot)+3*math.sin(y*.16+2*math.cos(x*.004)) + rng.uniform(-2.2,2.2)
   px[x,y]=(int(92+v),int(64+v*.74),int(42+v*.61))
 im.save(path,quality=88)
def model(output,tex):
 import bpy,bmesh
 from mathutils import Vector
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 def mat(name,rgb,rough=.7,metal=0):
  m=bpy.data.materials.new(name);m.use_nodes=True;s=m.node_tree.nodes.get('Principled BSDF');s.inputs['Base Color'].default_value=(*rgb,1);s.inputs['Roughness'].default_value=rough;s.inputs['Metallic'].default_value=metal;return m
 def textured(name,rough):
  m=mat(name,(1,1,1),rough);n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(tex,check_existing=True);m.node_tree.links.new(n.outputs['Color'],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color']);return m
 cloth=textured('Linen bindings · stamped foil',.78);wood=textured('Oiled quarter-sawn oak',.56)
 paper=mat('Cut paper · ivory',(.76,.68,.48),.87);brass=mat('Brushed antique brass',(.47,.35,.15),.36,.74)
 objects=[]
 def mesh(name,verts,faces,material,bevel=0,uv=None):
  m=bpy.data.meshes.new(name);m.from_pydata(verts,[],faces);m.materials.append(material);m.update()
  obj=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(obj);objects.append(obj)
  layer=m.uv_layers.new(name='Atlas')
  for face in m.polygons:
   for li in face.loop_indices:
    vi=m.loops[li].vertex_index;x,y,z=verts[vi]
    if uv: a,b=uv(vi,x,y,z,face.index)
    else:a,b=(x+.34)/.68,.016+((y+z+.25)*.21)%.145
    layer.data[li].uv=(a,b)
  if bevel:
   mod=obj.modifiers.new('Machined edges','BEVEL');mod.width=bevel;mod.segments=1 if bevel<.001 else 2
   mod=obj.modifiers.new('Corner normals','WEIGHTED_NORMAL');mod.keep_sharp=True
  return obj
 def prism(name,xz,front,back,material,bevel=0):
  n=len(xz);v=[(x,y,z) for y in (front,back) for x,z in xz]
  f=[list(range(n)),list(range(2*n-1,n-1,-1))]+[[i,n+i,n+(i+1)%n,(i+1)%n] for i in range(n)]
  return mesh(name,v,f,material,bevel)
 def rect(x0,x1,z0,z1):return [(x0,z0),(x1,z0),(x1,z1),(x0,z1)]
 prism('Oak · shelf bed',rect(-.325,.325,0,.017),-.09,.09,wood,.0020)
 prism('Oak · rear brace',rect(-.320,.320,.017,.120),.073,.089,wood,.0014)
 for side in (-1,1):
  a=-.325 if side<0 else .311;b=a+.014
  # Stepped corbels; side panels slope away from the worktop.
  profile=[(-.089,.014),(.086,.014),(.086,.319),(.061,.319),(.049,.305),(.045,.230),(.020,.197),(-.009,.181),(-.050,.161),(-.075,.125),(-.089,.124)]
  v=[(x,y,z) for x in (a,b) for y,z in profile];n=len(profile)
  f=[list(range(n-1,-1,-1)),list(range(n,2*n))]+[[i,(i+1)%n,n+(i+1)%n,n+i] for i in range(n)]
  mesh('Carved oak cheek',v,f,wood,.0018)
  for zz in (.065,.101):
   # Round hammered brass pin is flush with the front lip, not a floating plate.
   xx=a+.007
   ring=[(xx+.0025*math.cos(j*math.pi/6),zz+.0025*math.sin(j*math.pi/6)) for j in range(12)]
   prism('Brass · face nail',ring,-.0893,-.088,brass,.0003)
 # Physical widths vary with book length; every binding has curved boards and rolled raised bands.
 rng=random.Random(117)
 widths=[.031+(.004 if i in (0,12,13,16) else rng.uniform(-.002,.003)) for i in range(18)]
 wid=sum(widths); xx=-wid/2
 for i,w in enumerate(widths):
  h=.207+(.038 if i in (0,12,13) else rng.uniform(-.012,.045))
  z0=.0174;z1=z0+h;front=-.066+rng.uniform(-.004,.003);back=.063+rng.uniform(-.006,.003)
  xc=xx+w/2; half=w*.47;xx+=w
  # A single closed polygon outlines the curved spine plus both thin boards (U-section).
  t=.0013;r=.006; poly=[(xc-half,back),(xc-half,front)]
  for j in range(1,11):
   a=math.pi+j*math.pi/10;poly.append((xc+half*math.cos(a),front+r*math.sin(a)))
  poly.extend([(xc+half,back),(xc+half-t,back),(xc+half-t,front+.001)])
  for j in range(1,11):
   a=2*math.pi-j*math.pi/10;poly.append((xc+(half-t)*math.cos(a),front+.001+(r-t)*math.sin(a)))
  poly.append((xc-half+t,back))
  n=len(poly);v=[(x,y,z) for z in (z0,z1) for x,y in poly];faces=[list(range(n-1,-1,-1)),list(range(n,2*n))]
  faces += [[j,(j+1)%n,n+(j+1)%n,n+j] for j in range(n)]
  def uv(vi,x,y,z,fi):
   u=(i%9)*112+2;row=i//9*416+2
   # Only curved external spine carries type. Side panels take a narrow unprinted binding edge.
   strip=max(0,min(1,(x-xc+half)/(2*half))) if fi>=2 and 1<=fi-2<=10 else .035
   return (u+3+101*strip)/1024,1-(row+3+404*(1-(z-z0)/h))/1024
  mesh('Volume %02d · cloth case'%(i+1),v,faces,cloth,0,uv)
  prism('Book block · leaves',rect(xc-half+t+.0004,xc+half-t-.0004,z0+.0017,z1-.0017),front+.0015,back-.0015,paper,.00045)
  for f in (.166,.832):
   # Raised gold head-bands follow the convex spine for the full book width.
   vv=[]
   for j in range(11):
    a=math.pi+j*math.pi/10
    for dz in (0,.001):
     vv.append((xc+(half+.00006)*math.cos(a),front+(r+.00012)*math.sin(a),z0+h*f+dz))
   mesh('Gilt raised band',vv,[[2*j,2*j+2,2*j+3,2*j+1] for j in range(10)],brass)
 for ob in objects:
  bpy.context.view_layer.objects.active=ob
  for mod in list(ob.modifiers):bpy.ops.object.modifier_apply(modifier=mod.name)
 bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join()
 bpy.context.object.name='Guardhouse · eighteen-volume field library'
 # Ensure consistently oriented shells after bevel operations.
 bm=bmesh.new();bm.from_mesh(bpy.context.object.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(bpy.context.object.data);bm.free()
 bpy.ops.export_scene.gltf(filepath=output,export_format='GLB',export_animations=False,export_cameras=False,export_lights=False,export_yup=True)
if __name__=='__main__':
 if '--' in sys.argv:
  out,tex=sys.argv[sys.argv.index('--')+1:];model(out,tex)
 else:
  out=os.path.abspath(sys.argv[1])
  with tempfile.TemporaryDirectory() as d:
   tex=str(Path(d)/'archive-atlas.jpg');atlas(tex)
   subprocess.run(['blender','-b','--factory-startup','-t','2','--python-exit-code','1','-P',str(Path(__file__).resolve()),'--',out,tex],check=True)

