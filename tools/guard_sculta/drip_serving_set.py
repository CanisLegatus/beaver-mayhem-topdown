"""Smooth world-scale serving set: spun enamel, glaze, rolled hems and formed grips."""
import math as m
import json
from pathlib import Path
import struct
from collections import defaultdict

TAU=m.tau
OUT=Path(__file__).resolve().parents[2]/"assets/jobs/guard"
C={
 "Warm enamel":((.72,.68,.54),.12,.31),"Satin steel":((.46,.45,.39),.72,.33),
 "Charcoal Bakelite":((.095,.079,.065),0,.40),"Rubber":((.039,.030,.024),0,.91),
 "Cherry switch":((.60,.085,.043),0,.29), "Coffee glaze":((.76,.66,.48),0,.24),
 "Celadon glaze":((.23,.37,.31),0,.26),"Bare foot":((.55,.40,.25),0,.80),
 "Inner ceramic":((.78,.70,.54),0,.25),"Etched ink":((.11,.087,.067),0,.57),
}

def normalized(v):
 d=m.sqrt(sum(x*x for x in v)) or 1
 return tuple(x/d for x in v)

class Object:
 def __init__(self):self.materials=defaultdict(list)
 def quad(self,mat,a,b,c,d):
  self.materials[mat].extend((a,b,c,a,c,d))
 def tube(self,mat,rows,segments=32):
  prev=None
  for x,y,z,rx,rz,a in rows:
   vs=[]
   for i in range(segments):
    p=TAU*i/segments
    cx,sx=m.cos(p),m.sin(p)
    tx,ty=m.cos(a),m.sin(a)
    vs.append(((x+rx*cx*tx,y+rx*cx*ty,z+rz*sx),normalized((cx*tx/rx,cx*ty/rx,sx/rz))))
   if prev:
    for i in range(segments):
     k=(i+1)%segments;self.quad(mat,prev[i],vs[i],vs[k],prev[k])
   prev=vs
 def lathe(self,rows,n=64):
  prev=None
  for j,(r,y,mat) in enumerate(rows):
   r0,y0,_=rows[max(0,j-1)];r1,y1,_=rows[min(len(rows)-1,j+1)]
   dy,dr=y1-y0,r1-r0
   current=[]
   for i in range(n):
    a=TAU*i/n
    current.append(((r*m.cos(a),y,r*m.sin(a)),normalized((dy*m.cos(a),-dr,dy*m.sin(a)))))
   if prev:
    for i in range(n):
     k=(i+1)%n;self.quad(mat,prev[i],current[i],current[k],prev[k])
   prev=current
 def handle(self,mat,control,rx,rz,sections=24):
  rows=[]
  for i in range(sections+1):
   t=i/sections
   x,y,z=[(1-t)**3*control[0][j]+3*(1-t)**2*t*control[1][j]+3*(1-t)*t*t*control[2][j]+t**3*control[3][j] for j in range(3)]
   dx,dy=[3*((1-t)**2*(control[1][j]-control[0][j])+2*(1-t)*t*(control[2][j]-control[1][j])+t*t*(control[3][j]-control[2][j])) for j in range(2)]
   a=m.atan2(dy,dx)-m.pi/2
   fullness=.80+.20*m.sin(t*m.pi)
   rows.append((x,y,z,rx*fullness,rz*fullness,a))
  self.tube(mat,rows,24)
 def plaque(self,material,x,y,z,width,height,radius):
  pts=[];depth=.0010
  for q,(cx,cy) in enumerate(((x+width/2-radius,y+height/2-radius),(x-width/2+radius,y+height/2-radius),(x-width/2+radius,y-height/2+radius),(x+width/2-radius,y-height/2+radius))):
   for j in range(5):
    a=m.pi/2*(q+j/4)
    pts.append((cx+radius*m.cos(a),cy+radius*m.sin(a),z))
  n=(0.,0.,1.);ctr=((x,y,z),n)
  for i,a in enumerate(pts):
   b=pts[(i+1)%len(pts)]
   self.materials[material].extend((ctr,(a,n),(b,n)))
   self.quad(material,(a,n),((a[0],a[1],z-depth),n),((b[0],b[1],z-depth),n),(b,n))
 def curve_plaque(self,material,angle,y,width,height,bevel,depth,body_radius):
  """A molded switch/bezel or stamp fitted to the shell's changing radius.
  Face vertices conform to the enamel rather than floating in a tangent plane."""
  points=[]
  for q,(cx,cy) in enumerate(((width/2-bevel,height/2-bevel),
      (-width/2+bevel,height/2-bevel),(-width/2+bevel,-height/2+bevel),
      (width/2-bevel,-height/2+bevel))):
   for j in range(7):
    phase=m.pi*.5*(q+j/6)
    points.append((cx+bevel*m.cos(phase),cy+bevel*m.sin(phase)))
  def vertex(point,offset):
   u,v=point;yy=y+v;rr=body_radius(yy)
   a=angle+u/rr
   n=(m.cos(a),0,m.sin(a))
   return ((n[0]*(rr+offset),yy,n[2]*(rr+offset)),n)
  centre=vertex((0.,0.),depth)
  for i,point in enumerate(points):
   other=points[(i+1)%len(points)]
   a,b=vertex(point,depth),vertex(other,depth)
   self.materials[material].extend((centre,b,a))
   self.quad(material,a,b,vertex(other,-.0012),vertex(point,-.0012))
 def export(self,name):
  doc={'asset':{'version':'2.0','generator':'Guard Sculta / smooth serving set'},'scene':0,'scenes':[{'nodes':[0]}],
       'nodes':[{'mesh':0,'name':name}],'meshes':[{'primitives':[]}],
       'accessors':[],'materials':[],'bufferViews':[]}
  payload=bytearray()
  def pack(rows,bounds):
   offset=len(payload)
   for r in rows:payload.extend(struct.pack('<fff',*r))
   view=len(doc['bufferViews']);idx=len(doc['accessors'])
   doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(payload)-offset,'target':34962})
   rec={'bufferView':view,'componentType':5126,'count':len(rows),'type':'VEC3'}
   if bounds:
    rec.update(min=[min(x[i] for x in rows) for i in range(3)],max=[max(x[i] for x in rows) for i in range(3)])
   doc['accessors'].append(rec);return idx
  for name_mat,verts in self.materials.items():
   color,metal,rough=C[name_mat]
   mat=len(doc['materials'])
   doc['materials'].append({'name':name_mat,'pbrMetallicRoughness':
                            {'baseColorFactor':[*color,1],'metallicFactor':metal,'roughnessFactor':rough}})
   positions=[];normals=[];ids=[];seen={}
   for vert in verts:
    if vert not in seen:
     seen[vert]=len(positions);positions.append(vert[0]);normals.append(vert[1])
    ids.append(seen[vert])
   model_loc=pack(positions,True);model_nrm=pack(normals,False)
   offset=len(payload)
   payload.extend(struct.pack('<'+'H'*len(ids),*ids))
   ib=len(doc['bufferViews']);ia=len(doc['accessors'])
   doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(payload)-offset,'target':34963})
   doc['accessors'].append({'bufferView':ib,'componentType':5123,'count':len(ids),'type':'SCALAR'})
   payload.extend(b'\0'*((-len(payload))%4))
   doc['meshes'][0]['primitives'].append({'attributes':{'POSITION':model_loc,'NORMAL':model_nrm},'indices':ia,'material':mat})
  doc['buffers']=[{'byteLength':len(payload)}]
  j=json.dumps(doc,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
  (OUT/(name+'.glb')).write_bytes(struct.pack('<4sIIII',b'glTF',2,28+len(j)+len(payload),len(j),0x4e4f534a)+j+
                                struct.pack('<II',len(payload),0x004e4942)+payload)
  print(name,sum(len(x)//3 for x in self.materials.values()),'triangles')

cup=Object()
E="Coffee glaze";A="Celadon glaze";I="Inner ceramic";T="Bare foot"
cup.lathe([(0.,.002,T),(.024,.002,T),(.027,.001,T),(.031,.001,T),(.033,.003,T),
 (.034,.006,E),(.0348,.009,E),(.035,.011,A),(.0358,.014,A),(.0359,.017,E),
 (.0378,.028,E),(.0398,.045,E),(.0418,.060,E),(.0431,.071,E),(.0441,.076,A),
 (.0452,.079,A),(.0457,.0815,A),(.0453,.084,A),(.0441,.086,A),(.0421,.0868,I),
 (.0405,.0859,I),(.040,.083,I),(.0396,.076,I),(.0383,.063,I),(.0365,.048,I),(.0346,.033,I),
 (.0323,.022,I),(.029,.016,I),(.024,.012,I),(.015,.011,I),(0,.011,I)])
cup.handle(E,[(-.037,.069,0),(-.103,.080,0),(-.110,.015,0),(-.034,.025,0)],.0066,.0081)
cup.export("keeper-glazed-mug")

ket=Object()
E="Warm enamel";S="Satin steel";P="Charcoal Bakelite";R="Rubber"
ket.lathe([(0,.002,R),(.064,.002,R),(.074,.003,R),(.078,.005,R),(.079,.008,P),
 (.079,.012,P),(.078,.016,P),(.0755,.019,S),(.0754,.022,S),(.076,.024,E),
 (.078,.025,E),(.0787,.029,E),(.0775,.036,E),(.0748,.052,E),(.072,.070,E),
 (.0692,.093,E),(.0668,.116,E),(.066,.133,E),(.0665,.139,E),(.0671,.142,S),
 (.0683,.145,S),(.0681,.147,P),(.066,.151,P),(.064,.153,P),(.060,.154,P),
 (.055,.1538,P),(.048,.1518,P),(.031,.1511,P),(.022,.151,P),(.0212,.152,S),
 (.0192,.153,P),(.0188,.156,P),(.0175,.160,P),(.0155,.1635,P),(.011,.165,P),
 (0,.165,P)],72)
ket.handle(P,[(-.062,.137,0),(-.180,.176,0),(-.181,.037,0),(-.068,.046,0)],.0125,.0133,26)
ket.handle(R,[(-.092,.148,.004),(-.165,.135,.004),(-.164,.085,.004),(-.105,.075,.004)],.0035,.0068,22)
# Shape the spout as a joined rising, slightly flared oval tube with a rolled edge.
neck=[]
for i in range(19):
 t=i/18
 neck.append((.054+.077*t,.101+.042*t**.82,0.,.029*(1.-t)+.0095*t,.028*(1.-t)+.0145*t,m.radians(103+22*t)))
ket.tube(E,neck,32)
neck=[(.127,.140,0,.011,.0149,m.radians(125)),(.131,.143,0,.0104,.0149,m.radians(125)),
      (.132,.1437,0,.0092,.0139,m.radians(124)),(.1306,.1425,0,.0078,.0122,m.radians(124))]
ket.tube(S,neck,32)
ket.tube(P,[neck[-1],(.121,.138,0,.0077,.0117,m.radians(124)),(.111,.134,0,.0001,.0001,m.radians(120))],32)
# Die-pressed illuminated rocker and plate conformed to the exact body profile.
# The below-surface feet eliminate the tangent gap of the old planar plaque.
profile=[(.024,.076),(.025,.078),(.029,.0787),(.036,.0775),(.052,.0748),
         (.070,.072),(.093,.0692),(.116,.0668),(.133,.066)]
def body_radius(y):
 for (a,ra),(b,rb) in zip(profile,profile[1:]):
  if a<=y<=b:return ra+(rb-ra)*(y-a)/(b-a)
 return profile[0][1] if y<profile[0][0] else profile[-1][1]
theta=m.atan2(.045,-.067)
ket.curve_plaque(P,theta,.039,.022,.015,.003,.0019,body_radius)
ket.curve_plaque("Cherry switch",theta,.039,.016,.009,.0023,.0029,body_radius)
stamp=m.atan2(.077,.009)
ket.curve_plaque(S,stamp,.061,.040,.017,.0025,.0011,body_radius)
for i,w in enumerate((.019,.025,.014)):
 ket.curve_plaque("Etched ink",stamp,.065-.004*i,w,.0013,.0006,.0014,body_radius)
ket.export("keeper-enamel-kettle")
