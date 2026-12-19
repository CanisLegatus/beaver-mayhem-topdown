"""Original 48 kHz procedural pipe-organ voices; no source recordings.
Render with Python/NumPy and encode as mono Ogg Vorbis via FFmpeg.
Destination is the checked-in assets/metro_consists/ossuary_audio/ directory."""
from pathlib import Path
import math,sys,subprocess,tempfile,wave
import numpy as np
out=Path(sys.argv[1]);out.mkdir(exist_ok=True,parents=True)
rate=48000
# Independent registrations and cadences: double pedal, dissonant bass,
# diminished processional, and open fifth octaves over a semitone.
chords=[[(30,0,1.12),(42,.04,.99),(57,.08,.91),(60,.13,.86),(63,.18,.84),(68,.25,.79)],
        [(28,0,1.33),(40,.058,1.04),(52,.09,1.02),(59,.17,.98),(64,.206,.92),(65,.245,.88)],
        [(34,0,1.26),(46,.067,1.1),(53,.116,1.09),(57,.16,.99),(61,.22,.93),(64,.29,.86)],
        [(26,0,1.45),(38,.047,1.24),(50,.107,1.19),(57,.174,1.06),(62,.22,1.02),(63,.28,.97)]]
registers=[(.39,.21,.17,.10,.08,.03,.02),(.51,.11,.14,.12,.065,.037,.014),(.34,.20,.12,.10,.12,.075,.045),(.50,.21,.05,.11,.065,.04,.025)]
with tempfile.TemporaryDirectory() as td:
 for i,(chord,reg) in enumerate(zip(chords,registers)):
  samples=round((4.25+(i%3)*.10)*rate);t=np.arange(samples)/rate;rng=np.random.default_rng(11690+i);x=np.zeros(samples)
  for j,(midi,delay,hold) in enumerate(chord):
   u=np.maximum(0,t-delay);f=440*2**((midi-69)/12);v=np.zeros(samples)
   dynamic=(1-np.exp(-u/(.036 if j<2 else .024)))*np.exp(-np.maximum(0,u-hold+.018)/(.16 if j<2 else .095))
   wall=(1+.028*np.sin(2*np.pi*(3.28+j*.15)*u+rng.uniform(0,6.28)))
   for k,h in enumerate(reg,1):
    theta=rng.uniform(0,.27)
    tick=2*np.pi*f*k*(u+.00026*np.sin(2*np.pi*(.48+i*.09)*u));v+=np.sin(tick+theta)*h
    if j>1:v+=np.sin(2*np.pi*f*k*(1.00175+.00059*i)*u+theta)*h*.19
   if j<2:v+=.22*np.sin(2*np.pi*f*2*u)+.054*np.sin(2*np.pi*f*3*u)
   v+=rng.normal(0,.024,samples)*np.exp(-u/.043)
   x+=v*dynamic*wall*(.65 if j<2 else .44-.029*j)
  # Deterministic room echoes and multiband decorrelation, wet enough for the vault
  # but retaining low dry pedal. Small diffusion scatter avoids a pitched delay comb.
  mixed=x.copy()
  for k in range(90):
   time=.023+k*.024+rng.uniform(-.007,.007);d=int(rate*time)
   mixed[d:]+=x[:-d]*(1 if k%3 else -.57)*(.118*math.exp(-time/1.26))/(1+k*.11)
  mixed*=np.minimum(1,t/.016)*np.minimum(1,(t[-1]-t)/.23)
  mixed=np.tanh(mixed*1.22);mixed*=.865/max(.1,max(abs(mixed)))
  fn=Path(td)/("stop%d.wav"%i)
  with wave.open(str(fn),'wb') as f:f.setparams((1,2,rate,0,'NONE','not compressed'));f.writeframes(np.asarray(mixed*32767,dtype='<i2').tobytes())
  subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',str(fn),'-c:a','libvorbis','-q:a','5',str(out/('chord_%d.ogg'%i))],check=True)
  print(i,len(mixed)/rate,"s, peak %.1f dBFS"%(20*math.log10(max(abs(mixed)))))
