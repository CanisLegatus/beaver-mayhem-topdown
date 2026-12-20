from pathlib import Path
import math,sys,subprocess,random
from itertools import count
work=Path(sys.argv[1]);work.mkdir(exist_ok=True,parents=True);cli=sys.argv[2:];idx=count();rows=[]
pal={'stone':'79786e','paving':'474b49','earth':'747059','pine':'785239','faded':'829086','cream':'d3c7ac','warm':'ffc373','iron':'3c4945','red':'934e3a','leaf':'465c3d','deep':'26352a','trim':'af8551','chrome':'a7aca1','dark':'21292b','asphalt':'393f46','car':'697d85','glass':'46586b','felt':'275249'}
def f(v):
 if isinstance(v,(list,tuple)):return ('[' if isinstance(v,list) else '(')+','.join(map(f,v))+(']' if isinstance(v,list) else ')')
 if isinstance(v,(float,int)):return ('%.5f'%v).rstrip('0').rstrip('.') if v else '0'
 return str(v)
def prim(n,e,m):
 h=pal[m];c=tuple(int(h[i:i+2],16)/255 for i in (0,2,4));rows.append(f'{n}_{next(idx)} = {e} | mat("{m}", color={f(c)}, metallic={.55 if m=="chrome" else .13}, roughness={.41 if m in ("chrome","glass") else .83})')
def at(x,y,z):return (x,-z,y)
def b(n,x,y,z,w,h,d,m,bevel=0,rot=None):
 e='box'+f((w,d,h))
 if bevel:e+=f' | bevel(all,{bevel},segs=1)'
 if rot:e+=' | rot'+f(rot)
 prim(n,e+' | move'+f(at(x,y,z)),m)
def leaf(n,x,y,z,s,m):prim(n,'sphere(1,segs=14,rings=8) | scale'+f((s[0],s[2],s[1]))+' | move'+f(at(x,y,z)),m)
def cyl(n,x,y,z,r,h,m,rot=None,segs=18):
 e=f'cyl({r},{h},segs={segs})'+(' | rot'+f(rot) if rot else '')
 prim(n,e+' | move'+f(at(x,y,z)),m)
def tube(n,pts,r,m):prim(n,'tube('+f([at(*p) for p in pts])+',r='+f(r)+')',m)
def profile(x1,x2,z1,z2):return [(x1,-z1),(x2,-z1),(x2,-z2),(x1,-z2)]
def loft(n,lev,m):prim(n,'loft('+f(lev)+')',m)
def finish(name):
 p=work/(name+'.sculta');p.write_text('\n'.join(rows)+'\n')
 subprocess.run(cli+['eval','--strict','--scene','--out',str(work/(name+'.glb')),str(p)],check=True);rows.clear()
r=random.Random(631)
b('yard_base',0,-.17,-14,35,.29,25,'earth')
b('paving',0,.01,-12,16,.059,8,'paving')
b('road',0,.035,-21.7,34,.08,4.6,'asphalt')
b('bag_mark',0,.036,-10.65,2.4,.05,1.56,'earth',.017)
for sx in [-1,1]:
 b('painted_bag_bracket',sx*1.22,.065,-10.65,.083,.012,1.61,'cream');b('bag_corner',sx*1.06,.065,-11.45,.34,.012,.075,'cream')
for x in range(-16,17,3):b('road_dash',x,.081,-21.7,1.35,.012,.07,'cream')
for z in [-19.17,-24.12]:
 for x in range(-16,17,2):b('kerb',x,.127,z,1.97,.23,.26,'stone',.02)
for i in range(75):
 x=r.uniform(-7.8,7.8);z=r.uniform(-18.5,-7.)
 if abs(x)<2.6 and -13<z<-9:continue
 b('patch',x,.044,z,r.uniform(.055,.32),.011,r.uniform(.14,.61),'dark' if i%2==0 else 'earth')
