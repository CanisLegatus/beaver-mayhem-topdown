"""Adapt the approved 1024x1536 portrait sheet to transparent mobile equip art.
Authored contour paths in 512x768 sheet space. No generated substitutes or opaque cards.
Usage: python tools/avatar_kit/relic_art.py <sheet.png> <repo>
"""
import sys
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter,ImageOps
from scipy import ndimage as ndi
import numpy as np
im=Image.open(sys.argv[1]).convert("RGB")
root=Path(sys.argv[2])
items={
'willow':([(275,88),(289,65),(275,57),(291,43),(303,35),(309,15),(325,22),(344,6),(376,11),(390,20),(403,9),(414,30),(432,18),(450,16),(435,34),(448,49),(428,44),(407,56),(401,73),(382,74),(362,79),(345,92),(336,86),(341,67),(372,55),(387,46),(389,35),(378,27),(359,25),(326,34),(304,53),(296,76),(300,90),(311,106),(330,113),(357,108),(379,96),(399,91),(410,98),(438,89),(465,82),(485,85),(500,95),(502,113),(490,129),(473,136),(447,136),(420,122),(401,110),(380,112),(360,122),(329,129),(326,137),(307,129),(290,119),(284,102)],(408,106),180,111),
'shift':([(13,252),(35,192),(43,159),(51,148),(70,153),(102,162),(97,172),(121,181),(144,189),(166,200),(210,214),(240,228),(248,240),(243,256),(236,269),(223,271),(214,264),(204,243),(144,220),(144,251),(132,267),(113,257),(109,233),(98,217),(78,219),(66,234),(73,249),(98,257),(101,274),(74,281),(43,275)],(216,238),157,108),
'arc':([(85,294),(102,292),(107,308),(115,314),(128,302),(137,312),(149,303),(160,313),(164,294),(181,292),(184,306),(183,346),(175,362),(153,372),(145,390),(148,410),(149,421),(137,429),(126,427),(119,416),(125,399),(123,380),(115,371),(98,366),(87,353)],(136,401),-90,84),
'choir':([(62,587),(67,566),(63,553),(66,522),(75,508),(76,488),(81,483),(84,466),(89,456),(93,450),(96,469),(99,468),(99,451),(106,448),(109,464),(111,448),(118,449),(120,433),(135,438),(140,448),(149,451),(150,461),(157,465),(163,478),(172,477),(174,487),(179,487),(184,505),(191,502),(194,514),(197,538),(193,546),(199,584),(186,590),(145,590),(141,575),(127,570),(117,579),(106,581),(99,590)],(125,575),-90,83),
'widow':([(284,492),(297,466),(315,452),(337,441),(367,439),(383,431),(400,439),(421,446),(432,436),(436,456),(442,468),(441,496),(451,522),(455,531),(458,509),(462,535),(461,553),(473,574),(492,588),(420,587),(399,584),(378,588),(339,589),(365,568),(376,549),(379,527),(380,508),(375,495),(375,513),(368,496),(370,483),(360,469),(348,465),(345,477),(341,461),(327,465),(313,472)],(410,558),-90,102),
'can13':([(64,610),(85,604),(123,602),(146,596),(170,598),(184,602),(188,610),(181,620),(186,653),(183,681),(189,700),(188,727),(192,740),(182,752),(154,759),(101,757),(75,753),(69,744),(73,720),(67,694),(69,671),(66,644)],(123,720),0,59),
'furnace':([(271,630),(291,624),(322,622),(327,607),(339,597),(367,595),(382,604),(389,618),(412,623),(435,640),(447,629),(452,606),(472,599),(505,598),(495,614),(468,625),(467,635),(484,632),(503,644),(486,659),(500,655),(498,672),(480,683),(464,689),(457,699),(432,704),(435,730),(444,739),(435,751),(423,746),(420,738),(295,738),(285,752),(275,747),(277,734),(273,715)],(319,693),0,99)}
atlas=Image.new("RGBA",(512,256));rows=[]
for i,(key,(outline,grip,turn,n)) in enumerate(items.items()):
 poly=[(x*2,y*2) for x,y in outline]
 mask=Image.new('L',im.size);ImageDraw.Draw(mask).polygon(poly,fill=255)
 box=mask.getbbox();crop=im.crop(box);m=np.array(mask.crop(box),dtype=np.float32)/255
 rgb=np.array(crop,dtype=np.float32)
 # Flood contiguous neutral backdrop at contour; keep warm grains/cold glow inside.
 yy=np.arange(box[1],box[3])[:,None]
 bg_samples=np.array(im)[:,507,:].astype(float)
 # Per panel, nearby undecorated strip often closest in local hue. 
 bg=bg_samples[box[1]:box[3],None,:]
 dist=np.sqrt(np.sum((rgb-bg)**2,axis=2))
 neutral=(np.max(rgb,axis=2)-np.min(rgb,axis=2)<39)&(dist<38)
 if key in ['willow','widow','shift','arc','choir']:
  # Remove interior holes as well; protect intentional low-light dark materials.
  m[neutral & (np.mean(rgb,axis=2)>53)]=0
 m=ndi.gaussian_filter(m,.58)
 crop=crop.convert("RGBA");crop.putalpha(Image.fromarray((m*255).astype("uint8")))
 gx,gy=(grip[0]*2-box[0],grip[1]*2-box[1])
 # Rotate around grip, so all held pieces use same palm anchor and face right.
 side=2*max(crop.width,crop.height);plane=Image.new("RGBA",(side,side));middle=side//2
 plane.paste(crop,(middle-gx,middle-gy));plane=plane.rotate(turn,resample=Image.Resampling.BICUBIC)
 bound=plane.getbbox();piece=plane.crop(bound);k=n/max(piece.size)
 size=tuple(max(1,round(v*k)) for v in piece.size)
 piece=piece.resize(size,Image.Resampling.LANCZOS)
 x=128*(i%4)+3;y=128*(i//4)+3;atlas.paste(piece,(x,y))
 offset=(round(128-(middle-bound[0])*k),round(164-(middle-bound[1])*k))
 rows.append(' "%s":[Rect2i(%d,%d,%d,%d),Vector2i(%d,%d)],'%(key,x,y,*size,*offset))
(root/'assets/equipment').mkdir(exist_ok=True,parents=True)
(root/'scripts/equipment').mkdir(exist_ok=True,parents=True)
atlas.save(root/'assets/equipment/relics.png',optimize=True)
(root/'scripts/equipment/relic_regions.gd').write_text('extends RefCounted\nconst PARTS={\n'+'\n'.join(rows)+'\n}\n')

