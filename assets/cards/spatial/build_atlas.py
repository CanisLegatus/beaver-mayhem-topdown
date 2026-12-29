"""Original print design for Beaver Mayhem, no imported card artwork.
Pillow + DejaVu Serif, deterministic atlas. Regenerate: python3 build_atlas.py.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import random,math
W=192;H=256;SIZE=2048;PAD=6
atlas=Image.new('RGB',(SIZE,SIZE),(229,218,191))
f='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
s='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
dark=(36,40,38);red=(143,36,39);green=(32,70,56);gold=(186,141,72)
def font(size,path=f):return ImageFont.truetype(path,size)
def pip(d,x,y,sz,suit,col):
 d.text((x,y),suit,font=font(sz,s),fill=col,anchor='mm')
def court(d,rank,clr,suit):
 # Double-headed court silhouette, layered engraving-style costume, not an external artwork.
 for flip in (False,True):
  layer=Image.new('RGBA',(180,244));q=ImageDraw.Draw(layer)
  cx=90
  q.polygon([(43,120),(51,83),(72,76),(108,76),(129,86),(137,120)],fill=(36,66,55),outline=dark,width=2)
  q.polygon([(52,117),(56,88),(72,80),(89,119)],fill=clr,outline=gold,width=2)
  q.polygon([(91,119),(110,80),(124,95),(128,117)],fill=clr,outline=gold,width=2)
  q.ellipse((77,43,105,82),fill=(230,197,148),outline=dark,width=2)
  q.polygon([(75,57),(75,43),(83,34),(101,35),(108,44),(105,58),(100,48),(86,48),(80,58)],fill=(66,44,37),outline=dark)
  q.line((83,58,87,58),fill=dark,width=1);q.line((94,58,98,58),fill=dark,width=1);q.line((91,58,90,66,94,66),fill=dark,width=1);q.line((86,72,97,72),fill=dark,width=1)
  if rank==13:q.polygon([(74,43),(70,29),(81,35),(87,24),(94,34),(105,25),(110,43)],fill=gold,outline=dark,width=2)
  elif rank==12:q.polygon([(73,44),(74,34),(84,30),(92,20),(105,34),(108,44)],fill=gold,outline=dark,width=2)
  else:q.polygon([(73,43),(76,28),(91,23),(108,36),(112,43)],fill=clr,outline=gold,width=2)
  if rank==12:
   q.line((62,102,53,66),fill=gold,width=3);q.ellipse((46,56,59,68),fill=clr,outline=gold)
  else:
   q.polygon([(118,101),(120,60),(123,54),(126,60),(126,101)],fill=(218,211,183),outline=dark)
   q.line((113,87,131,87),fill=gold,width=3)
  for j in range(5):q.line((58+j*5,94+j*4,63+j*5,111),fill=gold,width=1)
  if flip:layer=layer.rotate(180)
  d._image.paste(layer,(6,6),layer)
positions={2:[(90,60),(90,184)],3:[(90,48),(90,122),(90,196)],4:[(62,59),(118,59),(62,185),(118,185)],5:[(62,59),(118,59),(90,122),(62,185),(118,185)],6:[(62,y) for y in (58,122,186)]+[(118,y) for y in (58,122,186)],7:[(62,y) for y in (51,122,193)]+[(118,y) for y in (51,122,193)]+[(90,86)],8:[(62,y) for y in (51,122,193)]+[(118,y) for y in (51,122,193)]+[(90,86),(90,158)],9:[(62,y) for y in (48,97,147,196)]+[(118,y) for y in (48,97,147,196)]+[(90,122)],10:[(62,y) for y in (48,97,147,196)]+[(118,y) for y in (48,97,147,196)]+[(90,73),(90,171)]}
suits='♠♥♣♦';ranks=['A','2','3','4','5','6','7','8','9','10','J','Q','K']
rng=random.Random(6108)
for i in range(53):
 tile=Image.new('RGB',(180,244));px=tile.load()
 for y in range(244):
  for x in range(180):
   n=rng.uniform(-2.2,2.2)+min(x,y,179-x,243-y,26)*.12
   px[x,y]=(round(238+n),round(226+n),round(200+n))
 d=ImageDraw.Draw(tile)
 if i==52:
  d.rounded_rectangle((5,5,174,238),radius=11,fill=green,outline=dark,width=2)
  d.rounded_rectangle((10,10,169,233),radius=8,outline=gold,width=2)
  d.rounded_rectangle((14,14,165,229),radius=6,outline=(113,119,79),width=1)
  for y in range(25,231,16):
   for x in range(24,166,16):
    d.polygon([(x,y-5),(x+5,y),(x,y+5),(x-5,y)],outline=(62,94,69),width=1)
  for y in (61,183):
   d.ellipse((68,y-22,112,y+22),fill=green,outline=gold,width=2)
   d.polygon([(90,y-16),(104,y),(90,y+16),(76,y)],outline=gold,width=2)
  d.rounded_rectangle((54,104,126,140),radius=9,fill=green,outline=gold,width=2)
  # symmetric interlaced dam motif
  d.line((65,126,74,114,83,130,96,114,106,130,115,118),fill=gold,width=2)
 else:
  r=i%13+1;su=suits[i//13];col=red if i//13 in (1,3) else dark
  d.rounded_rectangle((3,3,176,240),radius=8,outline=(196,175,141),width=1)
  def corner():
   c=Image.new('RGBA',(180,244));q=ImageDraw.Draw(c)
   q.text((14,19),ranks[r-1],font=font(23),fill=col,anchor='mm')
   pip(q,14,41,20,su,col)
   return c
  c=corner();tile.paste(c,(0,0),c);rev=c.rotate(180);tile.paste(rev,(0,0),rev)
  if r==1:pip(d,90,122,86,su,col)
  elif r<=10:
   for x,y in positions[r]:
    if y>122:
     mark=Image.new('RGBA',(50,50));md=ImageDraw.Draw(mark);pip(md,25,25,33,su,col);mark=mark.rotate(180);tile.paste(mark,(int(x-25),int(y-25)),mark)
    else:pip(d,x,y,33,su,col)
  else:
   d.rounded_rectangle((32,18,148,226),radius=3,outline=gold,width=1)
   court(d,r,col,su)
 x=(i%8)*W;y=(i//8)*H
 # Six-pixel extruded margins prevent neighbor-color aliasing at ordinary zoom-out mip levels.
 atlas.paste(tile.resize((180,244)),(x+PAD,y+PAD))
 atlas.paste(tile.crop((0,0,180,1)).resize((180,PAD)),(x+PAD,y))
 atlas.paste(tile.crop((0,243,180,244)).resize((180,PAD)),(x+PAD,y+250))
 atlas.paste(tile.crop((0,0,1,244)).resize((PAD,244)),(x,y+PAD))
 atlas.paste(tile.crop((179,0,180,244)).resize((PAD,244)),(x+186,y+PAD))
atlas.save(Path(__file__).with_name('playing_cards.jpg'),quality=92,subsampling=0,optimize=True)
