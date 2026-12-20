"""Reproject a strict Sculta high mesh onto a Sculta game mesh (no geometry generation).
Usage: blender -b -t 2 -P tools/guard_sculta/bake_companion.py -- LOW HIGH OUT.glb SIZE standing|rest
Produces four independent texture proofs and a glTF-packed ORM texture beside OUT.
"""
from pathlib import Path
import math
import json
import struct
import sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

args=sys.argv[sys.argv.index("--")+1:]
lo,hi,out,size,pose,*lod=args
lo,hi,out=map(Path,(lo,hi,out))
size=int(size)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(hi))
src=next(o for o in bpy.context.scene.objects if o.type=="MESH" and o.name=="hounds_coat")
mw=src.matrix_world.copy()
wn=(mw.to_3x3().inverted_safe()).transposed()
P=[mw @ v.co for v in src.data.vertices]
N=[(wn@v.normal).normalized() for v in src.data.vertices]
src.data.calc_loop_triangles()
Faces=[tuple(t.vertices) for t in src.data.loop_triangles]
tree=BVHTree.FromPolygons(P,Faces,all_triangles=True)
high_face_count=len(Faces)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(lo))
body=next(o for o in bpy.context.scene.objects if o.type=="MESH" and o.name=="hounds_coat")
if lod:
    # Optional Hullyeah QEM source is explicitly reprojected from high;
    # pass a final trim modifier only for distant silhouettes.
    original=set(bpy.context.scene.objects)
    bpy.data.objects.remove(body,do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=lod[0])
    body=next(o for o in bpy.context.scene.objects if o not in original and o.type=="MESH")
    body.name="hounds_coat"
    if len(lod)>1 and lod[1]=="distant":
        decorative=("claw_", "pad_", "tooth_", "whisker_", "coat_guard_hair_", "engraving_", "tear_line_", "wet_glint_", "upper_eye_folds_", "muzzle_guard_")
        for ob in list(bpy.context.scene.objects):
            if ob.name.startswith(decorative):bpy.data.objects.remove(ob,do_unlink=True)
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True);bpy.context.view_layer.objects.active=body
m=body.data
# A non-overlapping atlas only. This modifies UVs, not Sculta topology.
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=1.42,island_margin=.005,area_weight=.05,correct_aspect=False)
bpy.ops.uv.pack_islands(rotate=True,scale=True,margin=.005,margin_method="FRACTION",shape_method="CONCAVE")
bpy.ops.object.mode_set(mode="OBJECT")
uv=m.uv_layers.active
m.calc_loop_triangles()
m.calc_tangents(uvmap=uv.name)
uv=m.uv_layers.active
B=body.matrix_world
BW=B.to_3x3()
BN=BW.inverted_safe().transposed()
diffuse=np.zeros((size,size,3),dtype=np.float32)
height=np.zeros((size,size),dtype=np.float32)
rough=np.zeros((size,size),dtype=np.float32)
ao=np.zeros((size,size),dtype=np.float32)
normal=np.zeros((size,size,3),dtype=np.float32)
filled=np.zeros((size,size),dtype=bool)
front_height=.232 if pose=="standing" else 0.

def sm(a,b,x):
    t=min(1.,max(0.,(x-a)/(b-a)))
    return t*t*(3-2*t)

def blend(a,b,t):
    return tuple(x+(y-x)*t for x,y in zip(a,b))

def field(x,y,seed):
    # Independent integer-lattice value noise: no trigonometric
    # wallpaper/picket bands or shared octave phase between body zones.
    i=math.floor(x);j=math.floor(y)
    u=x-i;v=y-j
    u=u*u*(3-2*u);v=v*v*(3-2*v)
    pairs=[]
    for a,b in [(i,j),(i+1,j),(i,j+1),(i+1,j+1)]:
        k=((a*374761393)^(b*668265263)^(seed*1442695041)) & 0xFFFFFFFF
        k=((k^(k>>13))*1274126177)&0xFFFFFFFF
        pairs.append(((k^(k>>16))&0xFFFF)/32767.5-1.)
    a,b,c,d=pairs;a+=(b-a)*u;c+=(d-c)*u
    return a+(c-a)*v

