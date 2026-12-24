"""Original kitchen models for Beaver Mayhem. Offline Blender master, centimetre-scale y-up.
Run: blender -b -t 2 -P kitchen_stock.py -- /absolute/output-glb-directory
The authoring meshes use color attributes and representative PBR finishes, not engine primitives.
"""
from pathlib import Path
from math import sin, cos, pi, tau, sqrt, atan2
import random, sys
import bpy
from mathutils import Vector

OUT=Path(sys.argv[sys.argv.index('--')+1]); OUT.mkdir(parents=True,exist_ok=True)
def srgb(a): return a/12.92 if a<.04045 else ((a+.055)/1.055)**2.4
def rgb(s): return tuple(srgb(float(bytes.fromhex(s)[i])/255.) for i in range(3))
def tint(s,f): return tuple(max(0,min(1,c*f)) for c in rgb(s))
def mix(a,b,x): return tuple(u+(v-u)*x for u,v in zip(a,b))
STYLE={'organic':(.69,0.),'baked_top':(.69,0.),'paper':(.76,0.),'glass':(.24,.02),'glaze':(.29,.025),'steel':(.34,.71),'bakelite':(.48,.02),'cork':(.86,0.)}
MATS={}
for name,(rough,metal) in STYLE.items():
 m=bpy.data.materials.new(name);m.use_nodes=True
 tr=m.node_tree; p=tr.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
 col=tr.nodes.new("ShaderNodeVertexColor");col.layer_name='Pigment'
 tr.links.new(col.outputs['Color'],p.inputs['Base Color'])
 MATS[name]=m

