#!/usr/bin/env python3
"""Bind character in BoneDry 0.2.0; graft original Sculta normals/UVs and PBR back.
BoneDry's minimal skinned glTF writer does not export the artist's PBR maps.
This filter copies its actual geometric weights and joint transforms, not synthetic weights.
Input preserves individual rigid face and paw parts or named material primitives.
"""
from pathlib import Path
import argparse, copy, json, math, shlex, struct, subprocess, tempfile


def glb_read(path):
    s = Path(path).read_bytes()
    assert s[:4] == b"glTF" and struct.unpack_from("<I", s, 4)[0] == 2, path
    n, tag = struct.unpack_from("<I4s", s, 12)
    assert tag == b"JSON", path
    doc = json.loads(s[20:20+n])
    return doc, bytearray(s[28+n:])


def pad(data, value=b"\0"):
    return data + value * (-len(data) % 4)


def glb_write(path, doc, raw):
    raw = pad(raw)
    doc["buffers"] = [{"byteLength":len(raw)}]
    js = pad(json.dumps(doc, separators=(",", ":"), ensure_ascii=False).encode(), b" ")
    Path(path).write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(js)+len(raw)) +
                           struct.pack("<I4s", len(js), b"JSON") + js +
                           struct.pack("<I4s", len(raw), b"BIN\0") + raw)


def unpack(d, raw, i):
    a = d["accessors"][i]
    b = d["bufferViews"][a["bufferView"]]
    sz = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    fmt = "<" + str(sz) + {5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]]
    stride = b.get("byteStride", struct.calcsize(fmt))
    off = a.get("byteOffset",0)+b.get("byteOffset",0)
    return [struct.unpack_from(fmt, raw, off+i*stride) for i in range(a["count"])]


def add(d, raw, entries, fmt, typ, ctype, target=None):
    raw.extend(b"\0" * (-len(raw) % 4))
    start = len(raw)
    for row in entries:
        raw.extend(struct.pack(fmt, *row))
    view = {"buffer":0, "byteOffset":start, "byteLength":len(raw)-start}
    if target is not None:
        view["target"]=target
    v = len(d["bufferViews"]); d["bufferViews"].append(view)
    a = len(d["accessors"])
    d["accessors"].append({"bufferView":v,"count":len(entries),"componentType":ctype,"type":typ})
    return a


def compact(d, old):
    """Prune unused original duplicated geometry from the runtime GLB."""
    meshes=sorted({n["mesh"] for n in d["nodes"] if "mesh" in n})
    mesh_lut={i:j for j,i in enumerate(meshes)}
    d["meshes"]=[d["meshes"][i] for i in meshes]
    for n in d["nodes"]:
        if "mesh" in n:n["mesh"]=mesh_lut[n["mesh"]]
    handles=[]
    for m in d["meshes"]:
        for p in m["primitives"]:
            if "indices" in p:handles.append((p,"indices"))
            for key in p["attributes"]:handles.append((p["attributes"],key))
            for target in p.get("targets",[]):
                for key in target:handles.append((target,key))
    for k in d["skins"]:handles.append((k,"inverseBindMatrices"))
    accessors=sorted({m[k] for m,k in handles})
    access_lut={i:j for j,i in enumerate(accessors)}
    d["accessors"]=[d["accessors"][i] for i in accessors]
    for m,k in handles:m[k]=access_lut[m[k]]
    view_handles=[]
    for a in d["accessors"]:
        view_handles.append((a,"bufferView"))
        if "sparse" in a:
            for k in ("indices","values"):view_handles.append((a["sparse"][k],"bufferView"))
    for image in d.get("images",[]):
        if "bufferView" in image:view_handles.append((image,"bufferView"))
    views=sorted({m[k] for m,k in view_handles})
    view_lut={i:j for j,i in enumerate(views)}
    new=bytearray()
    fresh=[]
    for i in views:
        view=dict(d["bufferViews"][i]); start=view.get("byteOffset",0)
        new.extend(b"\0" * (-len(new)%4))
        view["byteOffset"]=len(new)
        new.extend(old[start:start+view["byteLength"]])
        fresh.append(view)
    d["bufferViews"]=fresh
    for m,k in view_handles:m[k]=view_lut[m[k]]
    return new


def qmul(a, b):
    x,y,z,w=a
    X,Y,Z,W=b
    return (w*X+x*W+y*Z-z*Y,w*Y-x*Z+y*W+z*X,w*Z+x*Y-y*X+z*W,w*W-x*X-y*Y-z*Z)


