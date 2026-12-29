#!/usr/bin/env python3
"""Lossless material batch of the original static TAIGA flashlight GLB.

Preserve indexed triangle order within each material, attribute bytes, texture
bytes, materials and identical node transform. No decimation or generated art.
"""
import argparse, collections, copy, hashlib, json, struct
from pathlib import Path

TYPES={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
COMP={5121:("B",1),5123:("H",2),5125:("I",4),5126:("f",4)}

def read(path):
    b=Path(path).read_bytes()
    magic,version,length=struct.unpack_from("<4sII",b)
    assert magic==b"glTF" and version==2 and length==len(b)
    length,kind=struct.unpack_from("<I4s",b,12)
    assert kind==b"JSON"
    j=json.loads(b[20:20+length])
    end=20+length
    size,kind=struct.unpack_from("<I4s",b,end)
    assert kind==b"BIN\0" and end+8+size==len(b)
    return j,b[end+8:]

def view(j,b,i):
    v=j["bufferViews"][i]
    assert v.get("buffer",0)==0 and "byteStride" not in v
    at=v.get("byteOffset",0)
    return b[at:at+v["byteLength"]]

def payload(j,b,i):
    a=j["accessors"][i]
    _,sz=COMP[a["componentType"]]
    n=sz*TYPES[a["type"]]*a["count"]
    d=view(j,b,a["bufferView"])
    at=a.get("byteOffset",0)
    assert "sparse" not in a and at+n<=len(d)
    return d[at:at+n]

def indices(j,b,p):
    a=j["accessors"][p["indices"]]
    assert a["type"]=="SCALAR"
    fmt,_=COMP[a["componentType"]]
    assert fmt in "BHI"
    return struct.unpack("<"+str(a["count"])+fmt,payload(j,b,p["indices"]))

def groups(j):
    tr=None
    g=collections.OrderedDict()
    for node in j["nodes"]:
        assert "mesh" in node and "children" not in node
        local={k:v for k,v in node.items() if k not in ("name","mesh")}
        if tr is None:tr=local
        assert local==tr
        for p in j["meshes"][node["mesh"]]["primitives"]:
            assert p.get("mode",4)==4 and "targets" not in p
            g.setdefault(p["material"],[]).append(p)
    return tr,g

def expanded(j,b):
    # Ordered triangles with bitwise exact world-independent attributes.
    out={}
    tr,g=groups(j)
    for m,primitives in g.items():
        h=hashlib.sha256()
        for p in primitives:
            streams=[]
            for key,ai in sorted(p["attributes"].items()):
                a=j["accessors"][ai]
                _,sz=COMP[a["componentType"]]
                n=TYPES[a["type"]]*sz
                streams.append((payload(j,b,ai),n,a["count"]))
            for idx in indices(j,b,p):
                for v,n,length in streams:
                    assert idx<length
                    h.update(v[idx*n:(idx+1)*n])
        out[m]=h.hexdigest()
    return tr,out

def repack(src,dst):
    j,b=read(src)
    tr,g=groups(j)
    assert len(j["nodes"])==20 and len(g)==8 and len(j["meshes"])==20
    assert j["materials"][7]["alphaMode"]=="BLEND" and len(g[7])==1
    n=copy.deepcopy(j)
    # Preserve the blend lens as its original separate render instance: its
    # sorting AABB/transform remain exact even beside other transparent props.
    n["nodes"]=[{"name":"TAIGA opaque exact material batches","mesh":0,**tr},
                {"name":"Polished optical lens","mesh":1,**tr}]
    n["scenes"]=[{"name":"Scene","nodes":[0,1]}]
    n["meshes"]=[{"name":"TAIGA opaque field light","primitives":[]},
                 {"name":"Polished optical lens","primitives":[]}]
    n["bufferViews"]=[];n["accessors"]=[]
    buf=bytearray()
    def append_view(data,target=None):
        buf.extend(bytes((-len(buf))%4))
        v={"buffer":0,"byteOffset":len(buf),"byteLength":len(data)}
        if target is not None:v["target"]=target
        vi=len(n["bufferViews"]);n["bufferViews"].append(v);buf.extend(data)
        return vi
    def append_accessor(data,descriptor,target):
        descriptor["bufferView"]=append_view(data,target)
        ai=len(n["accessors"]);n["accessors"].append(descriptor)
        return ai
    tri_count=0
    for m,primitives in g.items():
        keys=list(primitives[0]["attributes"])
        assert all(list(p["attributes"])==keys for p in primitives)
        attributes={};offset=0;merged_indices=[]
        for p in primitives:
            count=j["accessors"][p["attributes"]["POSITION"]]["count"]
            ri=indices(j,b,p)
            assert all(i<count for i in ri)
            merged_indices.extend(i+offset for i in ri)
            offset+=count
        assert len(merged_indices)%3==0
        tri_count+=len(merged_indices)//3
        for key in keys:
            ids=[p["attributes"][key] for p in primitives]
            aa=[j["accessors"][i] for i in ids]
            desc={k:v for k,v in aa[0].items() if k not in ("bufferView","byteOffset","count","min","max")}
            assert all({k:v for k,v in a.items() if k not in ("bufferView","byteOffset","count","min","max")}==desc for a in aa)
            count=sum(a["count"] for a in aa)
            assert count==offset
            desc["count"]=count
            for bound,fn in [("min",min),("max",max)]:
                if bound in aa[0]:desc[bound]=[fn(v) for v in zip(*(a[bound] for a in aa))]
            attributes[key]=append_accessor(b"".join(payload(j,b,i) for i in ids),desc,34962)
        fmt="B" if max(merged_indices)<256 else "H" if max(merged_indices)<65536 else "I"
        ix=append_accessor(struct.pack("<"+str(len(merged_indices))+fmt,*merged_indices),{"componentType":5121 if fmt=="B" else 5123 if fmt=="H" else 5125,"count":len(merged_indices),"type":"SCALAR"},34963)
        n["meshes"][1 if m==7 else 0]["primitives"].append({"attributes":attributes,"indices":ix,"material":m})
    for image in n["images"]:
        assert "bufferView" in image
        image["bufferView"]=append_view(view(j,b,image["bufferView"]))
    n["buffers"]=[{"byteLength":len(buf)}]
    buf.extend(bytes((-len(buf))%4))
    js=json.dumps(n,separators=(",",":"),ensure_ascii=False).encode()
    js+=b" "*((-len(js))%4)
    dst.write_bytes(struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\0")+buf)
    z,c=read(dst)
    assert tri_count==23444
    assert expanded(j,b)==expanded(z,c)
    assert j["materials"]==z["materials"] and j["textures"]==z["textures"] and j["samplers"]==z["samplers"]
    assert all(view(j,b,a["bufferView"])==view(z,c,d["bufferView"]) for a,d in zip(j["images"],z["images"]))
    print(f"EXACT parity: nodes 20 -> {len(z['nodes'])}; material primitives 20 -> {sum(len(m['primitives']) for m in z['meshes'])}; triangles {tri_count}; original/output bytes {src.stat().st_size}/{dst.stat().st_size}")
    print("Triangle-expanded attribute hashes (one per material):",json.dumps(expanded(z,c)[1],sort_keys=True))

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("original",type=Path);p.add_argument("output",type=Path)
    a=p.parse_args();repack(a.original,a.output)