def paint(pos):
    x,z,y=pos
    z=-z
    u=y-front_height if y>.22 else y*.67
    sx=abs(z)
    cheek=sm(.207,.301,x)*sm(.290,.420,u)
    fore=sm(.058,.132,x)*(1-sm(.181,.251,x))*(1-sm(.080,.145,u))
    rear=(1-sm(-.184,-.097,x))*(1-sm(.073,.168,u))
    ear=sm(.407,.505,u)*(1-sm(.139,.202,x))
    h=.56*field(x*34+u*6, (z+.68*u)*39,2903)+.29*field(x*109-z*37,(z+u)*124,3811)+.15*field(x*283,y*339+z*181,2957)
    # Fur on the saddle lies back; cheek fibers fan down and outward;
    # paws are covered in shorter fibers that follow the long axis.
    ax=(x+.18*u)*71
    across=(y+.55*z+.014*field(x*11,z*15,4001))*1240
    cheek_ax=(x+.57*u)*113
    cheek_across=(z-.42*u+.010*field(x*21,z*29,2969))*1710
    leg_ax=y*104
    leg_across=(x+.70*z+.003*field(y*26,z*32,4273))*1641
    leg=max(fore,rear)
    along=ax+(cheek_ax-ax)*cheek+(leg_ax-ax)*leg
    roll=across+(cheek_across-across)*cheek+(leg_across-across)*leg
    long=field(along*(1+ear*.30),roll,5171)
    short=field(along*1.67+u*93,roll*1.28+z*303,6469)
    fibers=long*.64+short*.36
    tan=(.335,.133,.049);tobacco=(.195,.065,.022);dark=(.033,.026,.023)
    cream=(.68,.64,.54);gray=(.354,.342,.308)
    c=blend(tan,tobacco,.31+.29*h)
    saddle=sm(.133,.247,u+.018*field(x*19,z*17,899)+.019*h)*(1-sm(.053,.121,sx))*(1-sm(.051,.188,x))
    muzzle_black=sm(.156,.208,x)*sm(.387,.430,u+.006*h)*(.82-.3*sx)
    coat_ear=sm(.062,.098,sx)*sm(.314,.411,u)*(1-sm(.177,.225,x))
    crease=sm(.368,.397,u)*sm(.218,.246,x)*(1-sm(.279,.307,x))*sm(.060,.078,sx)
    c=blend(c,dark,max(saddle*.98,muzzle_black*.69,coat_ear*.78,crease*.20))
    chest=sm(.107,.171,x)*(1-sm(.024,.081,sx))*sm(.128,.187,u)*(1-sm(.282,.339,u))
    stripe=sm(.223,.298,x)*(1-sm(.003,.018,abs(z-.008+.0024*h)))*sm(.342,.365,u)*(1-sm(.415,.457,u))
    socks=(1-sm(.050,.101,y+.009*h))*max(sm(.193,.329,x),(1-sm(-.121,-.077,x))*.65)
    c=blend(c,cream,max(chest*.96,stripe*.22,socks*.63))
    muzzle=sm(.266,.359,x)*sm(.304,.333,u)*(1-sm(.358,.409,u))
    salt=sm(-.27,.64,.59*fibers+.23*h+field(y*479+z*127,x*363,7001)*.18)
    gray=blend(gray,(.62,.585,.54),salt*.53)
    c=blend(c,gray,muzzle*.83)
    gray_freckle=sm(.303,.357,x)*sm(.020,.036,sx)*(1-sm(.345,.386,u))
    c=blend(c,tobacco,gray_freckle*sm(.30,.66,h)*.47)
    f=1+h*.22+fibers*(.19+.105*muzzle)
    return tuple(q*f for q in c),.81-.12*h-.086*fibers,fibers

def bary_hit(p,a,b,c):
    ab=b-a;ac=c-a;ap=p-a
    aba=ab.dot(ab);acb=ac.dot(ab);acc=ac.dot(ac)
    den=aba*acc-acb*acb
    if den<1e-14:return (1.,0.,0.)
    v=(acc*ap.dot(ab)-acb*ap.dot(ac))/den
    w=(aba*ap.dot(ac)-acb*ap.dot(ab))/den
    return 1.-v-w,v,w

