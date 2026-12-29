"""Authored replacement-cell flashlight, cell and fitted cradle; Blender 4.3.
All geometry in metres. Blender Z-up to glTF Y-up; light axis +Y -> glTF -Z.
Run: blender -b -t 2 -P tools/guard_flashlight_r29/author.py
"""
import bpy, math, os
from PIL import Image, ImageDraw, ImageFont
from mathutils import Vector
from math import sin, cos, pi
from pathlib import Path
out=Path.cwd()/'assets/jobs/guard'
def reset():
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,rough,metal=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    return m
bronze=mat('Aged olive anodised aluminium',(.16,.18,.115),.35,.76)
dark=mat('Machined charcoal alloy',(.049,.058,.056),.29,.83)
rubber=mat('Fine-grained dark elastomer',(.018,.021,.019),.72)
rim=mat('Satin machined aluminium highlight',(.34,.36,.33),.31,.84)
reflect=mat('Polished reflector',(.81,.83,.80),.11,.98)
glass=mat('Coated optical glass',(.40,.58,.61),.065,.16)
gp=glass.node_tree.nodes.get('Principled BSDF');gp.inputs['Transmission Weight'].default_value=0.;gp.inputs['Alpha'].default_value=.19;gp.inputs['IOR'].default_value=1.46;glass.surface_render_method='DITHERED'
label=mat('Warm stamped cream paint',(.82,.77,.52),.61)
led=mat('Amber-white ceramic diode',(.95,.83,.39),.28)
bas=mat('Protected olive green battery sleeve',(.13,.25,.19),.54)
nickel=mat('Nickel plated electrical contacts',(.64,.65,.60),.26,.9)
cellseal=mat('Dark insulating polymer gasket',(.04,.04,.025),.72)
traymat=mat('Moulded worn Bakelite cradle',(.19,.109,.053),.47)
traydark=mat('Cradle recessed well',(.07,.053,.035),.64)
# Maker and electrical markings are printed into the base-color map of the
# actual curved shell. There is no separate plaque, plane, or raised text mesh.
def painted(name, material, base, size, lines, planar=False):
    # Blender colors are linear; encoded PNG values are sRGB.
    def srgb(c):return round(255*(12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055))
    img=Image.new('RGB',size,tuple(srgb(v) for v in base))
    draw=ImageDraw.Draw(img)
    ink=tuple(srgb(v) for v in (.82,.77,.52))
    fontfile='/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf'
    for label_,u,v,px in lines:
        f=ImageFont.truetype(fontfile,px)
        draw.text((size[0]*u,size[1]*(1-v)),label_,font=f,fill=ink,anchor='mm')
    # Pack generated image into the GLB with the authored material.
    import tempfile
    texture_stem={'TAIGA field grip print':'grip-print',
        'Protected cell sleeve printed legend':'cell-print',
        'Three slot cradle printed legends':'tray-print'}[name]
    with tempfile.TemporaryDirectory() as tmp:
        png=Path(tmp)/(texture_stem+'.png')
        img.save(png)
        pic=bpy.data.images.load(str(png));pic.name=name;pic.pack()
    m=material.copy();m.name=name+' | printed PBR shell'
    nodes=m.node_tree.nodes;pic_node=nodes.new('ShaderNodeTexImage');pic_node.image=pic
    m.node_tree.links.new(pic_node.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
    return m

def cylindrical_uv(ob,n,positions,lo,hi):
    layer=ob.data.uv_layers.new(name='Surface print UV').data
    for polygon in ob.data.polygons:
        # Keep seam continuity by assigning the very first vertex U=1 on
        # only the last angular quad, rather than interpolating across U=0.
        ring=[ob.data.loops[k].vertex_index%n for k in polygon.loop_indices]
        wraps=(n-1 in ring and 0 in ring and len(ring)==4)
        for k in polygon.loop_indices:
            i=ob.data.loops[k].vertex_index
            u=float(i%n)/n
            if wraps and i%n==0:u=1.
            layer[k].uv=(u,(positions[i][2]-lo)/(hi-lo))

def planar_uv(ob,w,d):
    uv=ob.data.uv_layers.new(name='Planar print UV').data
    for loop in ob.data.loops:
        p=ob.data.vertices[loop.vertex_index].co
        uv[loop.index].uv=(p.x/w+.5,p.y/d+.5)
def mesh(name,verts,faces,material,smooth=True):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces);me.update()
    ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);ob.data.materials.append(material)
    for p in me.polygons:p.use_smooth=smooth
    return ob