for x in [-8.,8.]:
 for i in range(8):
  z=-18.7+i*1.6
  b('fence_pier',x,.96,z,.16,1.92,.17,'iron',.016)
  for y in [.49,1.53]:b('fence_bar',x,y,z+.77,.085,.075,1.48,'iron')
  for j in range(5):b('fence_slats',x,1.04,z+.26+j*.24,.021,1.40,.024,'chrome')
for x,w in [(-7.4,1.15),(0,5.55),(7.4,1.15)]:
 for y in [.52,1.66]:b('rear_rail',x,y,-18.7,w,.07,.07,'iron')
 for j in range(round(w/.21)):b('rear_grille',x-w/2+.11+j*.21,1.08,-18.7,.021,1.65,.022,'chrome')
 for q in [-1,1]:b('rear_pier',x+w*.5*q,.98,-18.7,.145,1.96,.14,'iron',.02)
for x,m in [(-3.65,'iron'),(3.72,'red')]:
 loft('tapered_hopper',[(.23,profile(x-.77,x+.77,-12.95,-14.18)),(.96,profile(x-.96,x+.96,-12.84,-14.40))],m)
 b('rolled_lid',x,1.016,-13.6,2.,.135,1.6,'dark',.049)
 for q in range(7):b('pressed_rib',x-.75+q*.25,.56,-12.91,.083,.50,.078,m,.012)
 for q in [-1,1]:
  for z in [-13.03,-14.10]:cyl('caster',x+q*.65,.127,z,.125,.10,'dark',(0,90,0),12)
 b('warning_plate',x,.82,-12.83,.48,.16,.025,'cream',.012)
 for q in [-1,0,1]:b('warning_stripe',x+.123*q,.82,-12.811,.043,.15,.014,'red')
 b('lid_pull',x,1.12,-13.13,.53,.105,.08,'chrome',.018)
for x,w,h,z in [(-11.1,7.2,3.5,-26.4),(10.4,8.2,4.2,-26.5)]:
 b('workshop',x,h*.5,z,w,h,4,'faded',.057);b('workshop_roof',x,h+.07,z,w+.40,.24,4.4,'dark',.037)
 for j in range(3):
  u=x+(j-1)*1.58
  b('window_recess',u,1.87,z+2.03,1.07,1.09,.12,'dark',.023)
  b('window_glazing',u,1.86,z+2.11,.86,.92,.035,'glass')
  b('slate_lintel',u,2.40,z+2.13,1.18,.13,.18,'stone',.015)
for x,z in [(-13,-12),(-11,-17),(11,-13),(12,-18),(-6,-25),(5,-24.8),(-15,-25),(14,-25)]:
 cyl('trunk',x,.85,z,.14,1.7,'pine',None,8)
 for j in range(7):
  leaf('tree_canopy',x+r.uniform(-.9,.9),2.3+r.uniform(0,1.4),z+r.uniform(-.9,.9),(r.uniform(.55,1),r.uniform(.55,.89),r.uniform(.55,1)),('deep','leaf')[j%2])
 for q in range(6):leaf('low_shrub',x+r.uniform(-1.3,1.3),.25,z+r.uniform(-.7,.7),(.39,.33,.52),('leaf','deep')[q%2])
for x,z in [(2.65,-9.55),(-5.3,-17.8),(1.2,-24.6)]:
 b('pole',x,1.82,z,.094,3.64,.094,'iron',.010)
 b('lamp_head',x-.24,3.57,z,.52,.155,.33,'dark',.025)
 b('lamp_diffuser',x-.29,3.48,z,.34,.033,.20,'warm')
for x,z in [(-5.4,-12.1),(5.38,-13.80),(-7.15,-7.7),(6.65,-9)]:
 for j in range(4):
  rx=x+r.uniform(-.44,.44);rz=z+r.uniform(-.44,.44)
  if j%3!=2:
   h=r.uniform(.32,.54);leaf('sealed_refuse_bag',rx,h*.46,rz,(.24,h*.52,.24),'deep')
   leaf('knot',rx+.028,h*.96,rz+.07,(.059,.09,.055),'iron')
  else:b('soaked_carton',rx,.12,rz,.49,.19,.36,'trim',.021,(0,0,r.uniform(-30,30)))
