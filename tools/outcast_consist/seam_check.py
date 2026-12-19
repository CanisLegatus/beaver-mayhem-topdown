"""Inspect opaque front-culling faces in the actual Sculta GLB, before/after.
Run: python tools/outcast_consist/seam_check.py OLD/Pioneer.glb NEW/Pioneer.glb
The fixture isolates the plated joint, not the nearby banner, chains or light.
V3's native LOD preserves the verified panel and cab shell triangles.
"""
import json
from pathlib import Path
import struct
import sys
import numpy as np


def mesh(filepath, lod):
    binary=Path(filepath).read_bytes()
    size=struct.unpack_from("<I",binary,12)[0]
    doc=json.loads(binary[20:20+size])
    data=binary[size+28:]
    def array(a):
        desc=doc["accessors"][a]
        view=doc["bufferViews"][desc["bufferView"]]
        dtype={5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[desc["componentType"]]
        dims={"SCALAR":1,"VEC3":3}[desc["type"]]
        return np.frombuffer(data,dtype=dtype,count=desc["count"]*dims,
            offset=desc.get("byteOffset",0)+view.get("byteOffset",0)).reshape(-1,dims)
    names=("curved_coach_seam_return","joint_shadow_flange","cab_flank","pointed_hood_armour_skin","front_bulkhead","vaulted_roof","eave","riveted_shoulder_plates")
    # Explicit game LOD omission policy does not contain any structural names.
    if lod:
        import ast
        source=ast.parse(Path(__file__).with_name("pack.py").read_text())
        excluded=next(ast.literal_eval(n.value) for n in source.body if isinstance(n,ast.Assign) and getattr(n.targets[0],"id",None)=="DISTANT_OMIT")
        assert not excluded.intersection(names)
    vertices=[]
    for node in doc["nodes"]:
        if node["name"].rsplit("_",1)[0] not in names:
            continue
        x,y,z,w=node.get("rotation",[0,0,0,1])
        rot=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
             [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        for part in doc["meshes"][node["mesh"]]["primitives"]:
            pos=(array(part["attributes"]["POSITION"])*np.array(node.get("scale",[1,1,1])))@rot.T+np.array(node.get("translation",[0,0,0]))
            ix=array(part["indices"]).reshape(-1,3)
            vertices.extend(pos[ix])
    return np.asarray(vertices)

def cast(tris,origin,v):
    a=tris[:,0];ab=tris[:,1]-a;ac=tris[:,2]-a
    p=np.cross(v,ac);dv=np.einsum("ij,ij->i",ab,p)
    filt=dv>1e-8
    inv=np.zeros_like(dv);inv[filt]=1./dv[filt]
    s=origin-a
    u=np.einsum("ij,ij->i",s,p)*inv
    q=np.cross(s,ab)
    z=(q@v)*inv
    t=np.einsum("ij,ij->i",ac,q)*inv
    hits=filt&(u>=0)&(z>=0)&(u+z<=1.)&(t>0)
    return float(np.min(t[hits])) if np.any(hits) else float("inf")

def proof(filename,lod):
    tris=mesh(filename,lod)
    allr=[]
    for heading in (-1,1):
        turn=np.array([heading,1,heading])
        for s in (-1,1):
            flags=[]
            for dx,dy in [(0.,0.),(.64,-.40),(-.49,-.50)]:
                for x in np.linspace(-10.21,-9.38,15):
                    for y in np.linspace(.59,2.54,14):
                        target=np.array([x,y,s*1.98])
                        origin=target+np.array([dx*1.8,dy*-1.8,s*1.8])
                        normal=target-origin
                        v=normal/np.linalg.norm(normal)
                        hit=cast(tris*turn,origin*turn,v*turn)
                        # Must hit on this side, never merely catch the opposite
                        # wall behind the open rigging. Mark narrow trim highlights
                        # separately in the visual proof rather than ray colours.
                        flags.append(hit<=np.linalg.norm(normal)*1.33)
            allr.append((heading,s,len(flags),sum(flags)))
    return allr

old=proof(sys.argv[1],False)
print("Prior head: heading / side / rays / near-shell hits",old)
assert any(n!=ok for _,_,n,ok in old),"fixture failed to reproduce the original gap"
for lod in [False,True]:
    current=proof(sys.argv[2],lod)
    print("Fixed "+("LOD" if lod else "near")+":",current)
    assert all(n==ok for _,_,n,ok in current),"line of sight remains through the joint"
