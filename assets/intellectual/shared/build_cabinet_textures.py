"""Original, deterministic texture art. Fonts used for rasterization only."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import math,random,os
root=os.path.dirname(__file__)
data=[
("rubik","КУБИК РУБИКА","#a33c36","cube"),
("ghost_cube","GHOST CUBE","#66796d","ghost"),
("square1","SQUARE-1","#273e4f","square"),
("hypercube4","ГИПЕРКУБ 4D","#644b78","hyper"),
("fifteen","ПЯТНАШКИ","#81562e","grid"),
("klotski","КЛОЦКИ","#88623d","blocks"),
("peg_solitaire","PEG SOLITAIRE","#2d6254","pegs"),
("hanoi","ХАНОЙСКАЯ БАШНЯ","#845d32","hanoi"),
("soma","КУБИК СОМА","#6b4c42","cube"),
("shogi","СЁГИ","#4c5f81","shogi"),
("dai_shogi","ДАЙ СЁГИ","#8b4937","shogi"),
("xiangqi","СЯНЦИ","#9f4439","xiangqi"),
("mastermind","MASTERMIND","#365c65","pins"),
("lights_out","LIGHTS OUT","#574c6d","grid"),
("sprouts","SPROUTS","#5f7550","sprouts"),
("ricochet","РИКОШЕТНЫЕ РОБОТЫ","#36495c","robot"),
("einstein","ЗАГАДКА ЭЙНШТЕЙНА","#825932","hat"),
("digital_electronics","ЦИФРОВАЯ ЭЛЕКТРОНИКА","#2e6552","circuit"),
("turing_machine","МАШИНА ТЬЮРИНГА","#536368","tape"),
("programmable_robot","ПРОГРАММИРУЕМЫЙ РОБОТ","#4c5373","robot"),
("domino","ДОМИНО","#343d40","domino"),
]
font="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
serif="/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"
def glyph(d,kind,c):
 x,y=83,94;ink=c;w=4
 def line(points,width=w):d.line(points,fill=ink,width=width,joint="curve")
 def box(b):d.rounded_rectangle(b,6,outline=ink,width=w)
 if kind in ["cube","ghost","square","hyper"]:
  if kind=="hyper":
   box((24,35,135,150));box((50,10,160,119));line([(24,35),(50,10)]);line([(135,35),(160,10)]);line([(24,150),(50,119)]);line([(135,150),(160,119)])
  else:
   line([(25,66),(79,35),(135,66),(135,127),(79,158),(25,127),(25,66),(79,96),(135,66)])
   line([(79,96),(79,158)]);line([(52,50),(107,82),(107,141)]);line([(25,96),(79,127),(135,97)]);line([(53,81),(53,141)]);line([(107,50),(52,82)])
 elif kind in ["grid","blocks","pegs","pins"]:
  for i in range(3):
   for j in range(3):
    bx=28+i*40;by=39+j*40
    if kind in ("pegs","pins"):d.ellipse((bx,by,bx+25,by+25),outline=ink,width=4)
    elif kind=="blocks" and i==1 and j==1:d.rectangle((bx-13,by-17,bx+38,by+35),fill=ink)
    else:box((bx,by,bx+29,by+29))
 elif kind=="hanoi":
  for cx in [42,80,120]:line([(cx,136),(cx,32)])
  line([(15,142),(150,142)],6)
  for n,b in enumerate([58,48,38,28,18]):d.rounded_rectangle((80-b/2,125-n*14,80+b/2,135-n*14),3,fill=ink)
 elif kind=="shogi":
  line([(28,145),(132,145),(124,64),(80,25),(36,64),(28,145)],5)
  f=ImageFont.truetype(serif,36);d.text((80,98),"K",font=f,fill=ink,anchor="mm")
 elif kind=="xiangqi":
  for i in range(4):line([(30,42+i*30),(132,42+i*30)],2);line([(30+i*34,42),(30+i*34,132)],2)
  d.ellipse((61,31,104,75),fill=ink);d.ellipse((24,101,67,144),fill=ink)
 elif kind=="sprouts":
  for a in [(27,45),(130,68),(70,140)]:d.ellipse((a[0]-6,a[1]-6,a[0]+6,a[1]+6),fill=ink)
  d.arc((25,35,139,145),190,510,fill=ink,width=4);line([(27,45),(70,140)])
 elif kind=="robot":
  box((43,42,120,128));box((60,15,104,46));line([(82,14),(82,5)]);line([(43,69),(21,84),(30,115)]);line([(120,69),(145,85),(134,117)]);line([(61,129),(61,149)]);line([(103,129),(103,149)])
  for cx in [73,93]:d.ellipse((cx-5,28,cx+5,38),fill=ink)
 elif kind=="hat":
  line([(24,138),(146,138),(146,145),(24,145),(24,138)],5);d.rounded_rectangle((49,57,120,136),radius=10,outline=ink,width=5);line([(49,112),(120,112)])
 elif kind=="circuit":
  box((48,52,115,128))
  for offset in range(4):
   line([(33,60+offset*19),(48,60+offset*19)]);line([(115,60+offset*19),(143,60+offset*19)])
  for cx in [34,142]:d.ellipse((cx-4,56,cx+4,64),fill=ink)
 elif kind=="tape":
  for a in range(4):box((20+a*34,76,51+a*34,116))
  line([(80,25),(80,63),(68,47),(80,63),(92,47)],5)
 elif kind=="domino":
  box((49,20,113,160));line([(49,90),(113,90)])
  for cx,cy in [(66,45),(97,71),(66,109),(81,125),(96,140)]:d.ellipse((cx-6,cy-6,cx+6,cy+6),fill=ink)
def split(text,size,width):
 f=ImageFont.truetype(font,size)
 if f.getlength(text)<=width:return [text],f
 words=text.split();lines=[];cur=""
 for word in words:
  if cur and f.getlength(cur+" "+word)>width:lines.append(cur);cur=word
  else:cur=(cur+" "+word).strip()
 if cur:lines.append(cur)
 while max(f.getlength(v) for v in lines)>width and size>25:
  size-=1;f=ImageFont.truetype(font,size)
 return lines,f
W,H=512,192;atlas=Image.new("RGB",(W*3,H*7))
random.seed(45)
for i,(id,title,color,kind) in enumerate(data):
 im=Image.new("RGB",(W,H),color);d=ImageDraw.Draw(im);base=im.getpixel((1,1));pix=im.load()
 for y in range(H):
  for x in range(W):
   fade=6*math.sin(x*.025)+random.randint(-4,4)+2*math.sin(y*.14)
   pix[x,y]=tuple(max(0,min(255,int(c+fade))) for c in base)
 d=ImageDraw.Draw(im);ivory="#ebdbb3";dark="#28322f"
 d.rounded_rectangle((9,9,502,182),10,outline="#e1ba7b",width=3)
 d.rounded_rectangle((18,18,168,173),8,fill="#e1cc9e",outline="#d5aa64",width=3)
 glyph(d,kind,dark)
 d.text((184,32),"МАСТЕРСКАЯ • ИГРОТЕКА",font=ImageFont.truetype(serif,15),fill=ivory)
 lines,f=split(title,34,298)
 line_h=39 if len(lines)>1 else 44; top=88-(len(lines)-1)*line_h*.5
 for n,line in enumerate(lines):d.text((184,top+n*line_h),line,font=f,fill=ivory,anchor="lm")
 d.line((184,147,478,147),fill="#d8bd90",width=2)
 d.text((185,158),f"КОЛЛЕКЦИЯ  /  № {i+1:02d}",font=ImageFont.truetype(serif,17),fill=ivory)
 # Small worn corners are printed into the sleeve.
 for x,y in [(10,14),(492,14),(11,175),(491,172)]:
  d.line((x,y,x+7,y-3),fill="#af9676",width=1)
 atlas.paste(im,((i%3)*W,(i//3)*H))
atlas=atlas.resize((1152,1008),Image.Resampling.LANCZOS)
atlas.save(os.path.join(root,"cabinet_print.jpg"),quality=88,subsampling=0,optimize=True)
# Wood grain, longitudinal fibers, knots and individual tiny pores.
w,h=512,1024;tex=Image.new("RGB",(w,h));pix=tex.load();random.seed(901);knots=[(85,240),(399,670),(180,900)]
for y in range(h):
 for x in range(w):
  wave=x+4.0*math.sin(y/139)+2.5*math.sin(y/47+x/115)
  for kx,ky in knots:
   dx=x-kx;dy=(y-ky)*.48;dd=dx*dx+dy*dy
   wave+=dx*math.exp(-dd/2700)*.95
  grain=math.sin(wave*.34)*12+math.sin(wave*.108)*14+math.sin(wave*1.27)*4+math.sin(wave*2.6+y*.12)*1.6
  tone=grain+random.gauss(0,1.8)+math.sin(y/180)*2
  pix[x,y]=(max(0,min(255,int(86+tone))),max(0,min(255,int(55+tone*.80))),max(0,min(255,int(31+tone*.57))))
tex.save(os.path.join(root,"cabinet_wood.jpg"),quality=92)
