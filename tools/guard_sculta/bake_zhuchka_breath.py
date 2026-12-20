#!/usr/bin/env python3
"""Sample the genuine BoneDry idle clip, not a bespoke sine in the game."""
import argparse
from pathlib import Path
import shlex
import subprocess
import tempfile
from bind_zhuchka import glb_read, unpack

p=argparse.ArgumentParser(description=__doc__)
p.add_argument("out",type=Path)
p.add_argument("--bonedry",default="bonedry")
a=p.parse_args()
source=Path(__file__).with_name("zhuchka.bd").read_text().split("bound =")[0].replace("body = load()","")
source+='\nbreath = rig | animate(name="breath", duration=3.2, fps=30, loop=true) | idle_breathe(amp=0.5)\n'
with tempfile.TemporaryDirectory() as t:
    temp=Path(t)/"breath.bd"
    temp.write_text(source)
    model=temp.with_suffix(".glb")
    subprocess.run(shlex.split(a.bonedry)+["eval","--strict","--deny-warnings","--out",str(model),str(temp)],check=True)
    d,bin=glb_read(model)
    clip=d["animations"][0]
    channel=next(k for k in clip["channels"] if k["target"]["path"]=="translation" and d["nodes"][k["target"]["node"]]["name"]=="pelvis")
    keys=unpack(d,bin,clip["samplers"][channel["sampler"]]["output"])
    mid=(max(k[1] for k in keys)+min(k[1] for k in keys))*.5
    strength=max(abs(k[1]-mid) for k in keys)
    assert len(keys)==97 and strength>.001 and keys[0]==keys[-1]
    samples=[(k[1]-mid)/strength for k in keys[:-1:3]]
    a.out.write_text("extends RefCounted\n## BoneDry 0.2.0 idle clip; generated with bake_zhuchka_breath.py.\nconst BREATH: Array[float] = [\n"+
        "".join(" "+", ".join(f"{n:.6f}" for n in samples[j:j+8])+",\n" for j in range(0,len(samples),8))+"]\n"+
        """static func breath(cycle:float)->float:
 var step:=fposmod(cycle,1.)*BREATH.size()
 var i:=floori(step)
 return lerpf(BREATH[i],BREATH[(i+1)%BREATH.size()],step-i)
""")
