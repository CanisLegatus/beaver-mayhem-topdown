"""Small mono landfill-at-night acoustics. Original design + credited CC0 dog barks."""
import argparse
import math
from pathlib import Path
import random
import struct
import subprocess
import tempfile
import wave

SR=22050
ROOT=Path("assets/audio/jobs/guard")
TAU=math.tau

def tone(t,f,a,d):
    return a*math.sin(TAU*f*t)*math.exp(-t/d) if t>=0 else 0.

def pulse(t,s,cycles=2.):
    return math.sin(math.pi*min(1.,t/s))**cycles if 0.<t<s else 0.

def make(name,length,fn,loop=False):
    rnd=random.Random(4792+sum(map(ord,name)))
    fast=slow=deep=0.
    pcm=bytearray()
    for i in range(round(SR*length)):
        t=i/SR
        fast+=(rnd.uniform(-1.,1.)-fast)*.35
        slow+=(fast-slow)*.022
        deep+=(slow-deep)*.009
        y=fn(t,fast,slow,deep)
        f=1. if loop else min(1.,t/.010,max(0.,(length-t)/.032))
        pcm.extend(struct.pack("<h",round(32760*max(-1.,min(1.,y*f)))))
    with tempfile.TemporaryDirectory(prefix="beaver-watch-") as directory:
        tmp=Path(directory)/"sfx.wav"
        with wave.open(str(tmp),"wb") as w:
            w.setparams((1,2,SR,0,"NONE","not compressed"))
            w.writeframes(pcm)
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(tmp),"-c:a","libvorbis","-q:a","4",
                        str(ROOT/(name+".ogg"))],check=True)

def step(t,x,s,d,floor=1.0):
    if t<0:return 0.
    grain=(.22*(x-s)+.92*(s-d))*pulse(t,.148,1.35)
    sub=tone(t,76.*floor,.32,.034)+tone(t,177.*floor,.11,.031)
    return grain+sub

def approach(t,x,s,d):
    return .69*step(t-.07,x,s,d,.92)+.77*step(t-.42,x,s,d,.96)+.91*step(t-.78,x,s,d,1.08)+tone(t-.77,617.,.1,.085)

def snatch(t,x,s,d):
    folds=(.48*x+.27*s)*(pulse(t,.20,1.8)+.53*pulse(t-.17,.23,1.2)+.32*pulse(t-.37,.21,1.0))
    return folds+tone(t-.04,102.,.24,.031)+tone(t-.31,94.,.25,.075)+tone(t-.43,230.,.10,.041)

def recede(t,x,s,d):
    return sum((.72-.11*i)*step(t-at,x,s,d,1.12-.065*i) for i,at in enumerate([.06,.27,.54,.88]))+tone(t-.89,542.,.075,.078)

def alarm_thud(t,x,s,d):
    # Stylized metal door/alert accent, not a sampled shot.
    y=.32*step(t,x,s,d,.69)+tone(t,88.,.48,.055)+tone(t,573.,.15,.095)+tone(t,1173.,.12,.066)
    y+=tone(t-.087,308.,.17,.085)+tone(t-.122,478.,.085,.10)
    return y

def mechanical_alarm(t,x,s,d):
    y=0.
    for i,start in enumerate([.044,.16,.385,.505,.72,.825]):
        elapsed=t-start
        if elapsed<0:continue
        y+=tone(elapsed,714.+22.*(i%2),.34,.067)+tone(elapsed,1446.+41.*(i%2),.15,.057)
        y+=tone(elapsed,2110.,.042,.031)+.06*x*math.exp(-elapsed*72.)
    return y

def yard(t,x,s,d):
    # 7s periodic wind modulation with low, non-rhythmic static. No false
    # burglar cue, no barking loop. Mask the tiny random seam at zero.
    gate=min(1.,t/.018,max(0.,(7.-t)/.018))
    wind=.75+.21*math.sin(TAU*t/7.)+.06*math.sin(TAU*t*4./7.)
    dunes=(2.65*d+1.6*s)*wind+tone(t,45.,.0,1.0)
    hum=(.046*math.sin(TAU*62*t)+.019*math.sin(TAU*124*t))*(.8+.2*math.cos(TAU*t/7.))
    return gate*(dunes+hum)

def load_recording(file):
    raw=subprocess.check_output(["ffmpeg","-v","error","-i",str(file),"-af","highpass=f=105,lowpass=f=4450",
                                 "-ar",str(SR),"-ac","1","-c:a","pcm_f32le","-f","f32le","-"])
    samples=struct.unpack(f"<{len(raw)//4}f",raw)
    peak=max(abs(i) for i in samples) or 1.
    return [s/peak for s in samples]

def play(samples,t,speed):
    t=t*speed
    p=t*SR
    ix=int(p)
    if t<0 or ix>=len(samples)-1:return 0.
    w=p-ix
    gate=min(1.,t/.011,((len(samples)-ix)/SR)/.033)
    return (samples[ix]*(1-w)+samples[ix+1]*w)*gate

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dog1",type=Path)
    parser.add_argument("dog2",type=Path)
    args=parser.parse_args()
    first=load_recording(args.dog1)
    second=load_recording(args.dog2)
    ROOT.mkdir(parents=True,exist_ok=True)
    make("warning",1.14,approach)
    make("grab",.69,snatch)
    make("loss",1.16,recede)
    make("bang",.53,alarm_thud)
    make("morning",1.06,mechanical_alarm)
    make("yard",7.,yard,True)
    def dogs(t,x,s,d):
        v=.46*play(first,t-.045,1.0)+.41*play(second,t-.331,.89)+.30*play(first,t-.67,1.08)
        return v+.115*play(first,t-.147,.96)+.08*play(second,t-.46,.91)+.03*x*pulse(t,.73,1.8)
    make("dogs",1.43,dogs)

if __name__=="__main__":
    main()
