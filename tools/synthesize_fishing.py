"""Small original mono water/reel/line sounds for Beaver Mayhem, CC0."""
from math import sin, tau, exp, pi
from pathlib import Path
import random
import struct
import tempfile
import subprocess
import wave
RATE=22050
ROOT=Path("assets/audio/jobs/fishing")
ROOT.mkdir(parents=True,exist_ok=True)

def impact(t,f,d):
    return sin(tau*f*t)*exp(-t/d) if t>=0 else 0.

def render(name,end,fn,loop=False):
    rnd=random.Random(4377+sum(map(ord,name)))
    smooth=0.;slow=0.
    pcm=bytearray()
    for i in range(round(RATE*end)):
        t=i/RATE
        smooth+=(rnd.uniform(-1,1)-smooth)*.30
        slow+=(smooth-slow)*.022
        y=fn(t,smooth,slow)
        f=1. if loop else min(1.,t/.003,max(0.,(end-t)/.034))
        pcm.extend(struct.pack("<h",round(32760*max(-1.,min(1.,y*f)))))
    with tempfile.TemporaryDirectory(prefix="beaver-fish-") as home:
        tmp=Path(home)/"sfx.wav"
        with wave.open(str(tmp),"wb") as w:
            w.setparams((1,2,RATE,0,"NONE","not compressed"));w.writeframes(pcm)
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(tmp),"-c:a","libvorbis","-q:a","4",
                        str(ROOT/(name+".ogg"))],check=True)
def splash(t,x,l,big):
    eff=exp(-t*(8. if big else 19.))
    y=(x-l)*.81*eff+2.3*l*eff
    for i,offset in enumerate((.018,.046,.069,.104,.144)):
        v=t-offset
        if v>0.:
            pitch=(511.+83.*i)*(1. if big else 1.34)
            y+=.18*impact(v,pitch,.021)*sin(pi*min(v/.009,.5))*exp(-i*.26)
            y+=.10*impact(v,76.+i*19.,.046)
    return y
def reel(t,x,l,speed,down=False):
    clock=t*speed
    tick=clock%1.
    gate=max(0.,1.-tick*8.0)
    tension=max(.0,1.-t/.30)
    hum=(sin(tau*(136.*t+36.*t*t*(1. if down else -1.)))+.49*sin(tau*433*t))*.091
    return tension*(gate*(.67*x+.17*sin(tau*t*1323.))+hum)
render("cast",.48,lambda t,x,l:splash(t-.125,x,l,True)+.12*x*exp(-((t-.05)/.04)**2) if t>=.125 else .20*x*exp(-((t-.05)/.036)**2))
render("nibble",.16,lambda t,x,l:splash(t,x,l,False)*.60)
render("bite",.40,lambda t,x,l:splash(t,x,l,True)*.92+.19*impact(t,102.,.042))
render("hook",.20,lambda t,x,l:.28*impact(t,180.,.026)+.11*impact(t,531.,.034)+.31*x*exp(-t*19.))
render("reel",.33,lambda t,x,l:reel(t,x,l,31.))
render("payout",.33,lambda t,x,l:reel(t,x,l,63.,True))
render("strain",.24,lambda t,x,l:.23*impact(t,333.,.14)+.13*impact(t,1019.,.083)+.25*x*exp(-t*13.))
render("snap",.28,lambda t,x,l:.43*x*exp(-t*33.)+.36*impact(t,71.,.054)+.36*impact(t,256.,.042))
render("land",.53,lambda t,x,l:splash(t,x,l,True)+.23*impact(t-.162,153.,.04)+.13*impact(t-.16,302.,.024))
render("line",1.0,lambda t,x,l:(.17*sin(tau*181*t)+.06*sin(tau*373*t)+.013*sin(tau*1313*t))
       *(.8+.1*sin(tau*23*t)+.1*sin(tau*9*t)),True)