class Master:
 def __init__(self,id):
  self.id=id; self.v=[];self.f=[];self.style=[];self.smooth=[];self.col=[]
 def vertex(self,co,c,style,grain=0):
  self.v.append(co)
  if isinstance(c,str): c=rgb(c)
  self.col.append(tuple(max(0,min(1,j*(1.+grain))) for j in c)+(1.,))
  return len(self.v)-1
 def face(self,ids,style,sm=True):
  self.f.append(tuple(ids));self.style.append(style);self.smooth.append(sm)
 def section(self,rows,style='organic',caps=True,loop=True,smooth=True):
  indices=[]
  for row in rows:
   indices.append([self.vertex(pos,c,style,g) for pos,c,g in row])
  width=len(rows[0]); n=width if loop else width-1
  for i in range(len(rows)-1):
   for j in range(n):
    k=(j+1)%width
    self.face((indices[i][j],indices[i+1][j],indices[i+1][k],indices[i][k]),style(i) if callable(style) else style,smooth)
  if caps and loop:
   self.face(indices[0],style(0) if callable(style) else style,False);self.face(reversed(indices[-1]),style(len(rows)-1) if callable(style) else style,False)
  return indices
 def revolve(self,profile,color,style='organic',n=32,center=(0,0,0),wobble=0,xz=(1.,1.),field=None,caps=True,axis='y'):
  rows=[]
  for i,(h,r) in enumerate(profile):
   row=[]
   for j in range(n):
    a=j*tau/n
    flare=1.+wobble*(.38*sin(3*a+.4*h)+.31*cos(5*a+11*h)+.23*sin(2*a-10*h))
    x,z=r*flare*cos(a)*xz[0],r*flare*sin(a)*xz[1]
    co=(x,h,z)
    if axis=='x':co=(h,x,-z)
    c,g=field(i,a) if field else (color,.025*sin(9*a+3*i)*cos(3*a-i))
    row.append((tuple(u+v for u,v in zip(co,center)),c,g))
   rows.append(row)
  self.section(rows,style,caps)
 def poly(self,levels,color,style='paper',crown=0.,n=4):
  rows=[]
  for i,(y,w,d,r,shift) in enumerate(levels):
   row=[];r=min(r,w*.49,d*.49)
   for q,(x,z) in enumerate([(w/2-r,d/2-r),(-w/2+r,d/2-r),(-w/2+r,-d/2+r),(w/2-r,-d/2+r)]):
    for j in range(n+1):
     a=(q+j/n)*pi/2; idx=q*(n+1)+j
     xx=x+r*cos(a);zz=z+r*sin(a)
     wave=sin(idx*1.78+i*1.7)
     row.append(((xx+shift+crown*wave*cos(a),y+crown*.27*wave,zz+crown*.6*wave*sin(a)),color,.045*sin(i*.88)*sin(idx*.32)+.03*cos(idx*2.9)))
   rows.append(row)
  self.section(rows,style)
 def tube(self,points,color,style='organic',n=8):
  rows=[]
  for i,(x,y,z,r) in enumerate(points):
   p=Vector((x,y,z)); prev=Vector(points[max(0,i-1)][:3]);after=Vector(points[min(len(points)-1,i+1)][:3]);t=(after-prev).normalized()
   ref=Vector((0,0,1)) if abs(t.z)<.87 else Vector((1,0,0))
   s=t.cross(ref).normalized();b=t.cross(s).normalized()
   rows.append([(tuple(p+r*(s*cos(j*tau/n)+b*sin(j*tau/n))),color,.035*cos(j*3*tau/n+i)) for j in range(n)])
  # s,b,t form a right-handed local frame, opposite the y-up ring convention.
  self.section([row[::-1] for row in rows],style)
 def lap(self,outline,y,color,style='paper',depth=.001):
  self.section([[( (x,z,h),color,0.) for x,h in outline] for z in [y,y+depth]],style)
 def panel(self,x,y,z,w,h,color,style='paper'):
  # Printed planar inset with beveled corners; xy grid extruded towards the viewer.
  r=min(w,h)*.085
  outline=[(-w/2+r,-h/2),(w/2-r,-h/2),(w/2,-h/2+r),(w/2,h/2-r),(w/2-r,h/2),(-w/2+r,h/2),(-w/2,h/2-r),(-w/2,-h/2+r)]
  vs=[self.vertex((x+a,y+b,z),color,style,.024*sin(j)) for j,(a,b) in enumerate(outline)]
  self.face(vs,style,False)
 def build(self):
  me=bpy.data.meshes.new(self.id)
  me.from_pydata([(x,-z,y) for x,y,z in self.v],[],self.f)
  me.update(calc_edges=True);me.validate()
  uses=list(dict.fromkeys(self.style)); ind={v:i for i,v in enumerate(uses)}
  for n in uses:me.materials.append(MATS[n])
  for i,p in enumerate(me.polygons):
   p.material_index=ind[self.style[i]]
   p.use_smooth=self.smooth[i]
  color=me.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
  for i,c in enumerate(self.col):color.data[i].color=c
  ob=bpy.data.objects.new(self.id,me);bpy.context.collection.objects.link(ob)
  print('MASTER',self.id,len(self.v),sum(len(f)-2 for f in self.f),len(uses))
  return ob

def ceramic(o,k):
 # Physical thick closed section: raised foot ring, a broad living cavity, and fired rim.
 r,h,body,band,pin={'bowl':(.135,.112,'709987','35584e',.012),'small_bowl':(.087,.10,'c48765','93523f',.009),'large_bowl':(.157,.14,'5e8a7c','38534d',.014),'soup_bowl':(.116,.095,'dcb783','a5634c',.011),'plate':(.142,.033,'e7dbb2','397266',.009)}[k]
 y=-h/2;flat=k=='plate'
 curve=[(y+.009,.012),(y+.009,r*.47),(y+.003,r*.49),(y,r*.50),(y,r*.60 if flat else r*.59),(y+.004,r*.63),(y+h*.19,r*(.75 if flat else .64)),(y+h*.37,r*(.86 if flat else .76)),(y+h*.63,r*(.93 if flat else .89)),(y+h*.84,r*.98),(y+h*.95,r),(y+h,r*.990),(y+h,r*.965),(y+h*.94,r*.951),(y+h*.75,r*.932),(y+h*.57,r*(.91 if flat else .853)),(y+h*.39,r*(.855 if flat else .733)),(y+h*.22,r*.65),(y+h*.17,.018)]
 def enamel(i,a):
  color=band if i in (9,10,11,12) else body
  if i in [3,4]: color='c7ae8f'
  tint_=tint(color,1.0+(.08 if i>=13 else -.04))
  return tint_,.035*cos(7*a+.58*i)+.037*sin(23*a+2*i)+.028*sin(3*a)
 o.revolve(curve,body,'glaze',48,wobble=.017,field=enamel)
 if k!='small_bowl':
  for j in range(16):
   A=j*tau/16.; v=[]
   for u in range(9):
    t=u/8.;a=A+(t-.5)*.11;rad=r*(.941-.024*sin(pi*t));yy=y+h*(.73-.154*sin(pi*t))
    v.append((rad*cos(a),yy,rad*sin(a),.0014))
   o.tube(v,band,'glaze',5)
