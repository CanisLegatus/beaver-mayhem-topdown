"""Original fictional keeper paper goods, drawn at texture resolution; no outside imagery."""
from PIL import Image,ImageDraw,ImageFont
import random
from pathlib import Path
random.seed(720)
root=Path.cwd();out=root/'.r11-work/dressing-r12/keeper-paper-atlas.png'
im=Image.new('RGB',(2048,1024),(197,175,134)); d=ImageDraw.Draw(im)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';bold='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def F(size,b=False):return ImageFont.truetype(bold if b else font,size)
def paper(box,base):
 x,y,w,h=box
 for i in range(2500):
  a=random.randrange(x,x+w);b=random.randrange(y,y+h);v=random.randint(-9,9)
  c=tuple(max(0,min(255,n+v)) for n in base);d.point((a,b),fill=c)
 d.rectangle((x,y,x+w-1,y+h-1),outline=(150,124,83),width=2)
def rect(box,base):
 x,y,w,h=box;d.rectangle((x,y,x+w-1,y+h-1),fill=base);paper(box,base)
def txt(x,y,text,size=18,fill=(59,56,39),b=False):d.text((x,y),text,font=F(size,b),fill=fill)
# layout: map 0..511x0..639; roster 512..895x0..639; memo 896..1215x0..319;
# journal 1216..1599x0..511; newspaper 1600..2047x0..511; labels lower half
rect((0,0,512,640),(213,192,145));txt(30,18,'СХЕМА ПОЛИГОНА № 4',28,b=True);txt(30,58,'Пост охраны • служебный проезд',16)
# pale shaded vegetation, road and correct number of numbered bays
for r in [(32,106,108,540),(410,103,480,540),(120,97,399,147)]:d.rectangle(r,fill=(146,155,105))
d.rectangle((110,147,410,551),fill=(191,181,141));d.line((126,151,126,551,399,551,399,151,126,151),fill=(94,93,66),width=5)
d.rectangle((203,457,320,538),fill=(140,106,65),outline=(68,59,39),width=3);txt(210,486,'ПОСТ',17,b=True)
d.line((257,457,257,280),fill=(170,159,123),width=54)
for i in range(6):
 x=158+(i%3)*80;y=192+(i//3)*70
 d.rounded_rectangle((x,y,x+51,y+45),radius=6,fill=(108,114,80),outline=(66,63,45),width=2);txt(x+16,y+11,str(i+1),17,(235,222,174),True)
d.line((300,330,322,362),fill=(155,51,40),width=11);d.line((322,330,300,362),fill=(155,51,40),width=11)
d.line((257,549,257,602),fill=(125,117,84),width=21);txt(282,576,'КАЛИТКА',17)
d.line((446,170,446,111),fill=(60,63,43),width=4);d.polygon([(446,95),(432,124),(460,124)],fill=(60,63,43));txt(437,73,'С',20,b=True)
txt(26,607,'Схема дежурного • не для навигации',15)
rect((512,0,384,640),(222,207,168));txt(532,20,'ГРАФИК ДЕЖУРСТВ',23,b=True);txt(532,54,'Пост № 4 / декабрь',17)
xs=[530,606,742,872];y=97
for x in xs:d.line((x,y,x,533),fill=(119,106,79),width=2)
for i in range(12):
 yy=y+i*39;d.line((530,yy,872,yy),fill=(119,106,79),width=2)
 if i==0:
  for a,t in zip(xs,['Дата','Смена','Отметка']):txt(a+5,yy+8,t,15,b=True)
 elif i<11:
  txt(535,yy+8,f'{17+i:02d}.12',16);txt(612,yy+8,'20:00–09:00',15);txt(752,yy+8,['✓','✓','✓','Д','✓'][i%5],18,(80,103,68),True)
txt(532,561,'Проверить рацию, баклажку,',16);txt(532,584,'щиток и корм Жучки.',16)
rect((896,0,320,320),(225,198,134));txt(915,20,'ПАМЯТКА',27,b=True);txt(915,65,'При передаче смены:',17,b=True)
for j,t in enumerate(['— проверить мешки','— принять расходники','— записать замечания','— закрыть калитку']):txt(915,105+j*42,t,16)
# journal cover stamped on faded navy canvas
rect((1216,0,384,512),(55,68,59));d.rounded_rectangle((1235,18,1581,491),radius=9,outline=(177,143,79),width=3)
txt(1274,104,'ЖУРНАЛ',32,(194,156,87),True);txt(1255,153,'ДЕЖУРСТВ',29,(194,156,87),True)
d.ellipse((1375,222,1442,288),outline=(190,153,87),width=3);txt(1389,233,'4',34,(190,153,87),True);txt(1263,363,'ПОЛИГОН № 4',21,(186,149,82),True)
# local fictional folded newspaper
rect((1600,0,448,512),(213,203,177));txt(1617,13,'ВЕСТИ ОКРУГА',34,b=True);d.line((1616,62,2031,62),fill=(62,58,47),width=4)
txt(1619,75,'Субботнее издание     № 104',15)
txt(1618,110,'ПОРТ ГОТОВИТСЯ',26,b=True);txt(1618,143,'К НОВОМУ СЕЗОНУ',26,b=True)
d.rectangle((1618,186,1818,294),fill=(116,121,110));d.rectangle((1642,249,1795,273),fill=(67,79,73))
d.line((1650,242,1703,210,1770,244),fill=(48,58,56),width=4)
for col in [1618,1830]:
 for i in range(10):
  yy=310+i*16;d.line((col,yy,col+random.randint(125,194),yy),fill=(96,88,69),width=2)
# labels for 4 jars, tool cases and oil can
for j,t in enumerate(['ВИНТЫ','ШАЙБЫ','ГАЙКИ','КРЕПЁЖ']):
 x=j*240;rect((x,672,232,140),(217,195,152));d.rectangle((x+4,676,x+227,806),outline=(105,86,54),width=3);txt(x+15,706,t,29,b=True)
rect((976,672,360,140),(178,173,124));txt(1002,700,'ИНСТРУМЕНТ',27,b=True);txt(1002,746,'ПОСТ № 4',19)
rect((1352,672,360,140),(208,183,119));txt(1372,701,'МАСЛО',28,b=True);txt(1372,746,'ТЕХНИЧЕСКОЕ',19)
rect((1728,672,320,140),(189,170,121));txt(1742,700,'ГАЛЕТЫ',33,b=True);txt(1744,746,'ДЕЖУРНЫЕ',19)
out.parent.mkdir(parents=True,exist_ok=True);im.save(out,optimize=True)
