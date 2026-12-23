# Letterpress station artwork, rendered into texture before asset compilation (no runtime fonts).
for name,title,deck,ink,paper,accent in [
 ('beaver','РЕЧНОЙ ПОРТ','ПРОКАТ ЛОДОК  /  ПОЧТА ПЛОТИНЫ','#332c1a','#e8c175','#43614a'),
 ('redneck','ЛЕСНАЯ СМЕНА','ПРИЁМКА ЛЕСА  /  КАССА АРТЕЛИ','#f7ddb1','#8a3624','#e7ba6f'),
 ('spacex','ORBITAL TRANSIT','SPX   /   ПЕРЕСАДОЧНЫЙ ТЕРМИНАЛ','#d3fffb','#173849','#55c4bc'),
 ('outcast','ПУТЬ ТЕНЕЙ','КНИГА ИМЁН  /  НИЖНЯЯ ГАЛЕРЕЯ','#efe0b9','#462938','#caa66d'),
 ('neutral','ПЕРЕХОД','ЗАПАСНОЙ ВЫХОД  /  ПУТЕВОЙ ОБХОД','#302f25','#bda376','#754a36'),
 ('pool','БИЛЬЯРДНЫЙ КЛУБ','ОТКРЫТЫЙ КЛУБНЫЙ ТУРНИР','#f1d8a4','#304c46','#b7955f')]:
 key='plate_'+name;im=Image.new('RGB',(640,256),paper);d=ImageDraw.Draw(im)
 def font(sz):return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',sz)
 d.rounded_rectangle((7,7,633,249),radius=12,outline=accent,width=4);d.line((192,27,192,229),fill=accent,width=3)
 if name=='beaver':
  for n in range(3): d.polygon([(32+n*39,158),(55+n*39,69-n*10),(82+n*39,158)],fill=accent)
  for n in range(3): d.line([(27+v*5,180+12*n+5*sin(v*.52+n)) for v in range(29)],fill=ink,width=3)
 elif name=='redneck':
  for cx,cy,r in [(62,146,34),(124,146,33),(92,96,29)]:
   for q in [.34,.65,.95]:d.ellipse((cx-r*q,cy-r*q,cx+r*q,cy+r*q),outline=ink,width=3)
  d.line((28,198,162,200),fill=accent,width=6)
 elif name=='spacex':
  for a in range(3):d.arc((26+a*8,70-a*6,170-a*7,178+a*5),15,335,fill=accent,width=4)
  d.polygon([(66,170),(128,67),(116,123),(94,129)],fill=ink);d.ellipse((123,59,135,71),fill=ink)
 elif name=='outcast':
  for x,y,r in [(80,117,43),(119,117,43),(100,84,38)]:d.arc((x-r,y-r,x+r,y+r),165,375,fill=accent,width=5)
  for n in range(3):d.polygon([(90+20*n,103+20*n),(98+20*n,137+20*n),(90+20*n,159+20*n),(81+20*n,135+20*n)],fill=ink)
 elif name=='neutral':
  d.line((41,153,82,102,121,139,152,91),fill=ink,width=11);d.polygon([(108,89),(156,80),(150,126)],fill=ink)
  for n in range(16):d.line((11+n*40,225,20+n*40,221),fill=accent,width=2)
 else:
  for cx,cy,n in [(65,143,'3'),(109,143,'8'),(88,103,'1')]:
   d.ellipse((cx-22,cy-22,cx+22,cy+22),fill=accent,outline=ink,width=3);d.text((cx,cy),n,font=font(18),fill=paper,anchor='mm')
  d.line((36,201,156,58),fill=ink,width=4)
 d.text((211,69),title,fill=ink,font=font(33 if len(title)>13 else 41))
 d.text((213,135),deck,fill=ink,font=font(15));d.line((218,201,589,201),fill=accent,width=4)
 for t in range(6):d.ellipse((221+t*70,195,233+t*70,207),fill=paper,outline=ink,width=3)
 buf=io.BytesIO();im.save(buf,'JPEG',quality=90);f.texcache[key]=buf.getvalue();k.styles[key]=k.styles['cream'];lettering[key]=(title,deck)