number=0
for tri in m.loop_triangles:
    loops=tri.loops
    tex=[uv.data[j].uv*size-Vector((.50,.50)) for j in loops]
    p0,p1,p2=(B@m.vertices[i].co for i in tri.vertices)
    nv=[(BN@m.corner_normals[j].vector).normalized() for j in loops]
    tv=[(BW@m.loops[j].tangent).normalized() for j in loops]
    if any(not (math.isfinite(q.x) and math.isfinite(q.y)) for q in tex):continue
    x0=max(0,math.ceil(min(v.x for v in tex)));x1=min(size-1,math.floor(max(v.x for v in tex)))
    y0=max(0,math.ceil(min(v.y for v in tex)));y1=min(size-1,math.floor(max(v.y for v in tex)))
    u0,v0=tex[0];u1,v1=tex[1];u2,v2=tex[2]
    dx1=u1-u0;dy1=v1-v0;dx2=u2-u0;dy2=v2-v0
    dd=dx1*dy2-dx2*dy1
    if abs(dd)<1e-10:continue
    for j in range(y0,y1+1):
        for i in range(x0,x1+1):
            u=((i-u0)*dy2-(j-v0)*dx2)/dd
            v=((j-v0)*dx1-(i-u0)*dy1)/dd
            w=1-u-v
            if min(w,u,v)<-.000001:continue
            filled[j,i]=True;number+=1
            base=p0*w+p1*u+p2*v
            nn=(nv[0]*w+nv[1]*u+nv[2]*v).normalized()
            tangent=(tv[0]*w+tv[1]*u+tv[2]*v).normalized()
            bitangent=nn.cross(tangent).normalized()*m.loops[loops[0]].bitangent_sign
            hit,fh,idx,dist=tree.ray_cast(base+nn*.015,-nn,.031)
            if hit is None:
                hit,fh,idx,dist=tree.find_nearest(base,.022)
            hn=nn
            if hit is not None:
                a,b,c=Faces[idx]
                ha,hb,hc=bary_hit(hit,P[a],P[b],P[c])
                candidate=(N[a]*ha+N[b]*hb+N[c]*hc).normalized()
                if candidate.dot(nn)>.80:hn=nn.lerp(candidate,.58).normalized()
                else:hit=base
            else:hit=base
            albedo, rr, grain=paint(hit)
            ht=hn+tangent*(grain*.071)+bitangent*(field(hit.x*509+hit.z*24,hit.y*764,7501)*.055)
            ht.normalize()
            diffuse[j,i]=albedo;rough[j,i]=rr
            normal[j,i]=((ht.dot(tangent)+1)/2,(ht.dot(bitangent)+1)/2,(ht.dot(nn)+1)/2)
            safe=hit+hn*.004
            shield=0.
            for s,t in [(1.,0.),(.25,.96),(-.81,.59),(-.81,-.59),(.25,-.96)]:
                d=(hn*.56+tangent*s*.83+bitangent*t*.83).normalized()
                _,_,_,gap=tree.ray_cast(safe,d,.158)
                if gap is not None:shield+=1.0-gap/.158
            ao[j,i]=max(.69,1-shield*.064)
            height[j,i]=(base-hit).dot(nn)
print(f"Normal/AO raycast from {high_face_count} high triangles to {len(m.loop_triangles)} low triangles; {number} chart texels",flush=True)
if not size*size*.30<np.count_nonzero(filled)<size*size*.96:raise RuntimeError("Unexpected atlas coverage")
# Dilate border into UV padding. There is no wrap across atlas edges.
allmaps=np.dstack((diffuse,normal,rough,ao,height))
work_mask=filled.copy()
for round in range(7):
    last=work_mask.copy()
    for ax,d in [(0,1),(0,-1),(1,1),(1,-1)]:
        shifted=np.roll(last,d,axis=ax)
        if ax==0:shifted[0 if d>0 else -1,:]=False
        else:shifted[:,0 if d>0 else -1]=False
        target=~work_mask&shifted
        allmaps[target]=np.roll(allmaps,d,axis=ax)[target]
        work_mask[target]=True
allmaps[~work_mask]=(.3,.18,.1,.5,.5,1.,.75,1.,0.)
def rgb(a):
    return np.repeat(a[:,:,None],3,axis=2)

