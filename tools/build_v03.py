"""Original deterministic v0.3 illustrated props, vehicles, drones, roofs and synthesized SFX.
Pillow supersampling; no external assets. Existing character art is retained.
"""
from PIL import Image, ImageDraw, ImageFilter
from pathlib import Path
import random, math, wave, struct
A=Path(__file__).resolve().parents[1]/'assets'
S=3
INK='#152b30'
def canvas(w=160,h=160):
 im=Image.new('RGBA',(w*S,h*S));return im,ImageDraw.Draw(im)
def poly(d,pts,fill,outline=INK,width=2):
 pts=[(int(x*S),int(y*S)) for x,y in pts];d.polygon(pts,fill=fill)
 if outline:d.line(pts+[pts[0]],fill=outline,width=width*S,joint='curve')
def box(d,r,fill,outline=INK,width=2):d.rounded_rectangle(tuple(int(v*S) for v in r),radius=3*S,fill=fill,outline=outline,width=width*S)
def line(d,pts,color,width=2):d.line([(int(x*S),int(y*S)) for x,y in pts],fill=color,width=width*S,joint='curve')
def ellipse(d,r,fill,outline=INK,width=2):d.ellipse(tuple(int(v*S) for v in r),fill=fill,outline=outline,width=width*S)
def save(im,name):im.resize((im.width//S,im.height//S),Image.Resampling.LANCZOS).save(A/(name+'.png'))
# Wedge pickup, top-down three-quarter, front toward north.
im,d=canvas(180,300)
ellipse(d,(12,20,176,295),'#0e202766',None)
for x in [20,142]:
 for y in [62,215]:
  box(d,(x,y,x+19,y+48),'#17272b');line(d,[(x+5,y+5),(x+5,y+40)],'#536262',3)
poly(d,[(29,32),(62,12),(119,12),(151,32),(157,257),(140,280),(39,280),(23,255)],'#9ba9a7',width=3)
poly(d,[(29,32),(62,12),(119,12),(151,32),(143,84),(37,84)],'#d4dfd4')
poly(d,[(37,84),(143,84),(130,151),(49,151)],'#304b56')
poly(d,[(48,88),(133,88),(124,127),(56,127)],'#1a343f')
line(d,[(52,95),(117,95)],'#66868c',2)
poly(d,[(49,151),(130,151),(140,197),(40,197)],'#b9c7bc')
poly(d,[(40,197),(140,197),(140,263),(40,263)],'#344d51')
for y in range(203,262,8):line(d,[(44,y),(136,y)],'#7a9290',2)
poly(d,[(29,32),(37,84),(49,151),(40,263),(28,250)],'#71898b')
poly(d,[(151,32),(143,84),(130,151),(140,263),(153,250)],'#dce0c9')
line(d,[(35,34),(145,34)],'#e1ffff',5)
line(d,[(39,269),(140,269)],'#ff715b',4)
for x in [35,136]:box(d,(x,126,x+10,132),'#263d42')
line(d,[(65,20),(116,20)],'#faf5d6',2)
save(im,'cybertruck')
# Two drones: structured housings and four rotors, distinct center silhouettes.
for name,color in [('guard_drone','#69d8ef'),('electric_drone','#ffcb69')]:
 im,d=canvas(140,140)
 for x,y in [(30,30),(110,30),(30,110),(110,110)]:
  line(d,[(70,70),(x,y)],'#587776',9)
  ellipse(d,(x-25,y-25,x+25,y+25),'#29464b99','#7c9992',2)
  ellipse(d,(x-16,y-16,x+16,y+16),'#142c3266',color,2)
  line(d,[(x-19,y-4),(x+19,y+4)],'#a6c0b4',4)
  ellipse(d,(x-4,y-4,x+4,y+4),'#dde8cd')
 poly(d,[(70,35),(94,56),(94,85),(70,106),(46,85),(46,56)],'#b9cac1',width=3)
 poly(d,[(70,42),(86,59),(86,80),(70,96),(54,80),(54,59)],'#294854')
 if name=='guard_drone':poly(d,[(59,58),(81,58),(79,76),(70,84),(61,76)],color,None)
 else:poly(d,[(73,50),(60,71),(69,71),(65,88),(82,64),(73,64)],color,None)
 for x in [47,89]:ellipse(d,(x-3,66,x+3,74),color,None)
 save(im,name)
im,d=canvas(120,120)
for a in range(3):
 t=a*math.tau/3;x=60+math.cos(t)*47;y=66+math.sin(t)*42
 line(d,[(60,60),(x,y)],'#718b85',11);ellipse(d,(x-12,y-8,x+12,y+8),'#2b4245')
ellipse(d,(30,30,90,90),'#778b81',width=3);ellipse(d,(39,39,81,81),'#263f46');save(im,'turret_base')
im,d=canvas(100,140)
box(d,(30,11,70,90),'#647b77');box(d,(34,6,66,53),'#b6c1ac');box(d,(38,0,62,18),'#253e43')
poly(d,[(26,62),(74,62),(82,112),(18,112)],'#8b9d8d');box(d,(33,80,67,119),'#304e51');ellipse(d,(40,85,60,104),'#f3c471');save(im,'turret_gun')
# Individual tree silhouettes and local equipment.
r=random.Random(303)
for index in range(8):
 im,d=canvas(180,220)
 line(d,[(89,120),(89,209)],'#624c36',15);line(d,[(86,135),(86,206)],'#c19a5d',4)
 if index<4:
  for j in range(5):
   y=26+j*29;w=26+j*11+(index%2)*5
   poly(d,[(90,8+j*24),(90-w,y+55),(86,y+42),(90+w,y+55)],['#23493f','#315d48','#3b6850','#52765a'][(j+index)%4])
   line(d,[(90,20+j*24),(90-w+10,y+48)],'#71855d',2)
 else:
  for j in range(28):
   a=r.random()*math.tau;rr=math.sqrt(r.random())*60
   x=90+math.cos(a)*rr;y=90+math.sin(a)*rr*.95
   rad=r.randrange(17,33)
   ellipse(d,(x-rad,y-rad,x+rad,y+rad),['#35563f','#4d704d','#688152','#7e8d5a'][j%4],INK,1)
  for j in range(12):
   x=r.randrange(45,128);y=r.randrange(48,121);line(d,[(x,y),(x+8,y-2)],'#a5a16c',2)
 save(im,'tree_v3_'+str(index))
for name in ['hay','tractor','cart','stump','bush','rock','wheat','corn','fence','timber','flowers','well']:
 im,d=canvas()
 if name in ['wheat','corn']:
  for j in range(16):
   x=22+(j%4)*30;y=25+(j//4)*30
   line(d,[(x,y+21),(x,y-14)],'#898e49',3)
   for k in range(4):
    if name=='wheat':ellipse(d,(x-7,y-15+k*5,x+7,y-7+k*5),'#d9bd6b',None)
    else:
     poly(d,[(x,y),(x-14,y-12),(x-3,y+15)],'#52734c');poly(d,[(x,y+5),(x+15,y-5),(x+4,y+19)],'#6e8b4c')
 elif name=='tractor':
  for x in [26,106]:
   box(d,(x,26,x+26,76),'#233735');box(d,(x-2,100,x+30,149),'#192d30')
   for y in range(105,146,9):line(d,[(x,y),(x+24,y-3)],'#66736a',3)
  box(d,(51,18,109,144),'#a3543a');box(d,(56,26,104,77),'#dcaa65')
  for y in range(31,71,8):line(d,[(60,y),(100,y)],'#553b30',3)
  box(d,(45,87,115,136),'#ddb978');box(d,(53,94,107,124),'#385961');box(d,(112,48,121,91),'#304349')
  ellipse(d,(60,18,73,31),'#fff2b3');ellipse(d,(88,18,101,31),'#fff2b3')
 elif name=='cart':
  for x in [15,123]:box(d,(x,58,x+22,115),'#253a37')
  box(d,(30,29,130,127),'#88603b')
  for y in range(36,125,14):line(d,[(34,y),(126,y)],'#c09c61',3)
  line(d,[(75,126),(75,156)],'#b79a63',7)
 elif name=='hay':
  box(d,(19,36,141,124),'#9d7b3e')
  for i in range(100):
   x=r.randrange(24,136);y=r.randrange(40,119);line(d,[(x,y),(x+5,y-6)],'#d3b769',1)
  for x in [48,109]:line(d,[(x,38),(x,123)],'#5f5840',4)
 elif name in ['stump','well']:
  ellipse(d,(33,30,129,138),'#5c4c3a');ellipse(d,(25,23,135,109),'#d2b27b')
  for rad in [15,26,37]:ellipse(d,(80-rad,66-rad*.7,80+rad,66+rad*.7),'#9e7b4e00','#7d633e',2)
  if name=='well':ellipse(d,(43,39,117,96),'#294549')
 elif name in ['bush','flowers']:
  for j in range(23):
   x=r.randrange(30,130);y=r.randrange(37,125);ellipse(d,(x-17,y-13,x+17,y+13),['#426744','#577951','#748951'][j%3],width=1)
   if name=='flowers':ellipse(d,(x-3,y-3,x+3,y+3),'#dfb4a2',None)
 elif name=='rock':
  poly(d,[(24,111),(30,57),(72,28),(119,45),(141,105),(105,136),(54,130)],'#687c76',width=3)
  poly(d,[(30,57),(72,28),(119,45),(96,85),(55,92)],'#9caa95');line(d,[(55,92),(81,120),(110,106)],'#415c58',3)
 elif name=='fence':
  for y in [52,96]:box(d,(4,y,156,y+13),'#bc9c64')
  for x in [15,75,135]:box(d,(x,31,x+13,127),'#806343')
 else:
  for j in range(5):
   y=35+j*21;box(d,(12,y,148,y+20),'#87603b');ellipse(d,(125,y,148,y+20),'#dbbd81');ellipse(d,(130,y+4,143,y+16),'#bc9359')
 save(im,name)
# Roof panels: wood shingles, patinated metal and slate, seamless local detail.
for idx,palette in enumerate([('#74523f','#a27b52'),('#4a6865','#7c9990'),('#6c6660','#a89b80'),('#77554b','#b47a5b')]):
 im,d=canvas(240,290);box(d,(2,2,238,288),palette[0],width=3)
 for y in range(6,285,13):
  line(d,[(7,y),(233,y)],palette[1],2)
  for x in range(12+(y//13%2)*18,230,36):line(d,[(x,y),(x,y+11)],INK,1)
 poly(d,[(7,8),(119,8),(119,282),(7,282)],'#ffffff13',None)
 line(d,[(120,6),(120,284)],'#d3bc87',4)
 box(d,(155,40,184,72),'#354747');box(d,(158,41,181,62),'#a5aaa0')
 save(im,'roof_v3_'+str(idx))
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
print('v0.3: original illustrated art and synthesized sounds built')
# Periodic neutral ground: exact wrapping at texture edges.
im=Image.new('RGBA',(256,256),(205,209,193,255));d=ImageDraw.Draw(im);r=random.Random(44)
for i in range(9000):
 x=r.randrange(256);y=r.randrange(256);c=r.randrange(140,245);d.point((x,y),fill=(c,c,min(255,c+3),255))
im=im.filter(ImageFilter.GaussianBlur(.65));im.save(A/'terrain_v3.png')

# Subtle hand-painted surface grain and directional lighting across all new props.
from PIL import ImageChops
names=['cybertruck','guard_drone','electric_drone','turret_base','turret_gun','hay','tractor','cart','stump','bush','rock','wheat','corn','fence','timber','flowers','well']+[f'tree_v3_{i}' for i in range(8)]+[f'roof_v3_{i}' for i in range(4)]
for name in names:
 im=Image.open(A/(name+'.png')).convert('RGBA');w,h=im.size
 pixels=im.load();rng=random.Random(303+sum(map(ord,name)))
 for y in range(h):
  for x in range(w):
   red,green,blue,alpha=pixels[x,y]
   if not alpha:continue
   light=1.08-.20*y/h+.06*(1-x/w)+rng.uniform(-.065,.065)
   pixels[x,y]=(min(255,int(red*light)),min(255,int(green*light)),min(255,int(blue*light)),alpha)
 im.save(A/(name+'.png'))
