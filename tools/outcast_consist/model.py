"""Generate reproducible Sculta-Pipe sources. x = length, y = width, z = up; units metres."""
from pathlib import Path
import math,sys,subprocess
from itertools import count
from prow import author_prow
work=Path(sys.argv[1]);work.mkdir(exist_ok=True,parents=True)
cli=sys.argv[2:]
P={'pored_enamel':('887d69',.1,.66),'flamesheet':('c65d28',.0,.62),'bonefacade':('acaaa0',.07,.75),'browbone':('a9a59a',.08,.67),'pored_bone':('504c44',.07,.78),'tarnished':('9c6f4a',.76,.39),'foundry':('323541',.58,.44),'lignite':('2a2628',.22,.81),'long_enamel':('b7ad9a',.14,.58),'smouldering':('d9340a',.07,.70),'hot_lip':('ff9e26',.0,.55),'red_lip':('fc5216',.0,.58),'smoke':('9a816a',.0,.81),'battleflag':('562326',.02,.92),'charbone':('675842',.18,.72),'jawbone':('8a857a',.18,.74),'blacktooth':('a28b67',.08,.69),'sanguine':('442127',.06,.86),'iron':('38343a',.72,.42),'obsidian':('242735',.55,.29),'plum':('472e39',.24,.69),'gilt':('bc8b52',.57,.38),'patina':('7d685a',.63,.65),'bone':('cbb791',.05,.64),'tooth':('e1d3ac',.06,.53),'stone':('776c74',.13,.77),'slate':('4b4857',.23,.62),'tile':('564e58',.24,.58),'wine':('67333d',.02,.91),'wax':('d7ad79',.04,.55),'ember':('ff6630',.00,.44),'core':('ffdb84',0,.35),'glass':('ba9d91',.05,.18),'screen':('a77f68',0,.55),'abyss':('1b141d',.02,.9)}
rows=[]; idx=count()
def fmt(v):
 if isinstance(v,(list,tuple)):return ('[' if isinstance(v,list) else '(')+','.join(map(fmt,v))+(']' if isinstance(v,list) else ')')
 if isinstance(v,(float,int)):return ('%.5f'%v).rstrip('0').rstrip('.') if v else '0'
 return str(v)
def prim(tag,expr,mat):
 h,m,r=P[mat];c=tuple(int(h[i:i+2],16)/255 for i in [0,2,4]);rows.append(f'{tag}_{next(idx)} = {expr} | mat("{mat}", color={fmt(c)}, metallic={m}, roughness={r})')
def box(tag,p,s,m,bevel=0,rot=None):
 # Never generate hidden or decorative colliders: the host owns passenger clearance.
 e=f'box{fmt(s)}'
 if bevel:e+=f' | bevel(all,{bevel},segs=1)'
 if rot:e+=' | rot'+fmt(rot)
 prim(tag,e+' | move'+fmt(p),m)
def loft(tag,levels,m,rot=None,at=(0,0,0)):
 e='loft('+fmt(levels)+')';e+=(' | rot'+fmt(rot)) if rot else '';prim(tag,e+' | move'+fmt(at),m)
def profile(tag,p,front,back,m,holes=[],axis='front'):
 # frontal plane u=y,v=z, normal +x; side plane u=x,v=z, normal -y
 e='extrude2d('+fmt(p)+','+fmt(front)+','+fmt(back)+(',holes='+fmt(holes) if holes else '')+') | rot'+fmt((90,0,90) if axis=='front' else (90,0,0));prim(tag,e,m)
def stone(tag,profile2,depth,p,m):
 e='extrude2d('+fmt(profile2)+','+fmt(-depth*.5)+','+fmt(depth*.5)+') | rot(90,0,0) | move'+fmt(p);prim(tag,e,m)
def tube(tag,pts,r,m):
 prim(tag,'tube('+fmt(pts)+',r='+fmt(r)+')',m)
def beam(tag,a,b,w,m):
 d=[b[i]-a[i] for i in range(3)];l=math.sqrt(sum(v*v for v in d)); mid=tuple((a[i]+b[i])*.5 for i in range(3)); rx=math.degrees(math.acos(d[2]/l));rz=math.degrees(math.atan2(d[0],-d[1]));box(tag,mid,(w,w,l),m,0,(rx,0,rz))
def ell(tag,p,s,m,segs=12,rings=6):
 prim(tag,f'sphere(1,segs={segs},rings={rings}) | scale'+fmt(s)+' | move'+fmt(p),m)
