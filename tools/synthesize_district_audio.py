"""Developer-only rebuild of the four CC0 district OGGs. No on-device synthesis."""
from pathlib import Path
from subprocess import run, check_output
import argparse
import numpy as np
from scipy import signal

SR = 22050
ROOT = Path("assets/audio/district")


def get(file, sec):
    raw = check_output(["ffmpeg", "-v", "error", "-i", str(file), "-t", str(sec),
                        "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"])
    return np.frombuffer(raw, dtype="<f4").copy()


def band(x, low, high):
    sos=signal.butter(3,[low,high],btype="bandpass",fs=SR,output="sos")
    return signal.sosfilt(sos,x).astype(np.float32)


def gain(x, db):
    p=max(float(np.quantile(abs(x),0.985))*2.6,0.00002)
    y=np.tanh(x/p)*p
    return (y*(10**(db/20)/max(np.sqrt(np.mean(y*y)),.000001))).astype(np.float32)


def bed(x, lo, hi):
    k=int(1.9*SR)
    if len(x)<37*SR:raise ValueError(f"insufficient source duration: {len(x)/SR:.1f}")
    x=band(x,lo,hi)
    t=np.arange(k,dtype=np.float32)/k*np.pi/2
    x[-k:]=np.cos(t)*x[-k:]+np.sin(t)*x[:k]
    return x[k:]


def emit(name, y, eq, target):
    y=gain(band(y,*eq),target)
    p=float(abs(y).max())
    if p>.86:y=y*(.86/p)
    run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),"-ac","1","-i","-",
         "-c:a","libvorbis","-q:a","1",str(ROOT/(name+".ogg"))],input=y.astype("<f4").tobytes(),check=True)
    print(name,len(y)/SR,round(20*np.log10(np.sqrt(np.mean(y*y))),2),"dB RMS")


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source_dir",type=Path)
    args=parser.parse_args()
    read=lambda id,seconds:get(args.source_dir/(str(id)+".mp3"),seconds)
    ROOT.mkdir(parents=True,exist_ok=True)
    murmur=bed(read(849935,59),165,1650)
    # Faint, short reflection of a continuous crowd, not a second voice.
    slap=np.roll(murmur,int(SR*.067))*.05+np.roll(murmur,int(SR*.124))*.026
    emit("square",murmur+slap,(170,1900),-17.0)
    trees=bed(read(687309,63),145,7200)
    emit("verge",trees,(110,6500),-17.6)
    water=bed(read(584270,59),160,5700)
    emit("water",water,(190,5400),-16.4)
    wood=read(797992,4)
    # A working river yard, not bearings on a loop: rare organic creaks and
    # distinct wood contacts, against a much lower quiet woodland texture.
    base=gain(trees,-29.0)*.42
    rng=np.random.default_rng(736802)
    for at,scale,pitch in [(3.,.92,.83),(14.5,.69,1.03),(22.8,.90,.91),(37.7,.73,1.09),(52.,.80,.78)]:
        n=round(SR*2.6)
        t=np.arange(n)/SR
        envelope=np.minimum(np.minimum(t/.08,(2.6-t)/.24),1.)
        w=np.interp(np.arange(n)*pitch,np.arange(len(wood)),wood,right=0.)
        thud=np.zeros(n,np.float32)
        for impact,f in [(1.09,113.),(1.37,89.)]:
            z=np.maximum(t-impact,0.); wet=(t>impact)*np.minimum(z/.009,1.0)
            thud+=wet*np.exp(-z*19.0)*(.46*np.sin(2*np.pi*f*z)+.17*rng.normal(0.0,1.0,n))
        wet_wood=gain(band(w,161,2200),-22.0)*.75
        j=round(at*SR)
        if j+n<=len(base):base[j:j+n]+=((wet_wood+thud*.46)*envelope*scale).astype(np.float32)
    emit("timber",base,(105,3800),-22.0)


if __name__=="__main__":
    main()
