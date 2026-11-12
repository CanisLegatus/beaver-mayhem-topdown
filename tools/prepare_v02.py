"""Deterministic crops of committed v0.2 generated atlases, plus original rain sound."""
from pathlib import Path
from PIL import Image
import random, math, struct, wave
A=Path(__file__).resolve().parents[1]/'assets'
def atlas(name,cols,rows,names,trim=True):
    im=Image.open(A/'source'/name).convert('RGBA');w,h=im.size
    for i,name in enumerate(names):
        col=i%cols;row=i//cols
        tile=im.crop((col*w//cols,row*h//rows,(col+1)*w//cols,(row+1)*h//rows))
        if trim:
            box=tile.getchannel('A').point(lambda v:255 if v>8 else 0).getbbox()
            if box:tile=tile.crop(box)
        tile.thumbnail((512,512),Image.Resampling.LANCZOS)
        tile.save(A/f'{name}.png')
atlas('npc-v02.png',3,2,['trump_0','trump_1','trump_2','keeper_0','keeper_1','keeper_2'])
atlas('vehicles-v02.png',2,1,['rocket','roadster'])
atlas('furniture-v02.png',3,2,['bed','table','bar','wardrobe','chair','stove'])
atlas('terrain-v02.png',2,2,['forest_ground','field_ground','town_ground','water'],False)
r=random.Random(2026);smooth=0;data=[];rate=22050
for i in range(rate*8):
    t=i/rate;smooth=smooth*.83+r.uniform(-1,1)*.17
    value=smooth*.34+r.uniform(-1,1)*.035+math.sin(t*2*math.pi*74)*.004
    data.append(struct.pack('<h',int(value*32767)))
with wave.open(str(A/'rain.wav'),'wb') as out:
    out.setnchannels(1);out.setsampwidth(2);out.setframerate(rate);out.writeframes(b''.join(data))
print('v0.2: 18 original sprites/textures and rain ambience rebuilt')