def lid(o):
 o.revolve([(-.0125,.116),(-.0125,.136),(-.009,.143),(-.005,.144),(.000,.142),(.003,.128),(.011,.108),(.019,.083),(.024,.043),(.023,.016),(.011,.014),(.003,.067),(-.005,.104),(-.0125,.116)],'a6ada8','steel',44,wobble=.014,field=lambda i,a:('587775' if i in range(5,9) else 'b2bbb3',.044*cos(11*a+i)))
 o.revolve([(.021,.017),(.03,.022),(.031,.017),(.044,.014),(.053,.028),(.059,.025),(.061,.020)],'50372d','bakelite',24,field=lambda i,a:('5c3a2a' if i>=4 else 'a7a5a0',.10*cos(8*a)))
 for j in range(3):
  a=.7+j*.112;o.revolve([(.020,.002),(.022,.0028),(.023,.002)],'322d2c','steel',8,center=(.067*cos(a),0,.067*sin(a)))
def egg(o):
 for i,offset in enumerate([(-.06,.002,-.01),(.008,-.002,.007),(.07,0,-.013)]):
  shape=[]
  for j in range(18):
   p=j*pi/17;h=-.037*cos(p);r=max(.0006,.026*sin(p)*(1.08-.19*h/.037))
   shape.append((h,r))
  o.revolve(shape,'ded1ad','organic',24,center=offset,wobble=.028,field=lambda k,a: (['e6d9bb','b78f69','d4b895'][i],.10*max(0,sin(17*a+29*k))**9-.105*max(0,cos(14*a-9*k))**12))
def potato(o):
 profile=[(-.038,.0066),(-.037,.018),(-.032,.029),(-.023,.036),(-.012,.042),(0,.045),(.013,.041),(.025,.034),(.033,.023),(.037,.009),(.036,.004)]
 rng=random.Random(44);eyes=[(1,8),(3,16),(5,6),(6,25),(8,31),(6,10),(4,2)];n=36
 rows=[]
 for t,(y,r) in enumerate(profile):
  row=[]
  for j in range(n):
   a=tau*j/n;rr=r*(1+.10*cos(3*a+t*.43)+.055*sin(5*a-.7*t))-.0036*any(s==t and k==j for s,k in eyes)
   color='554028' if (t,j) in eyes else 'af8a4c'
   row.append((((rr*cos(a))-.006*sin(t*.4),y+.002*cos(a+5*t),rr*sin(a)*.79),color,.21*rng.uniform(-1,1)))
  rows.append(row)
 o.section(rows)
def onion(o):
 rows=[(-.037,.009),(-.036,.019),(-.029,.025),(-.017,.036),(-.005,.041),(.011,.037),(.023,.028),(.032,.016),(.039,.008),(.044,.005)]
 o.revolve(rows,'bb8352','organic',40,wobble=.11,xz=(.95,1.),field=lambda i,a: ('dab47e' if sin(a*10+i*.18)>.55 else 'b7824e',.13*sin(a*22.+i*.25)+.06*cos(a*7)))
 for j in range(7):
  a=tau*j/7;o.tube([(0,-.030,0,.0017),(.012*cos(a),-.036,.012*sin(a),.0013),(.019*cos(a+.2),-.031,.021*sin(a+.2),.0004)],'bd9a79','organic',5)
 for j in range(5):
  a=tau*j/5.;o.tube([(.006*cos(a),.034,.006*sin(a),.0025),(.011*cos(a+.5),.041+.002*cos(a),.009*sin(a+.5),.0018),(.009*cos(a+.5),.048+.004*sin(a),.010*sin(a+.3),.0004)],'906b3e','organic',6)
