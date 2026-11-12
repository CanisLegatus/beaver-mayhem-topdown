"""Build original synthesized audio and import imagegen art.
Raster content comes exclusively from assets/source/art-refresh/manifest.json.
This tool cannot regenerate the rejected procedural/vector stand-ins.
"""
from pathlib import Path
import random, math, wave, struct, runpy
A=Path(__file__).resolve().parents[1]/'assets'
# Noise + pitch envelopes for characteristic original sound cues.
rate=22050
for idx,name in enumerate(['reflect','collision','charge','deploy','electric','shield','radio','engine','orbital','turret','heavy_shot']):
 dur=1.1 if name in ['engine','orbital'] else .28
 data=[];rr=random.Random(300+idx)
 for i in range(int(rate*dur)):
  t=i/rate;env=(1-t/dur)**2
  freq={'reflect':950,'electric':130,'radio':1700,'shield':640,'engine':65,'orbital':48,'heavy_shot':55}.get(name,180)
  v=(math.sin(math.tau*(freq*t+80*t*t))*.5+rr.uniform(-1,1)*(.65 if name in ['heavy_shot','orbital','collision'] else .22))*env*.7
  data.append(struct.pack('<h',int(max(-1,min(1,v))*32700)))
 with wave.open(str(A/(name+'.wav')),'wb') as f:f.setnchannels(1);f.setsampwidth(2);f.setframerate(rate);f.writeframes(b''.join(data))

runpy.run_path(str(A.parent/'tools/import_imagegen.py'),run_name='__main__')
