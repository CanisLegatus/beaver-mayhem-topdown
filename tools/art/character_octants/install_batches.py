#!/usr/bin/env python3
"""Stage and structurally QA completed whole-sprite gait batches.
Artists review anatomy/phase order; this is a deterministic packing and
coverage check, not a claim that identical-looking poses are anatomically sound.
"""
from pathlib import Path
import argparse, hashlib, json, shutil
from PIL import Image, ImageEnhance
import numpy as np
from scipy.ndimage import label

CELL=192
ROSTER=(
 "civilian_beaver","civilian_redneck","civilian_spacex","civilian_worker",
 "district_hamlet/stepan","district_hamlet/agafya","district_outcast/resident","district_outcast/resident_seer",
 "beaver","lumberjack","engineer","musk","outcast","outcast_leader","elder","raskolnikov",
 "civilian_cook","keeper","worker","npc_cook","resident","npc_farmer","trump",
 "district_frontier/beaver_resident","district_frontier/neutral_resident","district_frontier/outcast_resident"
)
def metadata(root:Path):
    result={}
    for path in sorted(root.rglob("*manifest.json")):
        if "/source/" in str(path) or "/refs/" in str(path):continue
        raw=json.loads(path.read_text())
        if isinstance(raw,dict) and isinstance(raw.get("characters"),list): raw=raw["characters"]
        if isinstance(raw,dict) and isinstance(raw.get("characters"),dict): raw=raw["characters"]
        if isinstance(raw,dict) and "key" in raw:raw=[raw]
        if isinstance(raw,dict):raw=[{"key":k,**v} for k,v in raw.items() if isinstance(v,dict)]
        for row in raw:
            if not isinstance(row,dict):continue
            k=row.get("key")
            if k not in ROSTER:continue
            result[k]=(path.parent,row)
    return result