def carrot(o):
 rows=[]
 for i in range(27):
  t=i/26
  r=.030*(1.-t)**.86*(1.+.037*sin(t*92)+.017*cos(t*156))+.0015
  rows.append((-.084+t*.179,r))
 o.revolve(rows,'dc7424','organic',22,xz=(.94,.97),wobble=.13,axis='x',field=lambda i,a:('d56e21',.06*cos(8*a+i*.2)+.055*cos(i*2.4)+.05*sin(i*7.+a)))
 for j,a in enumerate((0,.9,2.4,4.7,5.4)):
  x=-.078
  o.tube([(x,.005,.009*cos(a),.0025),(-.090,.023*cos(a*.5),.025*cos(a),.002),(-.114,.033*cos(a*.5),.035*cos(a+.2),.0007)],'718544','organic',6)
def chicken(o):
 # Split breast lobes, one tapered fillet with muscle seam and marbling along the grain.
 for it,(shift,width,height,depth) in enumerate([(-.042,.065,.044,.071),(.035,.062,.032,.056)]):
  rows=[]
  for j in range(19):
   p=j*pi/18; y=-height*.70*cos(p)+.003*it
   row=[]
   for k in range(28):
    a=tau*k/28
    r=max(.008,sin(p))*(1.+.18*cos(2*a)+.08*sin(4*a+p))
    shade='f0cbb2' if sin(6*a+.37*j)**4>.73 else 'd9917e'
    row.append(((shift+width*r*cos(a),y+.006*sin(a+.4)*r,depth*r*sin(a)),shade,.08*cos(4*a+2*p)+.04*sin(68*a+p)))
   rows.append(row)
  o.section(rows)
def leaf(o,start,angle,length,width,color,wave=0.):
 x,y,z=start; rows=[]
 for i in range(11):
  t=i/10; w=width*(.03+.97*sin(pi*t)**.88)*(1.+.075*sin(i*3.2))
  for_side=[]
  for j,u in enumerate([-1.,-.64,0.,.64,1.]):
   b=u*w; local=.003*(1-u*u)*sin(pi*t)+wave*sin(pi*t)*(1.+.25*u)+.003*sin(5*t+u)*abs(u)**3
   co=(x+t*length*cos(angle)-b*sin(angle),y+local,z+t*length*sin(angle)+b*cos(angle))
   for_side.append((co,'a3a774' if j==2 else color,.12*cos(i*.66+u*7.0)))
  rows.append(for_side)
 ids=o.section(rows,'organic',False,False)
 # Both sides of the leaf read without relying on an unlit two-sided shader.
 o.section([list(reversed(row)) for row in rows],'organic',False,False)
def greens(o,k):
 bay=k=='bay';rng=random.Random(11 if bay else 19)
 for i in range(5 if bay else 11):
  a=(i*.70 if bay else i*2.399);w=.013 if bay else .011
  l=(.062 if bay else .041)+.014*rng.random()
  x=-.018+i*.009 if bay else .007*cos(a);z=(-.016+i*.005 if bay else .01*sin(a))
  leaf(o,(x,-.011+.0025*i,z),a,l,w,['597144','7d8855','4b713c'][i%3],.005+.001*(i%3))
  o.tube([(x-.018*cos(a),-.014,z-.018*sin(a),.0015),(x,-.010+.0025*i,z,w*.08),(x+.018*cos(a),-.008+.0025*i,z+.018*sin(a),.00065)],'6b793f','organic',5)

