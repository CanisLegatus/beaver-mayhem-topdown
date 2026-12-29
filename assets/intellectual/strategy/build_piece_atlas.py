"""Original printed piece faces using Noto CJK (OFL), raster outputs only."""
from PIL import Image,ImageDraw,ImageFont
import random,json,os
root=os.path.dirname(__file__)
roles={"K":"王","G":"金","S":"銀","C":"銅","FL":"豹","L":"香","RC":"車","B":"角","BT":"虎","PH":"鳳","KR":"麒","SM":"横","VM":"竪","R":"飛","DH":"馬","DK":"龍","FK":"奔","LN":"獅","P":"歩","GB":"仲","DE":"象","AB":"猪","CS":"猫","EW":"狼","FD":"飛龍","I":"鉄","N":"桂","ST":"石","VO":"牛","WH":"駒","W":"鯨","FS":"鹿","FO":"飛牛","FB":"奔猪","HF":"鷹","SE":"鷲","CP":"太"}
modern={"P":"と","L":"杏","N":"圭","S":"全","R":"龍","B":"馬"}
xiang={"K":("帥","將"),"A":("仕","士"),"E":("相","象"),"H":("馬","馬"),"R":("車","車"),"T":("炮","砲"),"P":("兵","卒")}
items=[]
for role,glyph in roles.items():items.append(("j:"+role,glyph,role,False,False))
for role,glyph in roles.items():items.append(("d:"+role,glyph,role,True,False))
for base,glyph in modern.items():items.append(("p:"+base,glyph,"+"+base,True,False))
for role,pair in xiang.items():
 for side,glyph in enumerate(pair):items.append(("x:"+role+str(side),glyph,role,side==0,True))
# 96 printable faces fit one 1536×1024 atlas. Offline rasterization avoids
# Android default-font missing glyphs and per-piece font atlas creation.
size=128;cols=12;rows=10;im=Image.new("RGB",(cols*size,rows*size))
font="/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc";latin="/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf";random.seed(8)
mapping={}
for i,(key,glyph,short,red,circle) in enumerate(items):
 tile=Image.new("RGB",(size,size),"#c9a76e" if not circle else "#bd8b52");pix=tile.load()
 for y in range(size):
  for x in range(size):
   base=(201,167,110) if not circle else (189,139,82)
   tone=random.randint(-3,3)+(x%7==0)*2
   pix[x,y]=tuple(c+tone for c in base)
 d=ImageDraw.Draw(tile);ink="#a12821" if red else "#2b2117"
 f=ImageFont.truetype(font,51 if len(glyph)==1 else 34,index=0)
 d.text((64,45),glyph,fill=ink,font=f,anchor="mm")
 d.text((64,90),short,fill=ink,font=ImageFont.truetype(latin,23),anchor="mm")
 if circle:d.ellipse((9,9,119,119),outline=ink,width=2)
 else:d.line((24,108,104,108),fill="#8d7046",width=1)
 im.paste(tile,(i%cols*size,i//cols*size));mapping[key]=i
# River and captured-piece count are equally baked, avoiding first-use font work.
extra=[("river","楚河 漢界")]+[("n:"+str(i),str(i)) for i in range(1,19)]
for j,(key,label) in enumerate(extra,start=len(items)):
 tile=Image.new("RGB",(size,size),"#d2a66d" if key=="river" else "#e1c48c")
 d=ImageDraw.Draw(tile)
 if key=="river":
  d.text((64,45),"楚 河",fill="#593822",font=ImageFont.truetype(font,24,index=0),anchor="mm")
  d.text((64,83),"漢 界",fill="#593822",font=ImageFont.truetype(font,24,index=0),anchor="mm")
 else:d.text((64,64),label,fill="#572f20",font=ImageFont.truetype(latin,55),anchor="mm")
 im.paste(tile,(j%cols*size,j//cols*size));mapping[key]=j
im.save(os.path.join(root,"piece_print_atlas.jpg"),quality=91,subsampling=0,optimize=True)
open(os.path.join(root,"piece_print_map.json"),"w").write(json.dumps(mapping,separators=(",",":")))
