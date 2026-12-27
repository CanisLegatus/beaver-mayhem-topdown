"""Only edit open licensed field-recorded samples; no synthetic audio."""
from pathlib import Path
import numpy as np, subprocess, hashlib, json
from scipy.signal import butter,sosfiltfilt
BASE=Path('.')
SR=32000
results=[]
def read(f,start,duration,ch=1):
 args=['ffmpeg','-v','error','-ss',str(start),'-t',str(duration),'-i',str(BASE/'raw'/f),'-ac',str(ch),'-ar',str(SR),'-f','f32le','-']
 raw=subprocess.check_output(args)
 pcm=np.frombuffer(raw,'<f4').reshape(-1,ch).copy()
 assert len(pcm)>=duration*SR-.08*SR,(f,len(pcm))
 return pcm
def encode(name,x,ch,src,rng,fade,loop=False):
 q='3.7' if ch==2 else '4.0'
 path=BASE/'out'/(name+'.ogg')
 subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac',str(ch),'-ar',str(SR),'-i','-','-c:a','libvorbis','-q:a',q,str(path)],input=x.astype('<f4').tobytes(),check=True)
 decoded=np.frombuffer(subprocess.check_output(['ffmpeg','-v','error','-i',str(path),'-ac',str(ch),'-ar',str(SR),'-f','f32le','-']),'<f4').reshape(-1,ch)
 jump=float(np.abs(decoded[0]-decoded[-1]).max())
 p99=float(np.quantile(np.abs(np.diff(decoded,axis=0)),.99))
 results.append(dict(file=path.name,src=src,sha=hashlib.sha256((BASE/'raw'/src).read_bytes()).hexdigest(),source_s=rng,duration_s=round(len(decoded)/SR,4),fade=fade,loop=loop,decoded_boundary_jump=round(jump,6),normal_p99_step=round(p99,6),peak_dB=round(float(20*np.log10(abs(decoded).max())),2)))
def filter_pcm(x,lo,hi):
 sos=butter(2,[lo,hi],'bandpass',fs=SR,output='sos')
 return sosfiltfilt(sos,x,axis=0)
def apply_loop(name,src,start,length,overlap,ch,lo,hi,target):
 data=filter_pcm(read(src,start,length,ch),lo,hi)
 f=int(overlap*SR)
 amt=(.5-.5*np.cos(np.linspace(0,np.pi,f,endpoint=True)))[:,None]
 cyc=np.concatenate((data[f:-f],data[-f:]*(1-amt)+data[:f]*amt),axis=0)
 rms=np.sqrt((cyc*cyc).mean())
 cyc*=min(10**(target/20)/rms,.94/abs(cyc).max())
 encode(name,cyc,ch,src,[start,start+length],overlap,True)
def cue(name,src,start,length,ch,lo,hi,target):
 data=filter_pcm(read(src,start,length,ch),lo,hi)
 a=min(len(data)//2,int(.018*SR));b=min(len(data)//2,int(.17*SR))
 data[:a]*=np.linspace(0,1,a)[:,None];data[-b:]*=np.linspace(1,0,b)[:,None]
 data*=10**(target/20)/abs(data).max()
 encode(name,data,ch,src,[start,start+length],[.018,.17])
apply_loop('engine_idle','engine.ogg',112,48,3.8,1,36,3700,-23)
apply_loop('engine_cruise','engine.ogg',211,64,5.1,1,40,4700,-19)
apply_loop('engine_load','engine.ogg',415,49,3.3,1,40,5400,-18)
apply_loop('ocean','ocean.ogg',40,93,7.2,2,35,8000,-23)
apply_loop('cabin_hull','cabin.mp3',4,38,4,2,58,6200,-28)
if (BASE/'raw'/'harbor.ogg').exists():apply_loop('harbor','harbor.ogg',15,70,6,1,65,6200,-29)
cue('throttle_a','telegraph.ogg',2.2,.9,1,145,6300,-12)
cue('throttle_b','telegraph.ogg',12.15,1.,1,125,6300,-11)
cue('throttle_c','telegraph.ogg',22.1,1.1,1,135,6300,-12)
cue('pot_splash','splash.ogg',4.2,1.7,1,100,6500,-10)
cue('pot_splash_b','splash.ogg',14.2,1.7,1,95,6800,-10)
cue('winch','winch.ogg',47,4.2,1,46,6900,-9)
cue('rope_catch','splash.ogg',6.5,1.4,1,65,5100,-11)
Path('edit-results.json').write_text(json.dumps(results,indent=2))
for r in results: print(r['file'],r['duration_s'],r['peak_dB'], 'loop seam/p99',r['decoded_boundary_jump'],r['normal_p99_step'])