def bottle(o,k):
 data={'water':('73b4c6','4d8195','e5ede0','457e97'), 'oil':('b88033','bb9a5d','e5cc98','97652e'), 'soap':('6f907d','283f43','e1d7b4','50725d'), 'pepper':('4b4439','9e7756','dbc7a6','876444'), 'salt':('d7d2c3','689299','e1ebe0','538591')}
 body,cap,label,ink=data[k]
 y=-.086; h=.138 if k in ['oil','soap','water'] else .123
 if k=='water':
  pf=[(y,.025),(y,.037),(y+.007,.041),(y+.024,.042),(y+.028,.039),(y+.033,.042),(y+.039,.039),(y+.044,.041),(y+.075,.041),(y+.081,.042),(y+.085,.038),(y+.089,.042),(y+.096,.041),(y+.110,.037),(y+.121,.028),(y+.128,.016),(y+.146,.014)]
  o.revolve(pf,body,'glass',34,field=lambda i,a:(('437b8b' if i in [0,1,4,6,10] else body),.08*sin(4*a+.2*i)+.04*cos(9*a+i)))
  o.revolve([(y+.047,.0417),(y+.050,.043),(y+.073,.043),(y+.076,.0417)],label,'paper',34,caps=False)
  z=.043
 else:
  w=.081;depth=.073 if k!='soap' else .066
  o.poly([(y,w*.83,depth*.84,.014,0),(y+.005,w,depth,.016,0),(y+.011,w*1.03,depth,.018,0),(y+h*.71,w,depth,.015,-.001),(y+h*.89,w*.81,depth*.83,.015,-.001),(y+h,w*.47,depth*.49,.017,0)],body,'glass' if k in ['oil','soap'] else 'glaze')
  z=depth*.50+.001
  o.panel(0,-.024,z,.050,.056,label)
  o.panel(0,-.049,z+.00015,.050,.008,ink)
  o.panel(0,.001,z+.00015,.050,.006,ink)
 if k=='soap':
  o.revolve([(y+h,.018),(y+h+.006,.021),(y+h+.020,.019),(y+h+.027,.014),(y+h+.044,.010)],cap,'bakelite',20)
  o.tube([(0,.087,0,.012),(0,.092,.012,.011),(0,.092,.027,.009),(.001,.087,.042,.0065)],cap,'bakelite',10)
 else:
  cy=y+(h+.002 if k!='water' else .143)
  r=.0173 if k in ['water','oil'] else .028
  p=[(cy,r*.89),(cy+.002,r),(cy+.015,r),(cy+.018,r*.86),(cy+.018,.002)]
  o.revolve(p,cap,'bakelite',36,field=lambda i,a:(cap,.15*sin(18*a) if i in [1,2] else .03*cos(7*a)))
  if k in ['pepper','salt']:
   for j in range(7):
    a=j*tau/7;o.revolve([(cy+.0182,.0014),(cy+.019,.0017),(cy+.019,.0001)],'302b26','bakelite',8,center=(.014*cos(a),0,.014*sin(a)))
 if k=='water':
  o.panel(0,-.025,z+.0005,.048,.025,label)
  o.panel(0,-.036,z+.0007,.048,.004,ink)
  o.panel(0,-.013,z+.0007,.048,.004,ink)
