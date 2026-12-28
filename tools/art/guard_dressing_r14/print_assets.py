"""Original fictional utility prints. CPU-painted typographic textures, no external artwork."""
import random
from PIL import Image,ImageDraw,ImageFont
import numpy as np
from pathlib import Path
w=Path('.r14-interior-work');w.mkdir(exist_ok=True)
rng=np.random.default_rng(1404)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(s,b=False):return ImageFont.truetype(bold if b else font,s)
def grain(w,h,color,scale=3):
    v=rng.normal(0,scale,(h,w,1))
    return Image.fromarray(np.uint8(np.clip(np.array(color)[None,None,:]+v,0,255)),'RGB')
# Four separate cylindrical UV rows. Artwork centered on the visible +X side; 
# both seam edges are the same warm ceramic, not a duplicated label.
atlas=grain(1024,1024,(220,205,173),3)
for i,title in enumerate(['ВИНТЫ','ШАЙБЫ','ГАЙКИ','КРЕПЁЖ']):
    y=i*256
    paper=grain(270,104,(209,188,144),3)
    dd=ImageDraw.Draw(paper)
    dd.rectangle((2,2,267,101),outline=(125,100,58),width=2)
    dd.line((10,20,260,20),fill=(156,129,76),width=1)
    dd.text((135,7),'ПОЛИГОН № 4',font=F(12,True),anchor='mt',fill=(85,71,47))
    dd.text((135,33),title,font=F(34,True),anchor='mt',fill=(51,52,43))
    dd.text((135,78),'ЗАПАСНЫЕ ЧАСТИ',font=F(13),anchor='mt',fill=(91,80,54))
    # Slightly damaged corner and shelf wear, still a single printed texture.
    dd.polygon([(0,0),(8,0),(0,9)],fill=(220,205,173))
    for j in range(14):
      x=int(rng.integers(10,260));yy=int(rng.integers(3,101));dd.point((x,yy),fill=(151,129,92))
    atlas.paste(paper,(377,y+73))
atlas.save(w/'hardware-labels-r14.png',optimize=True)

wall=Image.new('RGB',(1024,1024),(189,178,150));d=ImageDraw.Draw(wall)
def panel(x,y,ww,hh,col):
    wall.paste(grain(ww,hh,col,3),(x,y))
    d.rectangle((x+4,y+4,x+ww-5,y+hh-5),outline=(122,103,71),width=2)
def txt(x,y,t,s=20,b=False,col=(54,56,48),anchor=None):
    d.text((x,y),t,font=F(s,b),fill=col,anchor=anchor)
# 504 x 760 safety notice
panel(4,4,504,760,(205,195,166))
d.rectangle((17,17,495,111),fill=(49,81,75))
txt(256,33,'ПОЛИГОН № 4',35,True,(226,219,182),'mt')
txt(256,77,'СЛУЖЕБНОЕ ПОМЕЩЕНИЕ',20,True,(221,218,191),'mt')
txt(256,143,'БЕЗОПАСНОСТЬ',41,True,anchor='mt')
txt(256,197,'НАЧИНАЕТСЯ С ТЕБЯ',26,True,anchor='mt')
# Original simple work-safety emblem drawn like a faded industrial screen print.
d.rounded_rectangle((94,249,418,416),radius=15,outline=(112,93,61),width=3)
d.polygon([(256,263),(176,388),(336,388)],fill=(194,147,61),outline=(82,70,44),width=3)
d.rectangle((249,303,263,350),fill=(66,63,46));d.ellipse((247,359,265,377),fill=(66,63,46))
for i,(a,b) in enumerate([('01  УХОДЯ,', 'закройте двери и окна'),('02  СООБЩАЙТЕ', 'о неисправностях'),('03  СОБЛЮДАЙТЕ', 'порядок на рабочем месте')]):
    yy=446+78*i;txt(39,yy,a,24,True);txt(39,yy+32,b,21)
d.line((27,690,487,690),fill=(125,104,75),width=2);txt(256,716,'СМЕНА · ОХРАНА · ПОРЯДОК',17,True,anchor='mt')
# Monthly flip-board calendar
panel(516,4,504,760,(220,212,187))
d.rectangle((528,18,1007,123),fill=(76,91,72))
txt(768,33,'ДЕКАБРЬ',55,True,(228,222,193),'mt')
txt(768,101,'ДЕЖУРНЫЙ КАЛЕНДАРЬ',16,True,(226,217,190),'ms')
xs=[538+64*i for i in range(8)]
for x in xs:d.line((x,167,x,614),fill=(145,135,105),width=2)
for i in range(7):d.line((538,167+i*74,986,167+i*74),fill=(145,135,105),width=2)
for i,v in enumerate(['ПН','ВТ','СР','ЧТ','ПТ','СБ','ВС']):txt(xs[i]+32,178,v,18,True,((123,55,47) if i>=5 else (57,63,51)),'mt')
for day in range(1,32):
    i=day-1;col=i%7;row=i//7
    txt(xs[col]+32,252+row*74,str(day),25,True,((123,55,47) if col>=5 else (63,61,46)),'mt')
d.ellipse((xs[2]+9,471,xs[2]+56,519),outline=(150,67,49),width=3)
txt(768,651,'ПРОВЕРКА ИНВЕНТАРЯ',20,True,anchor='mt')
txt(768,695,'В журнале — до передачи смены.',15,anchor='mt')
wall.save(w/'keeper-wall-atlas-r14.png',optimize=True)
# Reuse the courier's authored real cloth-weave as a small work-jacket material,
# subtly faded and desaturated. No new unrelated stock texture download.
src=Path('assets/jobs/guard/supply/courier_rebound_textures')
cloth=Image.open(src/'Slate_reinforced_textile.png').convert('RGB').resize((512,512),Image.Resampling.LANCZOS)
a=np.asarray(cloth,dtype=np.float32)/255
a=(a*1.35)*np.array([.92,.98,1.10])[None,None,:]+.024
Image.fromarray(np.uint8(np.clip(a*255+.5,0,255)), 'RGB').save(w/'keeper-coat-twill-r14.png',optimize=True)
n=Image.open(src/'workwear_weave_normal.png').convert('RGB').resize((512,512),Image.Resampling.LANCZOS)
nn=np.asarray(n,dtype=np.float32)/127.5-1.0;nn/=np.maximum(1e-4,np.linalg.norm(nn,axis=-1,keepdims=True))
Image.fromarray(np.uint8(np.clip((nn*.5+.5)*255+.5,0,255)), 'RGB').save(w/'keeper-coat-normal-r14.png',optimize=True)
