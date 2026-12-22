"""Lossless packaging for the project's stock, embedded-JPEG, core glTF 2 station rooms.

    python shared_pbr.py --source exported_faction --out new_pack
    python test_shared_pbr.py --verify exported_faction new_pack

Source: near/*.glb and far/*.glb. The NEW output directory is published atomically,
and must be deployed whole (near, far, pbr, materials.json). No generated JPEG,
cache, or packed model belongs in the source repo. No third-party dependencies.
"""
import argparse
from copy import deepcopy
import hashlib
import json
import os
from pathlib import Path
import struct
import tempfile

TOOL_VERSION = 1
SHARED_KEY = "bm_shared_material"
JSON_CHUNK, BIN_CHUNK = b"JSON", b"BIN\0"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def canonical(obj):
    return json.dumps(obj, sort_keys=True, ensure_ascii=False, separators=(",", ":"), allow_nan=False).encode()


def demand(ok, msg):
    if not ok:
        raise ValueError(msg)


def read_glb(path):
    raw = Path(path).read_bytes()
    demand(len(raw) >= 28, "truncated GLB")
    magic, version, total = struct.unpack_from("<4sII", raw)
    demand((magic, version, total) == (b"glTF", 2, len(raw)), "invalid GLB 2 header")
    end = 12
    chunks = []
    while end < len(raw):
        demand(end+8 <= len(raw), "truncated GLB chunk header")
        size, kind = struct.unpack_from("<I4s", raw, end)
        start = end+8
        end = start+size
        demand(size % 4 == 0 and end <= len(raw), "invalid GLB chunk length")
        chunks.append((kind, raw[start:end]))
    demand([k for k, _ in chunks] == [JSON_CHUNK, BIN_CHUNK], "expected exactly JSON and BIN chunks")
    doc = json.loads(chunks[0][1].decode("utf-8"))
    data = chunks[1][1]
    demand(doc.get("asset", {}).get("version") == "2.0", "expected glTF 2.0")
    demand(not doc.get("extensionsUsed") and not doc.get("extensionsRequired"), "extensions require explicit schema support")
    buffers = doc.get("buffers", [])
    demand(len(buffers) == 1 and "uri" not in buffers[0], "expected one internal geometry buffer")
    n = buffers[0]["byteLength"]
    demand(0 <= n <= len(data) and len(data)-n < 4, "invalid declared buffer length")
    return doc, memoryview(data)[:n]


def view_bytes(doc, data, i):
    demand(isinstance(i,int) and 0 <= i < len(doc["bufferViews"]), "invalid bufferView index")
    v = doc["bufferViews"][i]
    start, size = v.get("byteOffset", 0), v["byteLength"]
    demand(v["buffer"] == 0 and start >= 0 and size >= 0 and start+size <= len(data), "invalid bufferView extent")
    return bytes(data[start:start+size])


def glb_bytes(doc, data):
    j = canonical(doc)
    j += b" "*((-len(j)) % 4)
    data = bytes(data) + b"\0"*((-len(data)) % 4)
    return (struct.pack("<4sII", b"glTF", 2, len(j)+len(data)+28)
            +struct.pack("<I4s",len(j),JSON_CHUNK)+j+struct.pack("<I4s",len(data),BIN_CHUNK)+data)


def images_in_source(doc, data):
    views, images = set(), []
    for image in doc.get("images", []):
        demand("uri" not in image and image.get("mimeType") == "image/jpeg",
               "expected embedded JPEG in source; refusing implicit conversion")
        i = image["bufferView"]
        payload = view_bytes(doc,data,i)
        demand(payload.startswith(b"\xff\xd8") and payload.endswith(b"\xff\xd9"), "invalid JPEG markers")
        views.add(i)
        images.append((sha(payload),payload))
    return views, images


def view_references(obj):
    """Core glTF accessor/sparse/etc. references; ignore untyped user extras."""
    if isinstance(obj,dict):
        for key,val in obj.items():
            if key == "bufferView":
                yield obj
            elif key != "extras":
                yield from view_references(val)
    elif isinstance(obj,list):
        for val in obj:
            yield from view_references(val)


def material_identity(material,doc,image_keys):
    """Full material semantics, with local texture, sampler and image indices resolved.
    Semantic names and extras retained intentionally: two differently purposed material
    slots aren't collapsed merely because they currently happen to be visually identical.
    """
    used = set()
    def resolve(x):
        if isinstance(x,list):
            return [resolve(v) for v in x]
        if not isinstance(x,dict):
            return x
        out={}
        for key,val in x.items():
            if key == "extras":
                out[key]=deepcopy(val)
            elif key.endswith("Texture") and isinstance(val,dict) and "index" in val:
                t=deepcopy(doc["textures"][val["index"]])
                idx=t.pop("source")
                image_meta={a:b for a,b in doc["images"][idx].items() if a not in ("bufferView","uri")}
                t["source"]={"sha256":image_keys[idx],"metadata":image_meta}
                used.add(image_keys[idx])
                if "sampler" in t:
                    t["sampler"]=doc["samplers"][t["sampler"]]
                out[key]={**deepcopy(val),"index":t}
            else:
                out[key]=resolve(val)
        return out
    signature=resolve(material)
    return sha(canonical(signature)),sorted(used)