def image(name,buf,linear):
    height,width=buf.shape[:2]
    f=bpy.data.images.new(name,width,height,alpha=False)
    if linear:f.colorspace_settings.name="Non-Color"
    else:
        f.colorspace_settings.name="sRGB"
        # Blender byte image stores nonlinear values; writes are ordinarily
        # through source space. Use exact sRGB file quantization.
        buf=np.where(buf<=.0031308,12.92*buf,1.055*np.maximum(0.,buf)**(1/2.4)-.055)
    arr=np.ones((height,width,4),dtype=np.float32);arr[:,:,:3]=buf.clip(0.,1.)
    f.pixels.foreach_set(arr.reshape(-1))
    f.filepath_raw=str(out.parent/(out.stem+"-"+name+".png"));f.file_format="PNG";f.save()
    f.pack()
    return f

albedo=image("albedo",allmaps[:,:,:3],False)
normals=image("normal",allmaps[:,:,3:6],True)
image("roughness",rgb(allmaps[:,:,6]),True)
image("ao",rgb(allmaps[:,:,7]),True)
orm=image("orm",np.dstack((allmaps[:,:,7],allmaps[:,:,6],np.zeros((size,size)))),True)
coat=body.data.materials[0]
coat.use_nodes=True;nt=coat.node_tree
sh=next(o for o in nt.nodes if o.type=="BSDF_PRINCIPLED")
def connect(tex):
    t=nt.nodes.new("ShaderNodeTexImage");t.image=tex;return t