for x in [-6.4,6.6]:
 b('pallet',x,.11,-14.5,1.39,.20,.8,'pine',.022)
 for q in range(7):b('top_slat',x-.56+q*.19,.229,-14.5,.15,.07,.83,'trim',.012)
 for q in range(3):b('stacked_tote',x-.41+q*.41,.40,-14.60,.36,.3,.41,'iron',.032)
for x in [-4.3,5.32]:
 b('main_drain',x,.052,-9.6,.64,.04,.47,'dark',.01)
 for q in range(7):b('grate_rib',x-.255+q*.085,.082,-9.60,.034,.018,.405,'chrome')
finish('waste-yard')
# The 1.50 m clear inside width and depth leave no unused room and preserve the outdoor site.
zf=-4.4
b('floor',0,-.045,-3.62,1.63,.085,1.70,'earth',.02)
for x in [-.79,.79]:
 for q in range(12):b('matched_siding',x,.089+q*.178,-3.62,.078,.172,1.65,'faded',.008)
 b('baseboard',x*.942,.067,-3.62,.036,.101,1.53,'pine',.005)
for q in range(7):b('sill_panel',0,.089+q*.169,zf,1.6,.165,.084,'faded',.006)
for x in [-.59,.59]:
 for q in range(4):b('casement_side',x,1.249+q*.148,zf,.448,.145,.09,'faded',.005)
for q in range(2):b('header_panel',0,1.907+q*.171,zf,1.60,.167,.089,'faded',.006)
for x in [-.384,.384]:
 b('cream_casement_stile',x,1.49,zf+.005,.047,.676,.133,'cream',.008)
 for y in [1.29,1.72]:b('hinge',x*.97,y,zf-.066,.025,.054,.029,'chrome',.003)
b('pined_sill',0,1.173,zf+.043,.845,.060,.24,'trim',.011)
b('window_header',0,1.818,zf,.81,.042,.137,'cream',.007)
for side in [-1,1]:
 x=.385*side;z=zf-.068
 for y in [1.225,1.775]:tube('open_sash_rails',[(x,y,z),(x+.058*side,y,z-.268)],.016,'cream')
 b('sash_end',x+side*.058,1.50,z-.268,.035,.583,.031,'cream',.005)
 for q in range(6):b('curtain_pleats',side*.46-.053+q*.021,1.6,zf+.07,.019,.507,.035,'red',.004)
tube('curtain_rail',[(-.53,1.89,zf+.07),(.53,1.89,zf+.07)],.007,'chrome')
b('rear_wall',0,1.105,-2.81,1.65,2.21,.094,'faded')
b('rear_door',-.02,1.018,-2.754,.63,2.016,.040,'pine',.014)
b('door_latch',.22,.96,-2.726,.10,.032,.036,'chrome',.007)
b('calendar',.736,1.72,-3.56,.028,.236,.22,'cream',.003)
for y in [1.66,1.686,1.712,1.738]:
 for q in range(7):b('calendar_day',.718,y,-3.643+q*.026,.006,.005,.009,'red')
b('veneer_top',0,.752,-3.84,1.45,.071,.86,'pine',.018)
b('desktop_edge',0,.735,-3.402,1.45,.044,.025,'trim',.009)
for side in [-1,1]:
 for z in [-4.18,-3.49]:b('desk_leg',side*.63,.36,z,.052,.70,.057,'pine',.009)
b('desk_drawer',.45,.659,-3.47,.37,.096,.11,'trim',.009)
b('drawer_pull',.45,.676,-3.402,.13,.020,.023,'chrome',.005)
b('paper_shelf',-.656,1.035,-3.232,.196,.035,.36,'pine',.007)
for q in range(4):b('folded_newsprint',-.653,1.067+.007*q,-3.225+.008*q,.152,.014,.243,'cream',.003)
for col in range(3):
 for line in range(9):b('newspaper_text',-.703+col*.05,1.095,-3.314+line*.020,.024 if line==8 else .038,.0016,.003,'dark')