def source_paths(root):
    root=Path(root)
    tiers={tier:{f.name:f for f in (root/tier).glob("*.glb") if f.is_file()} for tier in ("near","far")}
    demand(tiers["near"] and tiers["near"].keys()==tiers["far"].keys(),"need matching, nonempty near/far room sets")
    for tier in ("near","far"):
        for name,path in sorted(tiers[tier].items()):
            yield tier+"/"+name,path


def pack_one(path, target, catalog, image_dir):
    doc,data=read_glb(path)
    image_views,jpegs=images_in_source(doc,data)
    keys=[key for key,_ in jpegs]
    for key,payload in jpegs:
        dst=image_dir/(key+".jpg")
        if not dst.exists():
            dst.write_bytes(payload)
        else:
            demand(dst.read_bytes()==payload,"digest collision")
        catalog["images"][key]={"uri":"pbr/"+dst.name,"bytes":len(payload),"mimeType":"image/jpeg"}
    ids=[]
    for mat in doc.get("materials",[]):
        demand(SHARED_KEY not in mat.get("extras",{}),"already has reserved material metadata")
        key,used=material_identity(mat,doc,keys)
        catalog["materials"][key]={"name":mat.get("name",""),"images":used}
        mat.setdefault("extras",{})[SHARED_KEY]=key
        ids.append(key)
    for im,(key,_) in zip(doc.get("images",[]),jpegs):
        del im["bufferView"]
        im["uri"]="../pbr/"+key+".jpg"
    refs=list(view_references(doc))
    referenced={r["bufferView"] for r in refs}
    kept=[];binary=bytearray();mapping={}
    for i,view in enumerate(doc["bufferViews"]):
        if i in image_views and i not in referenced:
            continue
        mapping[i]=len(kept)
        payload=view_bytes(doc,data,i)
        binary.extend(b"\0"*((-len(binary)) % 4))
        kept.append({**view,"byteOffset":len(binary)})
        binary.extend(payload)
    for ref in refs:
        ref["bufferView"]=mapping[ref["bufferView"]]
    doc["bufferViews"]=kept
    doc["buffers"][0]["byteLength"]=len(binary)
    target.write_bytes(glb_bytes(doc,binary))
    return ids, sum(len(p) for _,p in jpegs),len(jpegs)


def package(source,out):
    source,out=Path(source).resolve(),Path(out).resolve()
    demand(not out.exists(), "destination exists; choose an unused directory")
    demand(out != source and source not in out.parents,"stage outside source")
    paths=list(source_paths(source))
    catalog={"schema":TOOL_VERSION,"rooms":{},"materials":{},"images":{}}
    out.parent.mkdir(parents=True,exist_ok=True)
    stats={"rooms":len(paths),"embedded_jpeg_bytes":0,"jpeg_occurrences":0,"input_bytes":0}
    with tempfile.TemporaryDirectory(prefix=".station-pbr-",dir=out.parent) as temp:
        stage=Path(temp)/"pack"
        for d in ("pbr","near","far"):
            (stage/d).mkdir(parents=True)
        for rel,path in paths:
            try: ids,size,count=pack_one(path,stage/rel,catalog,stage/"pbr")
            except (ValueError,KeyError,IndexError) as err:
                raise ValueError(f"{rel}: {err}") from err
            catalog["rooms"][rel]=ids
            stats["embedded_jpeg_bytes"]+=size
            stats["jpeg_occurrences"]+=count
            stats["input_bytes"]+=path.stat().st_size
        # Camera/light schema is also a runtime dependency of the first-person walking stand.
        views=source/"views.json"
        if views.is_file():
            payload=views.read_bytes()
            demand(isinstance(json.loads(payload),dict),"invalid views.json")
            (stage/"views.json").write_bytes(payload)
            stats["input_bytes"]+=len(payload)
        (stage/"materials.json").write_bytes(canonical(catalog)+b"\n")
        stats["unique_jpeg_bytes"]=sum(v["bytes"] for v in catalog["images"].values())
        stats["unique_jpegs"]=len(catalog["images"])
        stats["unique_materials"]=len(catalog["materials"])
        stats["output_bytes"]=sum(p.stat().st_size for p in stage.rglob("*") if p.is_file())
        stats["saved_bytes"]=stats["input_bytes"]-stats["output_bytes"]
        os.rename(stage,out)
    return stats


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source",type=Path,required=True)
    cli.add_argument("--out",type=Path,required=True)
    args=cli.parse_args()
    print(json.dumps(package(args.source,args.out),indent=2,sort_keys=True))