def cyl(tag,p,r,h,m,segs=10,rot=None,r2=None):
 e=f'cyl({fmt(r)},{fmt(h)},segs={segs})' if r2 is None else f'cone({fmt(r)},{fmt(r2)},{fmt(h)},segs={segs})'
 if rot:e+=' | rot'+fmt(rot)
 prim(tag,e+' | move'+fmt(p),m)
def candle(x,y,z,k,mini=False):
 h=.14+.032*(k%4);r=.035 if mini else .045
 cyl('votive_cup',(x,y,z+.03),r*1.65,.06,'gilt',8,r2=r*1.4)
 cyl('tallow',(x,y,z+h*.5+.042),r,h,'wax',8)
 ell('candle_flame',(x,y,z+h+.077),(r*.65,r*.65,.063),'core',6,4)
def ringshape(rx,ry,n=12):return [(rx*math.cos(2*math.pi*i/n),ry*math.sin(2*math.pi*i/n)) for i in range(n)]
def relic_fixtures():
 # Middle car only. Coordinates sit beyond the standing clearance line (|width| > 1.18m).
 for s in [-1,1]:
  u=-2.50 if s<0 else 2.50;y=s*1.99
  box('cabinet_base',(u,y,.88),(1.52,.38,.14),'charbone',.031)
  for t in [-1,1]:
   box('cabinet_wrought_post',(u+t*.75,y,1.41),(.10,.39,1.16),'iron',.026)
   cyl('cabinet_spire',(u+t*.75,y,2.14),.064,.16,'gilt',8,r2=.006)
  for z in [1.01,1.50,2.015]:
   box('book_shelf',(u,y,z),(1.56,.41,.070),'charbone',.019)
   box('book_fillets',(u,y-s*.219,z),(1.51,.026,.023),'gilt')
  for row in range(2):
   for j in range(9):
    h=.23+((j*7+row+int(s>0)*3)%9)*.020;x=u-.57+j*.138;z=1.05+row*.493
    if row==1 and j>6:continue
    box('uneven_folio',(x,y-s*.02,z+h*.5),(.109,.251,h),['wine','iron','slate','sanguine'][j%4],.012,(0,[-9.,0.,4.,0.][j%4],0))
    box('page_edges',(x,y+s*.109,z+h*.51),(.084,.021,h*.85),'wax')
    for l in [0,1]:box('spine_boss',(x,y-s*.153,z+(0.27 if l else .72)*h),(.063,.015,.014),'patina')
  for z in [1.12,1.63]:
   for i in [-1,1]:tube('book_guard',[(u+i*.69,y-s*.24,z),(u+i*.39,y-s*.25,z+.086),(u+i*.22,y-s*.25,z+.045)],.015,'gilt')
  u2=-2.50 if s>0 else 2.50
  if s<0:
   box('organ_console',(u2,y+s*.031,.60),(1.62,.50,1.17),'charbone',.057)
   box('organ_stops',(u2,y-s*.15,1.24),(1.55,.39,.18),'iron',.034)
   box('organ_music_ledge',(u2,y,1.49),(1.41,.28,.055),'gilt',.012)
   box('organ_keybed',(u2,y-s*.274,1.119),(1.61,.305,.096),'charbone',.022)
   for i in range(23):
    x=u2-.70+i*.064
    box('organ_ivory',(x,y-s*.302,1.174),(.059,.197,.025),'tooth',.004)
    if i%7 not in (2,6) and i<22:box('organ_ebony',(x+.033,y-s*.240,1.196),(.032,.119,.024),'abyss',.004)
   for i in range(10):cyl('registration_pull',(u2-.68+.15*i,y-s*.36,1.285),.031,.076,'wax',9,(90,0,0))
   red=[(.48,.045),(.64,.046),(.82,.052),(1.01,.059),(1.16,.061),(1.23,.070),(1.11,.064),(.96,.057),(.82,.05),(.66,.043),(.50,.039)]
   for i,(l,r) in enumerate(red):
    x=u2+(i-5)*.126;z=1.48+l*.5
    prim('voicing_pipe','pipe('+fmt(r)+','+fmt(r*.76)+','+fmt(l)+',segs=10) | move'+fmt((x,y+s*.025,z)),'patina' if i%3==0 else 'gilt')
    cyl('pipe_reed',(x,y+s*.025,1.51),r*1.12,.066,'iron',10)
    box('pipe_mouth',(x,y-s*(r+.01),1.61),(.043,.020,.068),'abyss',.008)
   for d in [-1,1]:
    box('organ_rail',(u2+d*.78,y,1.84),(.061,.34,1.49),'charbone',.019)
    cyl('organ_tower_finial',(u2+d*.78,y,2.659),.067,.184,'gilt',8,r2=.005)
   tube('broken_pediment',[(u2-.79,y-s*.1,2.548),(u2-.51,y-s*.11,2.59),(u2-.22,y-s*.11,2.72),(u2,y-s*.11,2.83),(u2+.22,y-s*.11,2.72),(u2+.51,y-s*.11,2.59),(u2+.79,y-s*.1,2.548)],.037,'gilt')
   for i in range(12):box('pedalboard',(u2-.48+i*.082,y-s*.237,.116),(.052,.313,.056),'patina',.008)
  else:
   box('ritual_altar',(u2,y,.83),(1.77,.44,.24),'stone',.026)
   box('altar_drape',(u2,y-s*.231,.64),(1.14,.026,.54),'sanguine')
   box('altar_border',(u2,y-s*.247,.402),(1.12,.012,.030),'gilt')
   for xx,v in [(u2-.51,0),(u2+.36,1)]:
    z=1.01
    prim('chalice','revolve([(0,0),(.11,0),(.11,.031),(.043,.053),(.039,.15),(.104,.18),(.141,.27),(.144,.29),(.121,.29),(.111,.242),(.06,.209),(0,.207)],segs=18) | move'+fmt((xx,y,z)),'gilt')
   box('ritual_casket',(u2,y,1.106),(.43,.285,.20),'charbone',.036)
   for xx in [u2-.151,u2+.151]:
    box('reliquary_collar',(xx,y,1.109),(.034,.294,.209),'gilt',.005)
   cyl('censer',(u2+.65,y,1.084),.13,.14,'patina',12,r2=.16)
   cyl('embers_in_censer',(u2+.65,y,1.159),.117,.027,'ember',11)
   for k in range(5):ell('resin_coal',(u2+.65+math.sin(k*2)*.076,y+math.cos(k*2)*.073,1.18),(.021,.017,.023),'core',6,4)
   for xx in [u2-.77,u2+.82]:candle(xx,y,1.012,5)

