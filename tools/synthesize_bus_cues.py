"""Generate three original bus foley cues, CC0. Standard library + ffmpeg."""
import math, random, struct, pathlib, tempfile, wave, subprocess
RATE=24000
ROOT=pathlib.Path("assets/audio/street")
def render(key, dur, fun):
    frames=[]
    for i in range(round(dur*RATE)):
        t=i/RATE
        gate=min(1.,t/.007,(dur-t)/.048)
        frames.append(struct.pack("<h",int(32767*max(-1.,min(1.,fun(t)*gate)))))
    with tempfile.TemporaryDirectory(prefix="beaver-bus-") as directory:
        temp=pathlib.Path(directory)/(key+".wav")
        with wave.open(str(temp),"wb") as w:
            w.setparams((1,2,RATE,0,'NONE','not compressed')); w.writeframes(b"".join(frames))
        subprocess.run(["ffmpeg","-v","error","-y","-i",str(temp),"-c:a","libvorbis","-q:a","4",str(ROOT/(key+".ogg"))],check=True)
TAU=math.tau
def tone(t,f,a,d):
    return a*math.sin(TAU*f*t)*math.exp(-t/d) if t>=0 else 0
def clack(t):
    return tone(t,94,.48,.042)+tone(t,167,.23,.023)+tone(t,479,.16,.012)+tone(t,1117,.105,.006)
class Door:
    def __init__(self, closing):
        self.r=random.Random(6632+int(closing))
        self.fast=self.slow=self.thump=0.
        self.close=closing
    def __call__(self,t):
        self.fast+=(self.r.uniform(-1.,1.)-self.fast)*.29
        self.slow+=(self.fast-self.slow)*.022
        hiss=(self.fast-self.slow)*math.exp(-((t-.18)/.125)**2)
        motor=(math.sin(TAU*(122*t-18*t*t))+.37*math.sin(TAU*285*t))*math.exp(-((t-.22)/.17)**2)
        return hiss*(.77 if self.close else .90)+motor*.115+clack(t-(.43 if self.close else .015))*(.82 if self.close else .50)
def signal(t):
    # A two-note soft piezo descending motif, not a horn or an alarm.
    result=0.
    for onset,f in [(0.006,800),(0.204,635)]:
        u=t-onset
        if 0<=u<=.146:
            gate=min(1.,u/.017,(.146-u)/.028)
            result += gate*(.65*math.sin(TAU*f*u)+.18*math.sin(TAU*2*f*u))
    return result
render("bus_door_open",.56,Door(False))
render("bus_depart",.38,signal)
render("bus_door_close",.57,Door(True))