def target_bone(name):
    low = name.lower()
    if low.startswith(("globe_", "iris_", "pupil_", "wet_glint_")):
        return "eye_L" if "_l" in low[-2:] else "eye_R"
    if low.startswith(("lid_", "tear_line_")):
        return "lid_L" if low.endswith("_l") else "lid_R"
    if low.startswith("tongue"):
        return "tongue"
    if low.startswith(("lower_jaw","lower_tooth","tongue_socket")):
        return "jaw"
    if low.startswith(("wet_nose", "nostril", "mouth", "tooth", "whisker", "muzzle_guard_", "upper_eye_folds")):
        return "head"
    if low.startswith(("claw_", "pad_")):
        kind,side,leg,*_ = low.split("_")
        return f"paw_{'fore' if leg=='0' else 'hind'}_{side.upper()}"
    if low.startswith(("tag", "tarnished_tag", "engraving_")):
        return "tag"
    if low.startswith(("top_collar_edge","bottom_collar_edge","collar","buckle")):
        return "neck"
    return None


def copy_fur(d, raw, original):
    """Reuse the exact authored optional shell for both quality profiles."""
    fd, fr = glb_read(original)
    n=copy.deepcopy(next(n for n in fd["nodes"] if n.get("name")=="FurDetail"))
    mesh=copy.deepcopy(fd["meshes"][n["mesh"]])
    for p in mesh["primitives"]:
        fields={}
        for name, acc in p["attributes"].items():
            values=unpack(fd,fr,acc);size=len(values[0])
            dim=fd["accessors"][acc]["type"]
            fields[name]=add(d,raw,values,f"<{size}f",dim,5126,34962)
        # GLTF position accessor is required to carry min and max.
        pos_src=fd["accessors"][p["attributes"]["POSITION"]]
        for k in ("min","max"):
            d["accessors"][fields["POSITION"]][k]=pos_src[k]
        p["attributes"]=fields
        if "indices" in p:p["indices"]=add(d,raw,unpack(fd,fr,p["indices"]),"<I","SCALAR",5125,34963)
        if "material" in p:
            mat=copy.deepcopy(fd["materials"][p["material"]])
            assert "Texture" not in json.dumps(mat),"fur patch assumes an untextured Sculta material"
            p["material"]=len(d["materials"])
            d["materials"].append(mat)
    n["mesh"]=len(d["meshes"]);d["meshes"].append(mesh)
    d["scenes"][d.get("scene",0)]["nodes"].append(len(d["nodes"]));d["nodes"].append(n)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--bonedry", default="bonedry")
    parser.add_argument("--fur-source", type=Path)
    args = parser.parse_args()
    d, raw = glb_read(args.source)
    if args.fur_source and not any(n.get("name")=="FurDetail" for n in d["nodes"]):copy_fur(d,raw,args.fur_source)
    # First production pass keeps named anatomy. Body-local glTF is identity so rest
    # position correspondence can be asserted (not guessed by nearest-neighbor).
    active = d["scenes"][d.get("scene",0)]["nodes"]
    original = list(active)
    body = next(i for i in original if d["nodes"][i].get("name") == "hounds_coat")
    body_node = d["nodes"][body]
    assert not any(k in body_node for k in ("matrix","translation","rotation","scale","children"))
    temp_doc = copy.deepcopy(d)
    temp_doc["scenes"][0]["nodes"] = [body]
    with tempfile.TemporaryDirectory(prefix="zhuchka-bind-") as tem:
        simple = Path(tem)/"coat.glb"
        full = Path(tem)/"weights.glb"
        glb_write(simple, temp_doc, raw)
        subprocess.run(shlex.split(args.bonedry) +
                       ["eval","--strict","--deny-warnings","--in",str(simple),"--out",str(full),
                       str(Path(__file__).with_name("zhuchka.bd").resolve())], check=True)
        s, sr = glb_read(full)
    source_skin = s["skins"][0]
    bind_nodes = source_skin["joints"]
    skeleton = {s["nodes"][i]["name"]: j for j,i in enumerate(bind_nodes)}
    # All glTF joints are preserved exactly, with remapped joint-only child IDs.
    new_idx = {i: len(d["nodes"])+j for j,i in enumerate(bind_nodes)}
    # BoneDry publishes flat joint world-TRS nodes with bonedry_parent
    # metadata. Materialize the exact hierarchy Godot expects and compute
    # parent-local TRS from it; the inverse world bind matrices are unchanged.
    children = {}
    root_bones = []
    for i in bind_nodes:
        source=s["nodes"][i]
        n={k:copy.deepcopy(v) for k,v in source.items() if k in ("name","rotation","translation","scale")}
        parent=source.get("extras",{}).get("bonedry_parent")
        if parent is None:
            root_bones.append(new_idx[i])
        else:
            parent_id=bind_nodes[skeleton[parent]]
            children.setdefault(parent_id,[]).append(new_idx[i])
            p=s["nodes"][parent_id]
            q=p["rotation"]; qi=(-q[0],-q[1],-q[2],q[3])
            offset=tuple(a-b for a,b in zip(n["translation"],p["translation"]))
            n["translation"]=qmul(qmul(qi,(*offset,0)),q)[:3]
            n["rotation"]=qmul(qi,n["rotation"])
        d["nodes"].append(n)
    assert len(root_bones)==1,root_bones
    for i,items in children.items():
        d["nodes"][new_idx[i]]["children"]=items
    active.extend(root_bones)
    inverse = unpack(s,sr,source_skin["inverseBindMatrices"])
    bind_i = add(d,raw,inverse,"<16f","MAT4",5126)
    d["skins"] = [{"name":"Zhuchka","inverseBindMatrices":bind_i,
                   "joints":[new_idx[i] for i in bind_nodes],"skeleton":new_idx[bind_nodes[0]]}]
    sp = s["meshes"][next(n["mesh"] for n in s["nodes"] if n.get("skin")==0)]["primitives"][0]["attributes"]
    bp, bj, bw = (unpack(s,sr,sp[k]) for k in ("POSITION","JOINTS_0","WEIGHTS_0"))
    v = 0; tri_count = 0
    for p in d["meshes"][body_node["mesh"]]["primitives"]:
        a = p["attributes"]; pos=unpack(d,raw,a["POSITION"]); end=v+len(pos)
        assert len(bp[v:end]) == len(pos) and all(math.dist(x,y)<1e-6 for x,y in zip(pos,bp[v:end])), "BoneDry position order differs"
        pairs=[]
        for pt,j,w in zip(pos,bj[v:end],bw[v:end]):
            # Head-local facial attachments should not borrow eye/jaw influence
            # from a neighboring skin region. Boots retain fully mobile joints.
            nx,ny,nz=pt
            wx=list(zip(j,w))
            face={"eye_L","eye_R","lid_L","lid_R","tongue","tag","origin"}
            if ny>=.48 and nx>=.18:
                wx=[(skeleton["head"] if s["nodes"][bind_nodes[k]]["name"] in face else k,a) for k,a in wx]
            # The R5 closed eye socket belongs to the coat. Paint a feathered
            # patch around the real upper rim, not a floating eyelid object.
            # Fold vertices toward the globe center under the independent
            # organic lid bones, preserving the outer brow and face UVs.
            side=-1. if nz<0 else 1.
            center=(.2725,.643,side*.063)
            radius=math.dist(pt,center)
            blend=min(1.,max(0.,(.030-radius)/.017))
            blend=blend*blend*(3.-2.*blend)
            edge=min(1.,max(0.,(ny-.628)/.012))
            blend=blend*edge*.95
            if blend>1e-4:
                lid_id=skeleton["lid_L" if side<0 else "lid_R"]
                combined={lid_id:blend}
                for k,amount in wx:
                    combined[k]=combined.get(k,0)+amount*(1.-blend)
                wx=sorted(combined.items(),key=lambda x:x[1],reverse=True)[:4]
                total=sum(a for _,a in wx)
                wx=[(k,a/total) for k,a in wx]+[(0,0.)]*(4-len(wx))
            # A zero length or zero normalized blend is an exporter failure.
            assert abs(sum(a for _,a in wx)-1)<1e-3
            pairs.append(list(zip(*wx)))
        a["JOINTS_0"]=add(d,raw,[p[0] for p in pairs],"<4H","VEC4",5123,34962)
        a["WEIGHTS_0"]=add(d,raw,[p[1] for p in pairs],"<4f","VEC4",5126,34962)
        v=end
        tri_count += d["accessors"][p["indices"]]["count"]//3 if "indices" in p else len(pos)//3
    assert v==len(bp)
    body_node["skin"]=0
    # Rigid details are authored individually but packed into shared skin
    # primitives by material/layout. This is equivalent to parenting under a
    # bone at bind time, without one draw call for every tooth or claw.
    layouts = {}
    detail_count = 0
    for i in original:
        n=d["nodes"][i]; name=n.get("name","")
        bone=target_bone(name)
        if bone is None:
            continue
        j=skeleton[bone]
        assert not any(k in n for k in ("matrix","children")), name
        translation=n.get("translation",(0,0,0))
        scale=n.get("scale",(1,1,1))
        q=n.get("rotation",(0,0,0,1))
        qi=(-q[0],-q[1],-q[2],q[3])
        for p in d["meshes"][n["mesh"]]["primitives"]:
            attributes=p["attributes"]
            key=(p.get("material",-1),tuple(sorted(attributes)))
            chunk=layouts.setdefault(key,{"attributes":{a:[] for a in key[1]},"indices":[],"joints":[]})
            base=len(chunk["joints"])
            count=d["accessors"][attributes["POSITION"]]["count"]
            for field, a in attributes.items():
                values=unpack(d,raw,a)
                if field in ("POSITION","NORMAL","TANGENT"):
                    transformed=[]
                    for row in values:
                        point=[row[t]*scale[t] if field!="NORMAL" else row[t]/scale[t] for t in range(3)]
                        point=qmul(qmul(q,(*point,0)),qi)[:3]
                        if field=="POSITION":transformed.append(tuple(point[t]+translation[t] for t in range(3)))
                        else:
                            length=math.sqrt(sum(x*x for x in point)) or 1
                            transformed.append(tuple(x/length for x in point)+row[3:])
                    values=transformed
                chunk["attributes"][field].extend(values)
            indices=unpack(d,raw,p["indices"]) if "indices" in p else [(k,) for k in range(count)]
            chunk["indices"].extend((k[0]+base,) for k in indices)
            chunk["joints"].extend([(j,0,0,0)]*count)
        active.remove(i)
        detail_count+=1
    # Geometry fur is optional for low quality but still a real skinned layer
    # at high quality. Its tufts run from chest to neck, with feathered weights.
    for i in original:
        n=d["nodes"][i]
        if n.get("name")!="FurDetail":continue
        assert not any(k in n for k in ("matrix","rotation","scale","translation","children"))
        n["skin"]=0
        for p in d["meshes"][n["mesh"]]["primitives"]:
            attributes=p["attributes"]
            coords=unpack(d,raw,attributes["POSITION"])
            joint=[(skeleton["thorax"],skeleton["neck"],0,0)]*len(coords)
            alpha=[min(1.0,max(0.0,(xyz[0]-.03)/.16)) for xyz in coords]
            weights=[(1.-t,t,0.,0.) for t in alpha]
            attributes["JOINTS_0"]=add(d,raw,joint,"<4H","VEC4",5123,34962)
            attributes["WEIGHTS_0"]=add(d,raw,weights,"<4f","VEC4",5126,34962)
    original_mesh=d["meshes"][body_node["mesh"]]
    for (mat, attr), chunk in layouts.items():
        fields={}
        for name, entries in chunk["attributes"].items():
            size=len(entries[0])
            dim={1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4"}[size]
            fields[name]=add(d,raw,entries,f"<{size}f",dim,5126,34962)
        fields["JOINTS_0"]=add(d,raw,chunk["joints"],"<4H","VEC4",5123,34962)
        fields["WEIGHTS_0"]=add(d,raw,[(1.,0.,0.,0.)]*len(chunk["joints"]),"<4f","VEC4",5126,34962)
        primitive={"attributes":fields,"indices":add(d,raw,chunk["indices"],"<I","SCALAR",5125,34963)}
        if mat>=0:primitive["material"]=mat
        original_mesh["primitives"].append(primitive)
    # Trim the scene graph, leaving exactly one skeletal draw node. Keep source
    # accessors untouched as geometry/texture provenance and during iteration.
    live_nodes=set(active)
    frontier=list(active)
    while frontier:
        for i in d["nodes"][frontier.pop()].get("children",[]):
            if i not in live_nodes:
                live_nodes.add(i);frontier.append(i)
    lookup={i:j for j,i in enumerate(sorted(live_nodes))}
    d["nodes"]=[n for i,n in enumerate(d["nodes"]) if i in live_nodes]
    for n in d["nodes"]:
        if "children" in n:n["children"]=[lookup[x] for x in n["children"]]
    d["scenes"][d.get("scene",0)]["nodes"]=[lookup[x] for x in active]
    d["skins"][0]["joints"]=[lookup[x] for x in d["skins"][0]["joints"]]
    d["skins"][0]["skeleton"]=lookup[d["skins"][0]["skeleton"]]
    d["asset"]["generator"]=d["asset"].get("generator","Sculta")+" + BoneDry 0.2.0"
    args.output.parent.mkdir(exist_ok=True,parents=True)
    draw_surfaces=len(original_mesh["primitives"])
    glb_write(args.output,d,compact(d,raw))
    print(json.dumps({"bones":len(bind_nodes),"skin_vertices":v,"coat_triangles":tri_count,
                      "body_primitives":draw_surfaces,
                      "rigid_attachments":detail_count,"detail_draw_surfaces":len(layouts),
                      "file_bytes":args.output.stat().st_size}))


if __name__ == "__main__":
    main()