def lathe(name, profile, m, loc=(0,0,0), n=72, cap=False, ridges=0):
    vs=[]; fs=[]
    for z,r in profile:
        for i in range(n):
            a=2*pi*i/n; rr=r
            if ridges and r>0:rr+=.00048*(.5+.5*cos(ridges*a))
            vs.append((loc[0]+rr*cos(a),loc[1]+rr*sin(a),loc[2]+z))
    for j in range(len(profile)-1):
        for i in range(n):fs.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    if cap:fs.extend([tuple(reversed(range(n))),tuple((len(profile)-1)*n+i for i in range(n))])
    ob=mesh(name,vs,fs,m)
    if m.use_nodes and any(nod.type=='TEX_IMAGE' for nod in m.node_tree.nodes):
        cylindrical_uv(ob,n,vs,profile[0][0]+loc[2],profile[-1][0]+loc[2])
    return ob
def oval_block(name,x,y,z,w,d,h,rad,m):
    points=[]
    for cx,cy,a0 in [(w/2-rad,d/2-rad,0),(-w/2+rad,d/2-rad,90),(-w/2+rad,-d/2+rad,180),(w/2-rad,-d/2+rad,270)]:
        for j in range(9):
            a=math.radians(a0+j*90/8);points.append((cx+rad*cos(a),cy+rad*sin(a)))
    vs=[];n=len(points)
    for zz,ss in [(0,.96),(.001,1),(h-.001,1),(h,.96)]:
        vs.extend((x+xx*ss,y+yy*ss,z+zz) for xx,yy in points)
    fs=[tuple(reversed(range(n)))]
    for j in range(3):
        fs.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for i in range(n))
    fs.append(tuple(3*n+i for i in range(n)))
    ob=mesh(name,vs,fs,m)
    if m.use_nodes and any(nod.type=='TEX_IMAGE' for nod in m.node_tree.nodes):planar_uv(ob,w,d)
    return ob
def export(name, flashlight=False):
    if flashlight:
        from mathutils import Matrix
        R=Matrix.Rotation(-pi/2,4,'X')
        for ob in bpy.context.scene.objects:ob.matrix_world=R@ob.matrix_world
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=str(out/name),export_format='GLB',use_selection=True,export_yup=True,export_apply=True,export_materials='EXPORT')
reset()
# Host profile, all ridges and seams are actual machined contour geometry.
lathe('Continuous alloy handle with shoulder', [(-.086,.0146),(-.0845,.0163),(-.080,.0165),(-.076,.0162),(-.071,.0156),(-.069,.016),(.020,.016),(.023,.0168),(.039,.0172),(.045,.0187),(.054,.0208),(.059,.0216),(.094,.0216),(.098,.0206),(.098,.0191),(.058,.0189),(.057,.003)],bronze,cap=True)
lathe('Tail cap threaded shoulder', [(-.092,.0143),(-.090,.0165),(-.087,.017),(-.079,.017),(-.077,.0164)],dark,cap=True,n=96,ridges=32)
lathe('Tail seal and joint', [(-.077,.0163),(-.076,.0168),(-.075,.0168),(-.074,.0163)],rubber)
# Grooved grip is built as a continuous indexed mesh with crossed milling.
p=[];f=[];n=120;nz=56
for j in range(nz):
    z=-.067+j*.080/(nz-1)
    for i in range(n):
        a=2*pi*i/n
        edge=min(1,j/3,(nz-1-j)/3)
        r=.0163+edge*.00065*(.5+.25*cos(a*30+z*620)+.25*cos(a*30-z*620))
        p.append((r*cos(a),r*sin(a),z))
for j in range(nz-1):
    for i in range(n):f.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