def finish(name):
 global rows,idx
 path=work/(name+'.sculta');path.write_text('\n'.join(rows)+'\n');rows=[];idx=count()
 with (work/(name+'.log')).open('w') as log:
  result=subprocess.run(cli+['eval','--strict','--scene','--out',str(work/(name+'.glb')),str(path)],stdout=log,stderr=subprocess.STDOUT)
 if result.returncode:raise SystemExit((work/(name+'.log')).read_text()[-1500:])
 print(name,'OK',flush=True)
def base(wagon):
 head=wagon=='Pioneer'; mn=-9.44 if head else -7.98; mx=7.98
 x=(mx+mn)/2;l=mx-mn
 box('sill_underframe',(x,0,-.18),(l,4.52,.34),'iron',.05)
 box('slate_floor',(x,0,-.037),(l,4.44,.075),'tile')
 box('inlaid_runner',(x,0,.005),(l,1.30,.009),'wine')
 for s in [-1,1]:
  box('runner_border',(x,s*.63,.011),(l,.028,.012),'gilt')
 # longitudinal enameled shell, parapets under tall pointed windows, nothing spanning doorway openings
 for s in [-1,1]:
  y=s*2.235
  box('eave',(x,y,2.55),(l,.18,.25),'obsidian',.025)
  box('eave_lining',(x,s*2.318,2.55),(l,.045,.047),'gilt')
  box('drip_mould',(x,s*2.31,-.18),(l,.05,.077),'patina')
  spans=[(-7.98,-5.875),(-4.125,-.875),(.875,4.125),(5.875,7.98)]
  for j,(a,b) in enumerate(spans):
   w=b-a;u=(b+a)/2
   box('waist',(u,y,.49),(w,.18,.97),'obsidian',.026)
   box('waist_rail',(u,s*2.33,.93),(w-.035,.054,.054),'gilt')
   box('interior_dado',(u,s*2.137,.52),(w-.06,.04,.68),'plum')
   # Window architecture: three actual ogive openings and interior iron tracery.
   z0=1.115;zh=2.227
   np=3 if w>2.6 else 2
   for k in range(np):
    d=w/np;cx=a+(k+.5)*d; half=d*.435
    win=[(cx-half,z0),(cx+half,z0),(cx+half,1.77),(cx+half*.81,1.95),(cx+half*.43,2.10),(cx,zh),(cx-half*.43,2.10),(cx-half*.81,1.95),(cx-half,1.77)]
    ext=[(cx-d*.50,1.0),(cx+d*.50,1.0),(cx+d*.50,2.435),(cx-d*.50,2.435)]
    profile('lancet_shell',ext,-y-.053,-y+.053,'iron',[win],axis='side')
    profile('smoke_pane',win,-y-.008,-y+.008,'glass',axis='side')
    pts=[(px,y-s*.08,pz) for px,pz in win]
    tube('ogive_surround',pts+[pts[0]],.027,'patina')
    tube('lancet_mullion',[(cx,y,1.12),(cx,y,1.78),(cx+half*.41,y,1.95)],.019,'gilt')
    beam('window_tracery',(cx,y,1.78),(cx-half*.4,y,1.95),.024,'gilt')
   # Side benches/sarcophagi, integrated grave relief, crest and memorial candle.
   bx=u if j in (1,2) else (6.59 if u>0 else -6.59)
   benchw= min(2.56,w-.50) if j in (1,2) else 1.03
   box('burial_plinth',(bx,s*1.79,.205),(benchw,.71,.36),'slate',.046)
   box('sarcophagus_bead',(bx,s*1.79,.37),(benchw+.045,.73,.062),'patina',.015)
   box('tomb_seat',(bx,s*1.80,.455),(benchw+.02,.68,.12),'plum',.04)
   # Headstones recessed against wall, never in the transit aisle.
   for h in ([-.58,.58] if j in (1,2) else [0]):
    xx=bx+h;zt=.48
    pts=[(-.25,0),(.25,0),(.25,.36),(.19,.42),(.11,.43),(.05,.51),(0,.54),(-.06,.51),(-.12,.43),(-.21,.42),(-.25,.36)]
    stone('recessed_headstone',pts,.095,(xx,s*2.081,zt),'stone')
    yy=s*2.020
    box('gravestone_tablet',(xx,yy,.74),(.27,.025,.13),'gilt',.012)
    for n in range(2):box('epitaph_rule',(xx,yy-s*.016,.72+n*.052),(.18-n*.035,.012,.014),'abyss')
    # Memento mori: miniature mitered skull over the brass memorial inscription.
    ell('reliquary_skull',(xx,yy-s*.042,.925),(.098,.053,.092),'bone',9,5)
    box('reliquary_jaw',(xx,yy-s*.047,.865),(.102,.054,.044),'tooth',.012)
    for k in [-1,1]:ell('reliquary_orbit',(xx+k*.040,yy-s*.089,.921),(.026,.014,.028),'abyss',7,4)
    for k in [-1,0,1]:box('roman_epitaph',(xx+.052*k,yy-s*.018,.743),(.008,.010,.043),'abyss')
   # Flat memorial slabs under side pews, outside the 2.32 m central path.
   box('grave_recess',(bx,s*1.50,.013),(benchw+.06,.57,.018),'abyss',.004)
   box('grave_cover',(bx,s*1.47,.025),(benchw-.04,.51,.018),'stone',.007)
   box('grave_inlay',(bx,s*1.36,.039),(.60 if benchw>1.5 else .40,.025,.008),'gilt')
   box('grave_inlay',(bx+.12,s*1.36,.039),(.028,.22,.008),'gilt')

   for k in range(3 if j==1 else 1):
    candle(bx-.27+k*.16,s*2.024,1.004,k,True)
   # Exterior casket pressings & one guild monogram per panel.
   for side in [-1,1]:
    A=(u+side*.04,s*2.34,.40);B=(u+side*.38,s*2.34,.62);C=(u+side*.05,s*2.34,.80)
    tube('funerary_crest',[A,B,C],.019,'gilt')
   for v in [a+.07,b-.07]:
    box('frame',(v,y,1.71),(.10,.24,1.48),'obsidian',.018)
    cyl('gilded_finial',(v,y,2.68),.07,.20,'patina',7,r2=.005)
  for door in [-5.,0.,5.]:
   for sx in [-1.,1.]:
    box('door_jamb',(door+sx*.90,y,1.2),(.065,.17,2.4),'patina')
 # Flattened barrel roof with articulated ribs, undercroft curves visible from inside.
 roof=[(-2.31,2.61),(-1.65,2.91),(-.73,3.10),(0,3.17),(.73,3.10),(1.65,2.91),(2.31,2.61),(2.31,2.74),(1.68,3.05),(.78,3.23),(0,3.30),(-.78,3.23),(-1.68,3.05),(-2.31,2.74)]
 profile('vaulted_roof',roof,mn,mx,'slate')
 for u in [-7.27,-4.13,-1,1,4.13,7.27]:
  tube('vault_rib',[(u,yy,zz-.025) for yy,zz in roof[:7]],.050,'patina')
 for s in [-1,1]:
  for u in [-2.57,2.57]:
   tube('cross_vault',[(u-.75,s*2.16,2.54),(u-.31,s*1.32,2.89),(u+.38,s*.61,3.02),(u+.76,0,3.07)],.037,'gilt')
 # Low-profile suspended quatrefoil chandeliers, mounting and chains; lower edge above passenger head.
 for u in [-4.25, 4.25]:
  cyl('ceiling_rose',(u,0,3.09),.21,.048,'patina',12)
  cyl('chain',(u,0,2.94),.023,.28,'gilt',7)
  cyl('crown',(u,0,2.71),.105,.18,'gilt',10,r2=.045)
  for s,t in [(1,0),(-1,0),(0,1),(0,-1)]:
   dx,dy=s*.40,t*.40
   tube('chandelier_arm',[(u,0,2.66),(u+dx*.42,dy*.42,2.54),(u+dx*.79,dy*.79,2.53),(u+dx,dy,2.62)],.025,'gilt')
   candle(u+dx,dy,2.62,s+t)
 # Underframe bogies, leaf springs and wheels; rail level and width match service stock.
 for u in [-5.65,5.65]:
  box('bogie',(u,0,-.52),(2.5,2.18,.33),'iron',.07)
  for k in [-.71,.71]:
   for s in [-1,1]:
    cyl('wheel',(u+k,s*1.53,-.52),.43,.19,'iron',14,(90,0,0))
    cyl('journal',(u+k,s*1.67,-.52),.16,.11,'patina',10,(90,0,0))
 if not head:relic_fixtures()
 if head:
  for s in [-1,1]:
   box('cab_flank',(-8.70,s*2.20,1.20),(1.46,.17,2.44),'obsidian',.04)
   for xx in [-8.98,-8.59,-8.21]:
    for k in range(3): box('engine_louvres',(xx,s*2.299,.99+k*.16),(.23,.042,.035),'patina',.009)
  # Large head sits on a wheelhouse taper; cheeks finished even in profile.
  hull=[(-1.85,.02),(1.85,.02),(2.05,.63),(1.97,1.91),(1.68,2.73),(.73,3.09),(0,3.16),(-.73,3.09),(-1.68,2.73),(-1.97,1.91),(-2.05,.63)]
  profile('front_bulkhead',hull,-9.6,-9.40,'obsidian')
  author_prow(globals())
  # Low slanted dark cabin screen inside terminal vestibule.
  box('cab_lectern',(-9.10,0,.84),(.44,1.63,.65),'obsidian',.08)
  box('cab_lcd',(-8.86,0,1.10),(.035,1.50,.39),'screen')
  for s in [-1,1]:
   for j in range(2): candle(-9.20,s*(.94+.16*j),1.08,j)