nt.links.new(connect(albedo).outputs["Color"],sh.inputs["Base Color"])
nm=nt.nodes.new("ShaderNodeNormalMap");nm.inputs["Strength"].default_value=.48
nt.links.new(connect(normals).outputs["Color"],nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"],sh.inputs["Normal"])
ormtex=connect(orm)
split=nt.nodes.new("ShaderNodeSeparateColor")
nt.links.new(ormtex.outputs["Color"],split.inputs["Color"])
nt.links.new(split.outputs["Green"],sh.inputs["Roughness"])
nt.links.new(split.outputs["Blue"],sh.inputs["Metallic"])
settings=bpy.data.node_groups.new("glTF Material Output","ShaderNodeTree")
settings.interface.new_socket(name="Occlusion",in_out="INPUT",socket_type="NodeSocketFloat")
oc=nt.nodes.new("ShaderNodeGroup");oc.node_tree=settings
nt.links.new(split.outputs["Red"],oc.inputs["Occlusion"])
# Original brown iris with circumferential pigment fibers, dark central
# pupil, limbal ring and moist corneal luster. Keep the sculptured surface
# recessed; separate texture rather than a protruding pupil button.
def live_material(node_prefix):
    return next((o.data.materials[0] for o in bpy.context.scene.objects
        if o.type=="MESH" and o.name.startswith(node_prefix) and o.data.materials),None)

iris_material=live_material("iris_")
if iris_material:
    sz=96
    yy,xx=np.indices((sz,sz))
    vx=(xx+.5)/sz*2-1;vy=(yy+.5)/sz*2-1
    r=np.sqrt(vx*vx+vy*vy);a=np.arctan2(vy,vx)
    fiber=(np.sin(a*83+r*15)+np.sin(a*117-r*21)+np.cos(a*61-r*10))/3
    grain=(.45+.23*np.sin(a*17+r*8)+.15*fiber+np.sin(r*28)*.10).clip(.16,.88)
    field=np.dstack((.145+grain*.24,.062+grain*.11,.028+grain*.052))
    boundary=((r-.397)*15.).clip(0,1)*((.985-r)*9).clip(0,1)
    field=(field*boundary[:,:,None]+np.array([.0085,.0055,.0039])*(1-boundary[:,:,None]))
    t=image("iris-pigment",field,False)
    nt=iris_material.node_tree;sh=next(o for o in nt.nodes if o.type=="BSDF_PRINCIPLED")
    sh.inputs["Roughness"].default_value=.30
    sh.inputs["Coat Weight"].default_value=.14
    sh.inputs["Coat Roughness"].default_value=.22
    im=nt.nodes.new("ShaderNodeTexImage");im.image=t
    nt.links.new(im.outputs["Color"],sh.inputs["Base Color"])
    for ob in bpy.context.scene.objects:
        if ob.type!="MESH" or not ob.name.startswith("iris_"):continue
        model=ob.data;uv_eye=model.uv_layers.active or model.uv_layers.new()
        p=[ob.matrix_world@v.co for v in model.vertices]
        xmi,xma=min(v.x for v in p),max(v.x for v in p)
        ymi,yma=min(v.z for v in p),max(v.z for v in p)
        for i,loop in enumerate(model.loops):
            v=p[loop.vertex_index]
            uv_eye.data[i].uv=((v.x-xmi)/max(.001,xma-xmi),(v.z-ymi)/max(.001,yma-ymi))
# Small pebbled nasal surface. Unequal U/V feature spacing produces
# luster along the bridge, with a damp lower reflectance band near nares.
nose_material=live_material("wet_nose")
if nose_material:
    sz=96
    yy,xx=np.indices((sz,sz));rgen=np.random.default_rng(9989)
    h=np.sin(xx*.66+np.sin(yy*.81))*.35+np.cos(yy*1.04+np.cos(xx*.53))*.25+rgen.uniform(-1,1,(sz,sz))*.25
    dy,dx=np.gradient(h)
    nn=np.dstack((-dx*.31,-dy*.46,np.ones((sz,sz))))
    nn=nn/(np.linalg.norm(nn,axis=2)[:,:,None])
    nose_norm=image("nose-pebble",nn*.5+.5,True)
    nose_rough=image("nose-roughness",rgb((.315+yy/sz*.095+h*.088).clip(.19,.49)),True)
    nt=nose_material.node_tree;sh=next(o for o in nt.nodes if o.type=="BSDF_PRINCIPLED")
    nm=nt.nodes.new("ShaderNodeNormalMap");nm.inputs["Strength"].default_value=.62
    for field,img,socket in [(nm,nose_norm,"Color"),(sh,nose_rough,"Roughness")]:
        im=nt.nodes.new("ShaderNodeTexImage");im.image=img
        nt.links.new(im.outputs["Color"],field.inputs[socket])
    nt.links.new(nm.outputs["Normal"],sh.inputs["Normal"])
    for ob in bpy.context.scene.objects:
        if ob.type!="MESH" or not ob.name.startswith("wet_nose"):continue
        model=ob.data;uv_nose=model.uv_layers.active or model.uv_layers.new()
        for i,l in enumerate(model.loops):
            p=ob.matrix_world@model.vertices[l.vertex_index].co
            uv_nose.data[i].uv=((p.y+.036)/.072,(p.z-.339-front_height)/.057)
# Coordinates and normals unchanged. Batch only for the target; high
# and low authentic Sculta sources remain independent art outputs.
objs=[o for o in bpy.context.scene.objects if o.type=="MESH"]
bpy.ops.object.select_all(action="DESELECT")
primary_uv=uv.name
for ob in objs:
    u=ob.data.uv_layers.active or ob.data.uv_layers.new()
    u.name=primary_uv
fur=[o for o in objs if o.name.startswith("coat_guard_hair_")]
if fur:
    for ob in fur:ob.select_set(True)
    bpy.context.view_layer.objects.active=fur[0]
    bpy.ops.object.join()
    fur[0].name="FurDetail"
if pose=="rest":
    bpy.ops.object.select_all(action="DESELECT")
    for ob in bpy.context.scene.objects:
        if ob.type=="MESH" and ob.name!="FurDetail":ob.select_set(True)
    bpy.context.view_layer.objects.active=body
    bpy.ops.object.join()
    body.name="Zhuchka"
bpy.ops.export_scene.gltf(filepath=str(out),export_format="GLB",
                         export_apply=True,export_tangents=True,
                         export_vertex_color="NONE")

# Guard against material-name collisions with orphan high-stage datablocks.
with out.open("rb") as baked:
    if baked.read(4)!=b"glTF":raise RuntimeError("Missing GLB header")
    baked.read(8);n,kind=struct.unpack("<II",baked.read(8))
    doc=json.loads(baked.read(n))
used={primitive["material"] for mesh in doc["meshes"] for primitive in mesh["primitives"]}
exported=[doc["materials"][idx] for idx in used]
def shipped(prefix):
    return next(m for m in exported if m.get("name","").startswith(prefix))
assert "baseColorTexture" in shipped("iris")["pbrMetallicRoughness"], "Iris paint orphaned at export"
assert "normalTexture" in shipped("nasal_leather"), "Wet nasal microtexture orphaned at export"
assert "metallicRoughnessTexture" in shipped("nasal_leather")["pbrMetallicRoughness"], "Nasal roughness orphaned at export"
assert "normalTexture" in shipped("coat"), "High-projected coat material missing"
assert "occlusionTexture" in shipped("coat"), "Coat occlusion missing"