def packet(o,k):
 data={'milk':(.095,.155,.081,'e0decb','457c62','f1e7c7'), 'flour':(.105,.156,.085,'b9a17c','7f4e3c','ead8ad'),'sugar':(.105,.157,.081,'d0b9a1','9c4b50','eddbc7'),'noodles':(.115,.160,.073,'a17b4c','926441','e9d8a7')}
 w,h,d,bag,ink,paper=data[k]
 if k=='milk':
  o.poly([(-.087,w*.97,d*.96,.004,0),(-.080,w,d,.003,0),(.026,w,d,.003,0),(.055,w*.994,d,.003,0),(.072,w*.997,.018,.002,0),(.079,w,.013,.002,0),(.085,w*.995,.013,.002,0)],bag,'paper')
  o.revolve([(.069,.014),(.076,.015),(.088,.015),(.091,.012)],'d9e3ca','bakelite',24,center=(.024,0,.012),field=lambda i,a:('dce2c9',.13*cos(12*a) if i==1 or i==2 else 0.))
 else:
  o.poly([(-.087,w*.85,d*.79,.008,0),(-.082,w*.96,d*.96,.011,0),(-.054,w*1.04,d,.014,-.001),(-.010,w*1.01,d*1.04,.013,.001),(.044,w*.97,d*.91,.013,.002),(.064,w*.90,d*.68,.011,.003),(.079,w*.915,.032,.006,.003),(.087,w*.98,.018,.003,.001),(.090,w*.98,.015,.003,.001)],bag,'paper',crown=.0032)
  o.poly([(.080,w*.912,.023,.004,.002),(.085,w*.967,.020,.004,.001),(.090,w*.975,.017,.003,.001)],ink,'paper',crown=.0012)
 z=d*.52+.002
 o.panel(0,-.010,z,w*.80,.101,paper)
 o.panel(0,.033,z+.00025,w*.80,.014,ink)
 o.panel(0,-.052,z+.00025,w*.80,.013,ink)
 for s in (-1,1):o.panel(s*w*.34,-.012,z+.00025,.002,.075,ink)
 if k=='noodles':
  for j in range(12):
   x=-.030+j*.0055
   o.tube([(x,-.045,z+.0015,.0021),(x+.002,-.038,z+.002,.00165),(x+.0009,-.030,z+.0018,.0012)],'d8b478','paper',5)
def butter(o):
 o.poly([(-.021,.12,.064,.012,0),(-.016,.134,.069,.009,0),(.013,.134,.067,.012,0),(.018,.127,.064,.013,0)],'e5ba62','organic',crown=.0017)
 o.poly([(-.022,.135,.071,.008,0),(-.016,.139,.074,.01,0),(.004,.139,.073,.01,0),(.006,.137,.070,.012,0)],'e7dbc1','paper',crown=.0013)
 o.panel(0,-.003,.039,.106,.008,'ac8954')
def sponge(o):
 o.poly([(-.021,.128,.057,.011,0),(-.017,.139,.065,.013,0),(-.011,.141,.066,.013,0),(-.009,.139,.065,.013,0)],'566c4c','cork',crown=.0013)
 o.poly([(-.010,.136,.064,.011,0),(-.005,.142,.069,.014,0),(.011,.141,.067,.015,0),(.021,.137,.061,.014,0),(.024,.128,.055,.013,0)],'d5ab59','cork',crown=.0025)
 # Staggered pores remain small matte color islands, no excessive transparency or particles.
 rng=random.Random(20)
 for i in range(38):
  x=(rng.random()-.5)*.112;z=(rng.random()-.5)*.043;r=.00035+.0013*rng.random()
  o.revolve([(.0245,.0001),(.0245,r),(.0247,r*.65)],'a58148','cork',6,center=(x,0,z),caps=False)
def knob(o):
 # The locator and invisible ray target stay unchanged; the actual cast shell has a marker.
 p=[(-.023,.036),(-.015,.042),(.000,.043),(.013,.038),(.018,.034),(.025,.030),(.026,.016)]
 # y-up stock revolve then move front toward +z.
 o.revolve(p,'383833','bakelite',36,field=lambda i,a:('6a665b' if abs(cos(a-.6)-1.)<.08 and i>1 else '373630',.10*cos(18*a)))
 def turn(v):x,y,z=v;return(x,z,y)
 o.v=[turn(v) for v in o.v]
 o.f=[f[::-1] for f in o.f]

def pancake(o):
 # Normalized to unit radius, unit height; irregular edge, real blister embossing and micrograin.
 profile=[(-.5,.008),(-.5,.80),(-.46,.92),(-.27,.985),(.11,1.),(.35,.967),(.43,.91),(.47,.80),(.485,.58),(.475,.23),(.48,.009)]
 o.revolve(profile,'ffffff',lambda i:'organic' if i<4 else 'baked_top',40,wobble=.085,field=lambda i,a:('d4c098' if i<4 else 'efe7ce',.19*sin(6*a+i*1.3)*sin(3*a-i*1.1)+.09*cos(11*a+i)+.09*sin(23*a-i*4)))
