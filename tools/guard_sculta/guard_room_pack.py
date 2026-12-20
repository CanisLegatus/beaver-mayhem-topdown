"""Pack actual Sculta meshes/materials, authored tile UV/procedural texture maps."""
import bpy
import numpy as np
from pathlib import Path
import math
import sys
import zlib

SRC,DST=map(Path,sys.argv[-2:])
N=256
U,V = np.meshgrid(np.arange(N)/N,np.arange(N)/N)
WOOD={"pine","trim","floor","floor_light","floor_dark"}
PAINT={"faded","paint_high","cream","iron","brass","blue","olive","rust"}
FIBER={"felt","green_felt","paper","map"}

def texture(name,base):
    rng=np.random.default_rng(zlib.crc32(name.encode()))
    local=rng.standard_normal((N,N)); broad=np.fft.fft2(local)
    y,x=np.meshgrid(np.fft.fftfreq(N),np.fft.fftfreq(N))
    mellow=np.fft.ifft2(broad*np.exp(-(x*x+y*y)*510)).real
    field=local*.023+mellow*.10
    rgb=np.array(base,dtype=np.float32)
    if name in WOOD:
        # Long closed grains and knots stay periodic and run along UV.v.
        phase=3.0*np.sin(math.tau*(V+.34*U))*np.sin(math.tau*U)+1.2*np.sin(math.tau*(2*V+3*U))
        for a,b in [(.21,.32),(.68,.77)]:
            dx=np.remainder(U-a+.5,1.)-.5
            dy=np.remainder(V-b+.5,1.)-.5
            knot=np.exp(-(dx*dx*160.+dy*dy*27.))
            phase+=5.5*knot
            field-=.135*np.exp(-(dx*dx*350.+dy*dy*70.))
        line=np.sin(math.tau*21*U+phase)
        field+=.065*line + .045*np.sin(math.tau*51*U+phase*.66)
        field-=np.clip(line-.74,0,1)*.19
        field+=np.repeat(rng.random((1,N)),N,axis=0)*.05
    elif name in FIBER:
        field+=.030*np.sin(math.tau*112*U)*np.sin(math.tau*112*V)
        field+=.02*np.sin(math.tau*85*U+2.6*np.cos(math.tau*V))
    elif name in PAINT:
        field+=.24*mellow
        if name in {"iron","olive","cream"}:
            field-=np.maximum(0,-mellow-.085)*.64
    pixels=np.empty((N,N,4),dtype=np.float32)
    pixels[:,:,:3]=np.clip(rgb*(1.+field[:,:,None]),0,1)
    pixels[:,:,3]=1
    img=bpy.data.images.new("Keeper/"+name,width=N,height=N,alpha=False)
    img.pixels.foreach_set(pixels.reshape(-1))
    img.pack()
    return img

for filepath in sorted(SRC.glob('keeper-*.glb')):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(filepath))
    for m in bpy.data.materials:
        name=m.name.split('.')[0]
        if name not in WOOD|PAINT|FIBER:
            continue
        tree=m.node_tree
        bsdf=next(o for o in tree.nodes if o.type=='BSDF_PRINCIPLED')
        image=texture(name,list(bsdf.inputs['Base Color'].default_value[:3]))
        tex=tree.nodes.new('ShaderNodeTexImage')
        tex.image=image
        tree.links.new(tex.outputs['Color'],bsdf.inputs['Base Color'])
    objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        if o.data.users>1: o.data=o.data.copy()
        o.select_set(True)
        uv=o.data.uv_layers.active or o.data.uv_layers.new()
        t=o.matrix_world
        for face in o.data.polygons:
            n=(t.to_3x3()@face.normal).normalized()
            i=max(range(3),key=lambda j:abs(n[j]))
            a,b=[j for j in range(3) if j!=i]
            if i==1 and ('siding' in o.name or 'cladding' in o.name):
                a,b=b,a
            for loop in face.loop_indices:
                p=t@o.data.vertices[o.data.loops[loop].vertex_index].co
                uv.data[loop].uv=(p[a]*1.35,p[b]*1.35)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    bpy.context.object.name=filepath.stem
    bpy.ops.export_scene.gltf(filepath=str(DST/filepath.name),export_format='GLB',export_apply=True,export_extras=False)
    print("Keeper pack",filepath.name,len(bpy.context.object.data.polygons),len(bpy.context.object.data.materials))
