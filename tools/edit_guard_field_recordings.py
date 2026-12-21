#!/usr/bin/env python3
"""Edit (never synthesize) licensed Freesound public HQ preview recordings.
Usage: python3 tools/edit_guard_field_recordings.py /path/to/preview-mp3-directory
Names: <Freesound sound ID>.mp3. FFmpeg, NumPy and SciPy required.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
from functools import lru_cache

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[1]
SR = 24000
META = json.loads((ROOT / "assets/audio/jobs/guard/RECORDINGS.json").read_text())
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument("source",type=Path)
args=parser.parse_args()

@lru_cache(maxsize=32)
def load(source, channels):
    raw = args.source / (str(source) + ".mp3")
    entry = META["sources"][str(source)]
    assert hashlib.sha256(raw.read_bytes()).hexdigest() == entry["sha256"], raw
    samples=subprocess.check_output(["ffmpeg","-v","error","-i",str(raw),
        "-ac",str(channels),"-ar",str(SR),"-f","f32le","pipe:"])
    return np.frombuffer(samples,dtype="<f4").reshape(-1,channels)

def band(x, lo, hi):
    return signal.sosfilt(signal.butter(2,[lo,hi],btype="bandpass",fs=SR,output="sos"),x,axis=0)


def encode(name, data, channels):
    out = ROOT / ("assets/audio/jobs/guard/"+name+".ogg")
    subprocess.run(["ffmpeg","-v","error","-y","-fflags","+bitexact",
        "-ar",str(SR),"-ac",str(channels),"-f","f32le","-i","pipe:",
        "-map_metadata","-1","-c:a","libvorbis","-flags:a","+bitexact",
        "-q:a",("1" if channels==2 else "4"),str(out)],input=data.astype("<f4").tobytes(),check=True)
    print(f"{out.name}: {len(data)/SR:.3f}s @ peak {20*np.log10(np.max(np.abs(data))):.1f} dBFS, {out.stat().st_size} bytes")


def assemble_bed(name, spec):
    # Mix distinct excerpts of real recordings; each excerpt appears once.
    # A long, low floor remains when foreground wildlife/traffic recedes.
    n=round(spec["length"]*SR)
    seam=round(spec["seam"]*SR)
    mix=np.zeros((n+seam,2))
    for sid, start, end, position, lo, hi, rms_db, fade_sec in spec["layers"]:
        src=load(sid,2)[round(start*SR):round(end*SR)]
        assert len(src)==round(end*SR)-round(start*SR), (name,sid)
        x=band(src,lo,hi)
        x *= 10**(rms_db/20)/max(np.sqrt(np.mean(np.square(x))),1e-8)
        f=round(fade_sec*SR)
        if f:
            w=(np.sin(np.linspace(0,np.pi/2,f))**2)[:,None]
            x[:f] *= w
            x[-f:] *= w[::-1]
        k=round(position*SR)
        assert k+len(x)<=len(mix), (name,k,len(x),len(mix))
        mix[k:k+len(x)] += x
    w=(np.sin(np.linspace(0,np.pi/2,seam))**2)[:,None]
    mix[:seam] = mix[-seam:]*(1-w)+mix[:seam]*w
    mix=mix[:n]
    mix *= min(1.0, .83/max(np.max(np.abs(mix)),1e-8))
    # No normalizing each clip to identical loudness: the phases differ.
    encode(name,mix,2)


def edit(spec):
    name, src, start, end, lo, hi, peak, *mode = spec
    kind = mode[0] if mode else "one"
    stereo = 2 if kind == "bed" else 1
    x = load(src,stereo)[round(SR*start):round(SR*end)]
    assert len(x) == round(SR*end)-round(SR*start), name
    x = signal.sosfilt(signal.butter(2,[lo,hi],btype="bandpass",fs=SR,output="sos"),x,axis=0)
    if kind in ["bed","loop"]:
        n = round(SR*(1.5 if kind=="bed" else .18))
        w = (np.sin(np.linspace(0,np.pi/2,n))**2)[:,None]
        x[:n]=x[-n:]*(1-w)+x[:n]*w
        x=x[:-n]
    else:
        ni,no = (round(.10*SR), round(.28*SR)) if kind.startswith("road") else (round(.008*SR),round(.041*SR))
        x[:ni] *= np.sin(np.linspace(0,np.pi/2,ni))[:,None]**2
        x[-no:] *= np.cos(np.linspace(0,np.pi/2,no))[:,None]**2
        if kind == "road_pad":
            x = np.concatenate((np.zeros((SR,stereo)),x),axis=0)
    maximum=np.max(np.abs(x))
    assert np.isfinite(maximum) and maximum > .0001, name
    x *= peak / maximum
    encode(name,x,stereo)


for cut in META["edits"]: edit(cut)
for name, spec in META["ambiences"].items(): assemble_bed(name,spec)