def liquid(o):
 o.revolve([(-.002,.01),(-.002,.924),(-.0014,.980),(.000,.995),(.0018,1.),(.0011,.975),(.0007,.941),(.00056,.820),(.00051,.499),(.00055,.009)],'ffffff','glass',36)
def cut(o,k):
 # Authored visible cooking-piece geometry normalized to each simulation portion.
 if k=='vermicelli':
  for j in range(3):
   a=j*1.8
   o.tube([(-.55+i*.22,.15*sin(i*.87+a)+j*.17-.2,.27*sin(i*.59+a),.06-i*.002) for i in range(6)],'cfaf75','organic',8)
  return
 if k in ['greens','bay']:
  for angle in [0,1.6,3.8]: leaf(o,(-.11,-.04,.06),angle,.46,.19,'64844d' if k=='greens' else '82955e',.13)
  return
 pal={'chicken':('c7977e','e6c6aa'), 'potato':('a18550','e6c890'),'carrot':('d16c29','f2a154'),'onion':('bfa17e','e3ccb1')}
 skin,meat=pal[k]
 if k=='carrot':
  o.revolve([(-.41,.33),(-.39,.42),(-.32,.48),(.27,.53),(.38,.47),(.39,.17)],meat,'organic',20,wobble=.065,field=lambda i,a:(skin if i in [2,3] else meat,.086*sin(9*a+i)))
 elif k=='chicken':
  o.revolve([(-.40,.17),(-.36,.40),(-.14,.50),(.14,.55),(.39,.41),(.42,.12)],meat,'organic',22,wobble=.22,xz=(1.,.72),field=lambda i,a:(skin if cos(a*3+i*.2)>.70 else meat,.095*sin(4*a+i)))
 elif k=='onion':
  n=24
  o.revolve([(-.37,.19),(-.34,.40),(-.14,.55),(.12,.56),(.34,.49),(.41,.36)],meat,'organic',n,wobble=.18,xz=(1.,.72),field=lambda i,a:(skin if i==1 else meat,.09*sin(a*10+i)))
 else:
  o.poly([(-.45,.78,.62,.14,-.041),(-.30,1.02,.86,.14,-.023),(.26,.86,.75,.19,.035),(.42,.71,.62,.16,.031)],meat,'organic',crown=.035)
  # Contrasting narrow cooked skin seam, not a featureless cube.
  o.panel(.04,-.11,.418,.56,.24,skin,'organic')
groups=[
 ('vessels',{k:lambda o,k=k:ceramic(o,k) for k in ['bowl','small_bowl','large_bowl','soup_bowl','plate']}|{'lid':lid,'knob':knob}),
 ('produce',{'egg':egg,'potato':potato,'onion':onion,'carrot':carrot,'chicken':chicken,'bay':lambda o:greens(o,'bay'),'greens':lambda o:greens(o,'greens')}),
 ('packages',{k:lambda o,k=k:bottle(o,k) for k in ['oil','water','soap','pepper','salt']}|{k:lambda o,k=k:packet(o,k) for k in ['milk','flour','sugar','noodles']}|{'butter':butter,'sponge':sponge}),
 ('cooked',{'pancake':pancake,'liquid':liquid}|{f'cut_{k}':lambda o,k=k:cut(o,k) for k in ['chicken','potato','carrot','onion','vermicelli','bay','greens']})]
for group,models in groups:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for id,fn in models.items():
  m=Master(id);fn(m);m.build()
 bpy.ops.export_scene.gltf(filepath=str(OUT/(group+'.glb')),export_format='GLB',export_normals=True,export_vertex_color='MATERIAL',export_materials='EXPORT',export_animations=False,export_all_influences=False)
