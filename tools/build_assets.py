"""Rebuild atlas crops and original synthesized audio. Requires Pillow."""
from pathlib import Path
from PIL import Image
import math, random, struct, wave
ROOT=Path(__file__).resolve().parents[1]
A=ROOT/'assets'
for atlas,names in [('characters',['player','lumberjack','engineer','musk']),('props',['logs','shed','tree','crate'])]:
    im=Image.open(A/'source'/f'{atlas}.png').convert('RGBA')
    w,h=im.size
    for i,name in enumerate(names):
        crop=im.crop((i%2*w//2,i//2*h//2,(i%2+1)*w//2,(i//2+1)*h//2))
        box=crop.getbbox()
        if box: crop=crop.crop(box)
        crop.thumbnail((384,384),Image.Resampling.LANCZOS)
        crop.save(A/f'{name}.png')
actions=A/'source'/'actions.png'
if actions.exists():
    im=Image.open(actions).convert('RGBA')
    w,h=im.size
    for row,name in enumerate(['player','lumberjack','engineer','musk']):
        for col in range(6):
            cell=im.crop((col*w//6,row*h//4,(col+1)*w//6,(row+1)*h//4))
            cell.save(A/f'{name}_{col}.png')
ground=A/'source'/'ground.png'
if ground.exists():
    im=Image.open(ground).convert('RGB');im.thumbnail((512,512));im.save(A/'ground.png')
random.seed(471)
RATE=22050
for name,duration in [('shot',.16),('hit',.15),('windup',.2),('explosion',.55),('coin',.16),('victory',1.1),('step',.06),('music',16.0),('axe',.22),('blueprint',.25),('rocket_ignite',.35),('rocket_flight',.8),('death',.3),('wood',.18)]:
    data=[]
    for i in range(int(RATE*duration)):
        t=i/RATE
        env=(1-t/duration)**2
        noise=random.uniform(-1,1)
        if name=='shot': v=(noise*.6+math.sin(2*math.pi*(125*t-240*t*t))*.4)*env*.7
        elif name=='hit': v=noise*env*.55
        elif name=='explosion': v=(noise*.7+math.sin(2*math.pi*52*t)*.3)*env*.65
        elif name in ('rocket_ignite','rocket_flight'): v=(noise*.6+math.sin(2*math.pi*(100*t+90*t*t))*.25)*env*.5
        elif name=='axe': v=noise*math.sin(math.pi*t/duration)*env*.4
        elif name=='blueprint': v=noise*env*abs(math.sin(2*math.pi*35*t))*.3
        elif name=='death': v=math.sin(2*math.pi*(220*t-160*t*t))*env*.3
        elif name=='wood': v=(noise*.7+math.sin(2*math.pi*800*t)*.3)*env*.4
        elif name=='windup': v=noise*math.sin(math.pi*t/duration)*.16
        elif name=='step': v=noise*env*.2
        elif name=='coin': v=math.sin(2*math.pi*(1100 if t<.08 else 1650)*t)*env*.28
        elif name=='victory': v=math.sin(2*math.pi*[330,440,554,660][min(3,int(t*4))]*t)*env*.32
        else:
            beat=t%0.4
            bass=[55,55,65.4,49][int(t/4)%4]
            v=math.sin(2*math.pi*bass*t)*.22+math.sin(2*math.pi*(60*beat-70*beat*beat))*math.exp(-beat*30)*.45
            v+=noise*.08*math.exp(-(t%0.2)*65)
            v+=math.sin(2*math.pi*[220,261.63,293.66,196,220,329.63,293.66,164.81][int(t/.4)%8]*t)*math.exp(-(t%.4)*13)*.12
        data.append(struct.pack('<h',int(max(-1,min(1,v))*32767)))
    with wave.open(str(A/f'{name}.wav'),'wb') as out:
        out.setnchannels(1);out.setsampwidth(2);out.setframerate(RATE);out.writeframes(b''.join(data))
print('Rebuilt character frames, props, ground and original audio')