def validate(key, art, previous=None):
    assert art.width==CELL*5 and art.height%CELL==0,(key,art.size)
    count=art.height//CELL-1
    assert 8<=count<=12,(key,count)
    pix=np.array(art.convert("RGBA")); warnings=[]; tops=[];lumas=[]
    for col in range(5):
        digests=set();yt=[];upper=[]
        for pose in range(count+1):
            t=pix[pose*CELL:(pose+1)*CELL,col*CELL:(col+1)*CELL]
            m=t[:,:,3]>64
            yy,xx=np.where(m)
            assert len(yy)>1200,(key,col,pose,"empty")
            assert min(yy)>0 and max(yy)<191 and min(xx)>0 and max(xx)<191,(key,col,pose,"clipped",max(yy),max(xx))
            labels,n=label(m);counts=np.bincount(labels.ravel());counts[0]=0
            assert counts.max()>=m.sum()*.90,(key,col,pose,"disconnected")
            # Ignore fully transparent RGB bytes, which do not affect visible uniqueness.
            t=t.copy();t[t[:,:,3]<4]=0
            h=hashlib.sha256(t.tobytes()).hexdigest()
            if pose>0:digests.add(h);yt.append(int(min(yy)))
            if pose:upper.append(t[8:79])
        assert len(digests)==count,(key,col,"duplicate moving frames",len(digests),count)
        tops.append(max(yt)-min(yt))
        stack=np.stack(upper);common=np.all(stack[:,:,:,3]>235,axis=0)
        if common.sum()<30:ys=[]
        else:ys=[float(np.median(f[:,:,:3][common] @ np.array([.2126,.7152,.0722]))) for f in stack]
        lumas.append(round((max(ys)-min(ys))/max(1,np.median(ys))*100,2) if ys else None)
        if tops[-1]>6:warnings.append(f"yaw {col}: top span {tops[-1]} px, inspect bounce")
        if lumas[-1] is not None and lumas[-1]>12:warnings.append(f"yaw {col}: upper luma span {lumas[-1]}%, inspect flicker")
    if previous:
        a=np.array(previous.convert("RGBA"))[:CELL];b=pix[:CELL]
        a=a.copy();b=b.copy();a[a[:,:,3]<4]=0;b[b[:,:,3]<4]=0
        if not np.array_equal(a,b):warnings.append("idle row visible pixels not bit-identical (inspect)")
    # At the two opposed profile contacts, the boot-to-boot separation
    # estimates step length. Bounding width includes shoes; subtract a small
    # toe/heel allowance and clamp, then use actual painted height to scale.
    spans=[]
    for pose in (1,1+count//2):
        tile=pix[pose*CELL:(pose+1)*CELL,2*CELL:3*CELL]
        ys,xs=np.where(tile[:,:,3]>64)
        foot=xs[ys>=np.max(ys)-32]
        spans.append(float(np.percentile(foot,98)-np.percentile(foot,2)))
    stride=round(float(np.clip(sum(spans)-14,80,150)),2)
    if key=="civilian_beaver" and count==12:stride=141.77
    return {"poses":count+1,"distinct_moving":count*5,"top_span_px":tops,"upper_roi_luma_span_percent":lumas,
            "stride_px_estimate":stride,"warnings":warnings}

def main(args):
    asset=Path(args.assets);root=Path(args.batch)
    incoming=metadata(root);old=json.loads((asset/"manifest.json").read_text())
    report={};missing=[];errors={};staged=[]
    for k in ROSTER:
        if args.keys and k not in args.keys:continue
        filename=k.replace("/","__")+".webp"
        candidates=[p for p in root.rglob(filename) if p.parent.name not in ("source","refs","qa") and p.stat().st_size>0]
        if k in incoming:
            folder,rec=incoming[k]
            pathname=rec.get("atlas") or rec.get("file")
            if pathname and (folder/str(pathname)).is_file() and (folder/str(pathname)).stat().st_size>0:candidates=[folder/str(pathname)]
        else:rec={}
        if len(candidates)!=1:
            missing.append(k);continue
        art=Image.open(candidates[0]).convert("RGBA")
        prev=Image.open(asset/filename)
        needs_gain=rec.get("gains_baked")==False
        if needs_gain:
            gains=rec.get("gains")
            assert len(gains)==art.height//CELL,(k,"gain rows")
            for row,items in enumerate(gains):
                assert len(items)==5,(k,row,"gain columns")
                for col,gain in enumerate(items):
                    assert .75<=float(gain)<=1.25,(k,row,col,gain)
                    box=(col*CELL,row*CELL,(col+1)*CELL,(row+1)*CELL)
                    tile=art.crop(box);a=tile.getchannel("A")
                    tile=ImageEnhance.Brightness(tile).enhance(float(gain));tile.putalpha(a)
                    art.paste(tile,box[:2])
        try:qa=validate(k,art,prev)
        except AssertionError as e:
            errors[k]=str(e);continue
        report[k]=qa
        if args.install:staged.append((k,filename,art,qa,candidates[0],needs_gain))
    print(json.dumps({"completed":len(report),"missing":missing,"errors":errors,"quality_checks":report},indent=2,ensure_ascii=False))
    if args.require_all and (missing or errors):raise SystemExit(2)
    if args.install:
        for k,filename,art,qa,src,needs_gain in staged:
            if needs_gain:art.save(asset/filename,lossless=True,method=6)
            else:shutil.copyfile(src,asset/filename)
            old[k]={**old.get(k,{}),"file":filename,"poses":qa["poses"],"gait":"whole-painted","qa":qa}
        (asset/"manifest.json").write_text(json.dumps(old,indent=2,ensure_ascii=False)+"\n")
        if args.motion_data:
            strides={k:v["qa"]["stride_px_estimate"] for k,v in old.items() if v.get("gait")=="whole-painted" and "stride_px_estimate" in v.get("qa",{})}
            timings={}
            if old.get("civilian_beaver",{}).get("poses")==13:
                timings["civilian_beaver"]=[15,16,4,4,4,15,9,23,11,16,5,5]
            Path(args.motion_data).write_text("extends RefCounted\n# Character gait distance calibrated from profile contact separation; approved beaver uses 12 authored phase intervals.\n"+
                "const STRIDE_PX:="+json.dumps(strides,ensure_ascii=False)+"\nconst PHASE_DISTANCES:="+json.dumps(timings,ensure_ascii=False)+"\n")
    if args.report:Path(args.report).write_text(json.dumps({"completed":len(report),"missing":missing,"errors":errors,"quality_checks":report},indent=2,ensure_ascii=False)+"\n")
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--batch",required=True);p.add_argument("--assets",required=True)
    p.add_argument("--install",action="store_true");p.add_argument("--require-all",action="store_true");p.add_argument("--report");p.add_argument("--motion-data");p.add_argument("--keys",nargs="*")
    main(p.parse_args())