b('headline',-.653,1.096,-3.337,.133,.002,.013,'dark')
b('lamp_foot',-.653,.808,-4.105,.139,.028,.15,'iron',.009)
tube('lamp_arm',[(-.66,.82,-4.11),(-.64,1.154,-4.08)],.009,'chrome')
cyl('lampshade',-.631,1.166,-4.076,.084,.092,'iron')
cyl('working_bulb',-.631,1.118,-4.076,.044,.019,'warm')
finish('keeper-window')
b('metal_roof',0,2.235,-3.65,1.83,.098,1.91,'iron',.032)
for q in range(22):b('standing_seam',-.854+.081*q,2.289,-3.65,.018,.021,1.87,'chrome',.003)
tube('downpipe',[(.85,2.215,-4.49),(.85,.17,-4.49)],.017,'chrome')
finish('keeper-roof')
def ring(rad,n=24):return [(rad*math.cos(2*math.pi*i/n),rad*math.sin(2*math.pi*i/n)) for i in range(n)]
loft('kettle_shell',[(.004,ring(.069)),(.040,ring(.077)),(.153,ring(.065))],'chrome')
cyl('kettle_base',0,.008,0,.079,.015,'dark',None,24);cyl('lid',0,.157,0,.066,.016,'dark',None,24)
tube('spout_shell',[(.051,.092,0),(.083,.112,0),(.12,.146,0)],.020,'chrome')
cyl('spout_opening',.12,.146,0,.015,.009,'dark',(0,53,0))
tube('handle',[(-.056,.145,0),(-.119,.141,0),(-.135,.098,0),(-.126,.049,0),(-.071,.032,0)],.013,'dark')
b('switch',-.075,.026,.008,.021,.017,.041,'red',.003)
finish('keeper-kettle')
cyl('cup_base',0,.008,0,.037,.016,'cream',None,24)
for i in range(24):
 a=2*math.pi*i/24;c=2*math.pi*(i+1)/24
 u=lambda r,th:(r*math.cos(th),r*math.sin(th))
 loft('ceramic',[(.014,[u(.035,a),u(.035,c),u(.030,c),u(.030,a)]),(.086,[u(.046,a),u(.046,c),u(.041,c),u(.041,a)])],'cream')
tube('ear_handle',[(-.04,.068,0),(-.070,.077,0),(-.082,.054,0),(-.069,.029,0),(-.041,.033,0)],.008,'cream')
finish('keeper-cup')
def section(x1,x2,w):return [(x1,-w),(x2,-w),(x2,w),(x1,w)]
loft('coachwork',[(.36,section(-2.01,2,.68)),(.54,section(-2.15,2.12,.76)),(.96,section(-2.04,1.97,.75)),(1.05,section(-1.83,1.70,.69))],'car')
loft('glazing',[(.98,section(-1.12,1.19,.67)),(1.20,section(-.93,1.01,.635)),(1.50,section(-.60,.78,.535))],'glass')
loft('roof',[(1.47,section(-.65,.80,.567)),(1.59,section(-.53,.71,.50))],'car')
for x in [-1.25,1.30]:
 for z in [-.79,.79]:
  cyl('tire',x,.35,z,.35,.20,'dark',(90,0,0),14)
  cyl('hub',x,.35,z*1.10,.178,.061,'chrome',(90,0,0),12)
for side in [-1,1]:
 b('headlamp',2.08,.76,.53*side,.088,.16,.33,'warm',.025)
 b('rear_light',-2.11,.74,.57*side,.09,.19,.28,'red',.023)
b('bumper',2.08,.43,0,.16,.17,1.56,'chrome',.028)
finish('passing-car')
