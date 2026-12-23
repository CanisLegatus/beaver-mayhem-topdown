"""Reproducible station proof:
    python -m unittest -v test_shared_pbr
    python test_shared_pbr.py --verify /path/to/original /path/to/pack [--godot /path/to/godot]

Compares every room and both tiers against input; checks geometry payloads, material
parameters, texture/sampler indices, node transforms, JPEG bytes and the full output inventory.
"""
import argparse
import os
import subprocess
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
import sys
import zipfile
from copy import deepcopy
import shared_pbr as p


def check(ok,reason):
    if not ok:
        raise AssertionError(reason)


def geometry_snapshot(doc, binary):
    result=deepcopy(doc)
    for r in p.view_references(result.get("accessors",[])):
        orig=r["bufferView"]
        v=doc["bufferViews"][orig]
        r["bufferView"]={"metadata":{a:b for a,b in v.items() if a not in ("buffer","byteOffset")},
                          "sha256":hashlib.sha256(p.view_bytes(doc,binary,orig)).hexdigest()}
    for key in ("bufferViews","buffers","images","materials"):
        result.pop(key,None)
    return result


def zip_length(assets):
    buf=io.BytesIO()
    with zipfile.ZipFile(buf,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for name,path in sorted(assets):
            zi=zipfile.ZipInfo(name,date_time=(2020,1,1,0,0,0));zi.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(zi,path.read_bytes(),compresslevel=6)
    return buf.tell()


def verify(source,output):
    root=Path(output); data=json.loads((root/"materials.json").read_text())
    check(data["schema"]==p.TOOL_VERSION,"manifest version")
    inputs=dict(p.source_paths(source));outs=dict(p.source_paths(root))
    check(inputs.keys()==outs.keys()==data["rooms"].keys(),"room inventory")
    occurrence=0;embedded=0;materials={};images={};accessor_count=0;primitives=0
    for name,file in inputs.items():
        s,sb=p.read_glb(file);o,ob=p.read_glb(outs[name])
        check(geometry_snapshot(s,sb)==geometry_snapshot(o,ob),name+": geometry / sampler / transforms changed")
        check(len(s["materials"])==len(o["materials"])==len(data["rooms"][name]),name+": material slot count")
        check(len(s.get("images",[]))==len(o.get("images",[])),name+": image count")
        digests=[]
        for a,b in zip(s.get("images",[]),o.get("images",[])):
            src=p.view_bytes(s,sb,a["bufferView"])
            digest=hashlib.sha256(src).hexdigest();digests.append(digest)
            check(b=={**{k:v for k,v in a.items() if k!="bufferView"},"uri":"../pbr/"+digest+".jpg"},name+": image metadata")
            asset=(outs[name].parent/b["uri"])
            check(asset.resolve().parent == (root/"pbr").resolve() and asset.read_bytes()==src,name+": JPEG content")
            images[digest]={"bytes":len(src),"uri":"pbr/"+digest+".jpg","mimeType":"image/jpeg"}
            occurrence+=1; embedded+=len(src)
        for i,(before,after,key) in enumerate(zip(s["materials"],o["materials"],data["rooms"][name])):
            expected=deepcopy(before);expected.setdefault("extras",{})[p.SHARED_KEY]=key
            check(expected==after,name+": material"+str(i)+" PBR changed")
            k,iks=p.material_identity(before,s,digests)
            check(k==key,name+": canonical material key mismatch")
            materials[k]={"name":before.get("name",""),"images":iks}
        accessor_count+=len(s.get("accessors",[]))
        primitives+=sum(len(mesh["primitives"]) for mesh in s.get("meshes",[]))
    check(images==data["images"] and materials==data["materials"],"manifest not canonical")
    outfiles={f.relative_to(root).as_posix():f for f in root.rglob("*") if f.is_file()}
    extra={"materials.json"};rooms=len(inputs)
    if (Path(source)/"views.json").is_file():
        extra.add("views.json")
        check("views.json" in outfiles and outfiles["views.json"].read_bytes()==(Path(source)/"views.json").read_bytes(),"lighting plan missing or altered")
    check(set(outfiles)==set(inputs)|{m["uri"] for m in images.values()}|extra,"orphan or missing resource")
    if "views.json" in extra:inputs["views.json"]=Path(source)/"views.json"
    inbytes=sum(f.stat().st_size for f in inputs.values());outbytes=sum(f.stat().st_size for f in outfiles.values())
    zipin=zip_length(inputs.items());zipout=zip_length(outfiles.items())
    return dict(rooms=rooms,accessors=accessor_count,primitives=primitives,images=len(images),materials=len(materials),
                jpeg_occurrences=occurrence,jpeg_duplicate_bytes=embedded-sum(v["bytes"] for v in images.values()),
                input_bytes=inbytes,output_bytes=outbytes,saved_bytes=inbytes-outbytes,
                deflate6_input=zipin,deflate6_output=zipout,deflate6_saved=zipin-zipout)


def fixture(root):
    # Literal structural JPEG sentinels, not images for an engine. Real station integration
    # verifies actual JPEG payloads independently with --verify.
    jpg=b'\xff\xd8'+b'content'*2048+b'\xff\xd9'
    geom=b'\0\0\x80?\0\0\0@\0\0@@'
    data=jpg+b'\0'*((-len(jpg))%4)+geom
    uv={"buffer":0,"byteOffset":len(data)-len(geom),"byteLength":12,"target":34962}
    for tier in ("near","far"):
        (root/tier).mkdir(parents=True)
        for jf,name in enumerate(("entry","platform")):
            j=dict(asset={"version":"2.0"},buffers=[{"byteLength":len(data)}],
                bufferViews=[{"buffer":0,"byteLength":len(jpg)},uv],
                accessors=[{"bufferView":1,"count":1,"componentType":5126,"type":"VEC3"}],
                images=[{"bufferView":0,"mimeType":"image/jpeg"}],
                textures=[{"source":0,"sampler":0}],
                samplers=[{"minFilter":9987 if jf==0 else 9729}],
                materials=[{"name":"gate","pbrMetallicRoughness":{"baseColorTexture":{"index":0},"roughnessFactor":.71}}],
                meshes=[{"primitives":[{"attributes":{"POSITION":0},"material":0}]}],nodes=[{"mesh":0}])
            (root/tier/(name+".glb")).write_bytes(p.glb_bytes(j,data))


class TestSharedPbr(unittest.TestCase):
    def test_roundtrip_semantic_keys_and_reproducibility(self):
        with tempfile.TemporaryDirectory() as temp:
            t=Path(temp);src=t/"src";fixture(src)
            results=[p.package(src,t/f"out{i}") for i in range(2)]
            self.assertEqual(results[0],results[1])
            v=verify(src,t/"out0");self.assertEqual((v["images"],v["materials"],v["rooms"]),(1,2,4))
            m=json.loads((t/"out0/materials.json").read_text())
            self.assertEqual(m["rooms"]["near/entry.glb"],m["rooms"]["far/entry.glb"])
            self.assertNotEqual(m["rooms"]["near/entry.glb"],m["rooms"]["near/platform.glb"])
            for rel in (p.relative_to(t/"out0") for p in (t/"out0").rglob("*") if p.is_file()):
                self.assertEqual((t/"out0"/rel).read_bytes(),(t/"out1"/rel).read_bytes())
            with self.assertRaises(ValueError):p.package(src,t/"out0")
            next((t/"out0/pbr").iterdir()).write_bytes(b"corrupt")
            with self.assertRaises(AssertionError):verify(src,t/"out0")

    def test_reject_missing_lod_or_extension_without_partial_output(self):
        with tempfile.TemporaryDirectory() as temp:
            t=Path(temp);src=t/"src";fixture(src)
            f=src/"far/entry.glb";b=f.read_bytes();f.unlink()
            with self.assertRaisesRegex(ValueError,"matching"):p.package(src,t/"out")
            self.assertFalse((t/"out").exists());f.write_bytes(b)
            d,raw=p.read_glb(f);d["extensionsUsed"]=["EXT_unsupported"]
            f.write_bytes(p.glb_bytes(d,raw))
            with self.assertRaisesRegex(ValueError,"extensions"):p.package(src,t/"out")
            self.assertFalse((t/"out").exists())

    def test_preserve_image_view_aliased_by_accessor(self):
        with tempfile.TemporaryDirectory() as temp:
            t=Path(temp);src=t/"src";fixture(src);f=src/"near/entry.glb"
            j,b=p.read_glb(f);j["accessors"].append({"bufferView":0,"count":1,"componentType":5121,"type":"SCALAR"})
            f.write_bytes(p.glb_bytes(j,b));p.package(src,t/"out");verify(src,t/"out")
            z,_=p.read_glb(t/"out/near/entry.glb");self.assertEqual(2,len(z["bufferViews"]))

    def test_material_identity_changes_with_pbr_and_not_local_indices(self):
        with tempfile.TemporaryDirectory() as temp:
            t=Path(temp);fixture(t);doc,_=p.read_glb(t/"near/entry.glb")
            mat=doc["materials"][0];a=p.material_identity(mat,doc,["1"]);new=deepcopy(doc)
            new["textures"].append(new["textures"][0]);new["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]=1
            self.assertEqual(a,p.material_identity(new["materials"][0],new,["1"]))
            new["materials"][0]["pbrMetallicRoughness"]["roughnessFactor"]=.56
            self.assertNotEqual(a,p.material_identity(new["materials"][0],new,["1"]))


GODOT_CHECK = r'''
extends SceneTree
# Confirm actual decoded images and material bindings, not only GLB geometry hashes.
func read_state(path:String)->GLTFState:
    var doc=GLTFDocument.new()
    var st=GLTFState.new()
    var e=doc.append_from_file(path,st)
    if e!=OK:
        push_error(str("import ",path," ",e))
        return null
    return st
func _initialize():call_deferred("run")
func run():
    var staged=OS.get_environment("PBR_PACK")
    var original=OS.get_environment("PBR_SOURCE")
    var rooms=0;var imgs=0;var mats=0;var pixels=0;var err=0
    var manifest=JSON.parse_string(FileAccess.get_file_as_string(staged.path_join("materials.json")))
    for room in manifest.rooms:
        var a=read_state(original.path_join(room))
        var b=read_state(staged.path_join(room))
        if not a or not b:err+=1;continue
        rooms+=1
        if a.images.size()!=b.images.size() or a.materials.size()!=b.materials.size():err+=1;continue
        for i in a.images.size():
            if not a.images[i] or not b.images[i]:err+=1;continue
            var ia:Image=a.images[i].get_image()
            var ib:Image=b.images[i].get_image()
            if not ia or not ib or ia.is_empty() or ib.is_empty():err+=1;continue
            if ia.get_size()!=ib.get_size() or ia.get_format()!=ib.get_format() or ia.get_data()!=ib.get_data():err+=1;continue
            imgs+=1;pixels+=ia.get_width()*ia.get_height()
        for i in a.materials.size():
            var ma:StandardMaterial3D=a.materials[i]
            var mb:StandardMaterial3D=b.materials[i]
            if not ma or not mb or not ma.albedo_texture or not mb.albedo_texture:err+=1;continue
            if ma.albedo_color!=mb.albedo_color or ma.metallic!=mb.metallic or ma.roughness!=mb.roughness or ma.emission_enabled!=mb.emission_enabled:err+=1;continue
            if ma.albedo_texture.get_image().get_data()!=mb.albedo_texture.get_image().get_data():err+=1;continue
            if (ma.emission_texture==null)!=(mb.emission_texture==null):err+=1;continue
            if ma.emission_texture and ma.emission_texture.get_image().get_data()!=mb.emission_texture.get_image().get_data():err+=1;continue
            mats+=1
    print("GODOT DIRECT PBR COMPARE rooms=",rooms," complete_decoded_jpegs=",imgs," equal_pixels=",pixels," matched_bindings=",mats," err=",err)
    quit(1 if err else 0)

'''

def verify_godot(source, pack, binary):
    # No editor cache, texture import, graphics context or project changes are required.
    with tempfile.TemporaryDirectory() as td:
        tmp=Path(td);(tmp/"check.gd").write_text(GODOT_CHECK)
        (tmp/"project.godot").write_text('config_version=5\n[application]\nconfig/name="PBR check"\n')
        env=dict(os.environ,PBR_SOURCE=str(Path(source).resolve()),PBR_PACK=str(Path(pack).resolve()),XDG_DATA_HOME=str(tmp/"data"))
        cmd=[str(Path(binary).resolve()),"--headless","--path",str(tmp),"--script",str(tmp/"check.gd")]
        result=subprocess.run(cmd,capture_output=True,text=True,env=env,timeout=240)
        text=result.stdout+result.stderr
        if result.returncode or "GODOT DIRECT PBR COMPARE" not in text:
            raise RuntimeError(text)
        print(next(line for line in text.splitlines() if line.startswith("GODOT DIRECT")))


if __name__=="__main__":
    if "--verify" in sys.argv:
        cli=argparse.ArgumentParser(description=__doc__)
        cli.add_argument("--verify",nargs=2,required=True,metavar=("SOURCE","PACK"))
        cli.add_argument("--godot",type=Path)
        a=cli.parse_args()
        print(json.dumps(verify(*a.verify),sort_keys=True))
        if a.godot:verify_godot(*a.verify,a.godot)
    else:
        unittest.main()
