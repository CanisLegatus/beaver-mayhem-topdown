"""Re-tone the existing authored guard timber while retaining original grain.
Usage: python build_board_wood.py path/to/keeper-furnishings-r11.glb
"""
import sys,json,struct,io,os
from PIL import Image,ImageStat
data=open(sys.argv[1],"rb").read()
length=struct.unpack_from("<I",data,12)[0]
gltf=json.loads(data[20:20+length]);binary=data[20+length+8:]
asset=next(i for i in gltf["images"] if i.get("name")=="wood")
view=gltf["bufferViews"][asset["bufferView"]]
source=Image.open(io.BytesIO(binary[view.get("byteOffset",0):view.get("byteOffset",0)+view["byteLength"]])).convert("RGB")
mean=ImageStat.Stat(source).mean
root=os.path.dirname(__file__)
for name,tone,mult in [("shogi",(192,153,93),.84),("dai",(103,65,37),.9),("xiangqi",(164,105,56),.88)]:
 pic=Image.new("RGB",source.size);pix=pic.load()
 for y in range(pic.height):
  for x in range(pic.width):
   p=source.getpixel((x,y))
   lum=(p[0]-mean[0])*.65+(p[1]-mean[1])*.26+(p[2]-mean[2])*.09
   pix[x,y]=tuple(max(0,min(255,round(t+lum*mult*k))) for t,k in zip(tone,(1,.82,.64)))
 if name=="xiangqi":
  # Ink directly on the timber albedo, never an opaque raised plaque.
  atlas=Image.open(os.path.join(root,"piece_print_atlas.jpg")).convert("L")
  cell=json.load(open(os.path.join(root,"piece_print_map.json")))["river"]
  tw,th=atlas.width//12,atlas.height//10
  tile=atlas.crop((cell%12*tw+3,cell//12*th+3,(cell%12+1)*tw-3,(cell//12+1)*th-3))
  mask=tile.point(lambda value:max(0,min(255,round((138-value)*3.2))))
  pic=pic.resize((1024,1024),Image.Resampling.LANCZOS)
  for n,center in [(0,.33),(1,.67)]:
   line=mask.crop((0,n*mask.height//2,mask.width,(n+1)*mask.height//2));box=line.getbbox()
   if box:line=line.crop(box)
   line=line.resize((round(pic.width*.16),round(pic.height*.055)),Image.Resampling.LANCZOS)
   pic.paste((45,17,5),(round(pic.width*center)-line.width//2,(pic.height-line.height)//2),line)
 pic.save(os.path.join(root,"board_wood_"+name+".jpg"),quality=89,optimize=True)