finish_names=['Pioneer','Service','Door','Gangway']
for name in finish_names:
 if name in ['Pioneer','Service']:base(name)
 elif name=='Door':
  box('brass_threshold',(.433,0,.08),(.865,.127,.16),'patina',.017)
  box('enameled_door',(.433,0,.59),(.865,.095,.99),'obsidian',.019)
  p=[(.03,1.07),(.84,1.07),(.84,2.28),(.03,2.28)]
  hole=[(.15,1.20),(.72,1.20),(.72,1.85),(.62,2.01),(.43,2.15),(.24,2.01),(.15,1.85)]
  profile('door_lancet',p,-.051,.051,'iron',[hole],axis='side')
  profile('door_pane',hole,-.009,.009,'glass',axis='side')
  for a in [-1,1]:
   tube('door_trim',[(x,a*.057,z) for x,z in hole+[hole[0]]],.018,'gilt')
   box('guard_stripe',(.433,a*.053,.44),(.78,.016,.026),'gilt')
 else:
  box('gangway_floor',(0,0,-.055),(.68,1.83,.11),'tile')
  for s in [-1,1]:
   for k in range(5):box('bellows',(-.27+.135*k,s*.94,1.20),(.09,.18,2.39),'iron',.025)
   box('gangway_roof',(0,s*.44,2.51),(.72,1.0,.13),'slate')
 finish(name)
