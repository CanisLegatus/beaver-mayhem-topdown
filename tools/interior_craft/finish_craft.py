# Keep rolled steel, wireware and glazed lips smooth: the global near-LOD ratio
# produced serrated sink rims. Preserve measured outlines; batch/weld the other parts.
f.hull.PROTECT+=('pressed_sink_bowl','threaded_aerator','bent_swan_neck','folded_plate_cradle','rolled_burnished_rim','hammered_vessel','nesting_stoneware_bowl','ceramic_label','drain_lip','porcelain_loop','glazed_band','dresser_letter','shaped_back_spindle','slate_or_clamshell_stone','resting_bowl_lid','bench_upholstery_','bench_shell_')
from PIL import ImageDraw, ImageFont
lettering={'milk_label':('МОЛОКО','УТРЕННЕЕ'),'juice_label':('ГРУША','СОК ПРЯМОГО ОТЖИМА'),'tea':('ЧАЙ','ИВАН-ЧАЙ'),'wheat':('МУКА','ПШЕНИЧНАЯ'),'spice':('ПЕРЕЦ','ДУШИСТЫЙ'),'saltjar':('СОЛЬ','КАМЕННАЯ')}
for key,(title,caption) in lettering.items():
 im=Image.new('RGB',(256,160),'#dcc8a4');dr=ImageDraw.Draw(im);dr.rounded_rectangle((7,6,249,153),radius=15,outline='#6c5540',width=4);dr.rounded_rectangle((14,13,242,146),radius=12,outline='#987757',width=2)
 for txt,sz,yy in ((title,38,61),(caption,16,104)):
  font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',sz);dr.text((128,yy),txt,font=font,fill='#493d32',anchor='mm')
 dr.line((85,84,171,84),fill='#7c634d',width=2)
 buf=io.BytesIO();im.save(buf,'JPEG',quality=90);f.texcache[key]=buf.getvalue();k.styles[key]=k.styles['cream']
def refine_glb(key):
 path=O/(key+'.glb');j,data=f.hull.unpack(path.read_bytes());bb=bytearray(data)
 for p in j['meshes'][0]['primitives']:
  mat=j['materials'][p['material']];n=mat['name'];v=f.glbin(j,bb,p['attributes']['POSITION']);uv=f.glbin(j,bb,p['attributes']['TEXCOORD_0'])
  if n in lettering:
   uv[:,0]=(v[:,0]-np.min(v[:,0]))/max(.001,np.ptp(v[:,0]));uv[:,1]=1-(v[:,1]-np.min(v[:,1]))/max(.001,np.ptp(v[:,1]))
  else:uv[:]*=6.0 if n in ('walnut','honey','ebony') else 3.6
  m,r={'steel':(.74,.32),'brass':(.56,.39),'ochre':(.32,.43),'ivory':(.08,.38),'ink':(.08,.49),'leather':(.02,.66)}.get(n,(.025,.71))
  mat['pbrMetallicRoughness'].update(metallicFactor=m,roughnessFactor=r)
 j['asset']['generator']='Sculta / Beaver Mayhem / Interior Craft';path.write_bytes(f.hull.encode(j,bytes(bb)))
exec((Path(__file__).parent/'route_graphics.py').read_text())