grip_print=painted('TAIGA field grip print',dark,(.049,.058,.056),(1024,768),[
    ('TAIGA',.750,.50,54),('T-18 / FIELD',.750,.40,29)])
grip=mesh('Cross-milled diamond texture grip',p,f,grip_print)
cylindrical_uv(grip,n,p,-.067,.013)
for z in [-.070,.015,.037,.048,.062,.066,.070,.081]:
    lathe('Turned fine circumferential shoulder',[(z-.001,.0165 if z<.04 else .0214),(z,.0172 if z<.04 else .0222),(z+.001,.0165 if z<.04 else .0214)],rim if z in [.015,.048,.081] else dark)
lathe('Front bezel scalloped anti-roll',[(.085,.0208),(.086,.0218),(.096,.0218),(.098,.021),(.098,.0182),(.095,.0182)],dark,n=96,ridges=24)
lathe('Brushed optic retaining ring',[(.095,.0192),(.096,.0198),(.097,.0196),(.097,.0184),(.095,.0183)],rim)
lathe('Optical reflector parabola',[(.060,.0032),(.062,.0057),(.066,.0102),(.073,.0144),(.082,.0173),(.094,.0185)],reflect)
lathe('Central diode board seat',[(.059,.004),(.060,.0045),(.061,.004)],rim,cap=True)
oval_block('Squared amber ceramic LED',0,0,.061,.003,.003,.0009,.00045,led)
# Thin actual transparent lens closed with a shaded solid, not a painted disk.
lathe('Polished optical lens',[(.093,.01825),(.0934,.0188),(.0949,.0188),(.0952,.01825)],glass,cap=True)
# Switch sits atop the broad body (old tube's local -Y face).
oval_block('Recessed oval switch surround',0,-.0158,.022,.019,.004,.015,.0018,dark)
oval_block('Rubber click switch',0,-.0179,.026,.014,.0038,.010,.0015,rubber)
# The maker legend is already printed into the curved grip material.
export('flashlight-r29.glb',True)
reset()
cell_print=painted('Protected cell sleeve printed legend',bas,(.13,.25,.19),(512,768),[
    ('+',.750,.77,47),('18650',.750,.60,37),('3.7 V',.750,.50,32),
    ('Li-ion',.750,.40,31),('−',.750,.21,45)])
lathe('Protected rechargeable cell body',[(0,.0085),(.0007,.0092),(.002,.00945),(.065,.00945),(.066,.0090),(.0663,.0086)],cell_print,cap=True)
lathe('Crimped bottom nickel pole',[(0,.0078),(.0003,.009),(.0015,.009),(.002,.0085)],nickel,cap=True)
lathe('Top insulating shoulder',[(.0645,.0085),(.0655,.0091),(.0665,.0081),(.0665,.0048)],cellseal,cap=True)
lathe('Raised positive terminal',[(.066,.0037),(.0665,.0044),(.0678,.0043),(.0684,.0036)],nickel,cap=True)
# Contrasting molded terminal stripes framing the UV-printed sleeve.
lathe('Top identification stripe',[(.057,.00947),(.061,.00947)],label)
lathe('Bottom serial stripe',[(.006,.00947),(.008,.00947)],cellseal)
export('battery-r29.glb')
reset()
tray_print=painted('Three slot cradle printed legends',traymat,(.19,.109,.053),(1024,512),[
    ('1',(-.042/.130)+.5,.115,33),('2',.5,.115,33),('3',(.042/.130)+.5,.115,33),
    ('TAIGA / CELL STORE',.5,.885,23)],True)
oval_block('Three-place Bakelite base',0,0,0,.130,.070,.012,.008,tray_print)
for i,x in enumerate([-.042,0,.042]):
    lathe('Recessed collar %d'%i,[(.008,.013),(.010,.015),(.019,.015),(.021,.0138),(.021,.0101),(.019,.0098),(.012,.0098),(.010,.012)],traymat,loc=(x,0,0),n=48)
    lathe('Recessed contact bed %d'%i,[(.011,.0097),(.012,.0097)],traydark,loc=(x,0,0),cap=True,n=48)
export('battery-tray-r29.glb')
