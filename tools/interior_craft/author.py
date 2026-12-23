"""Original model masters. Coordinates: X across, Y up, Z forward. No runtime mesh generation.
Set METRO_SOURCE to the project's tools/metro_passage_study, STAGE/OUT to temp paths."""
import sys, os, math, importlib.util
from pathlib import Path
from math import sin,cos,pi
P=Path(os.environ['METRO_SOURCE']); S=Path(os.environ['STAGE']); O=Path(os.environ['OUT']); S.mkdir(exist_ok=True,parents=True);O.mkdir(exist_ok=True,parents=True)
os.environ.update(RUIN_STAGE=str(S),RUIN_OUT=str(O))
def module(n,path):
 sp=importlib.util.spec_from_file_location(n,path);m=importlib.util.module_from_spec(sp);sp.loader.exec_module(m);return m
k=module('model',P/'neutral_ruins/author_ruins.py')
f=module('finish',P/'neutral_ruins/finish.py')
from PIL import Image
import numpy as np,io
# Strong material families; deterministic broadband surface variation without pixel shimmer.
palette={'walnut':'624134','honey':'aa754c','ebony':'332c29','brass':'ba955d','ink':'344943','cream':'e0c895','wine':'853f43','leather':'416556','bone':'dccfb9','steel':'859798','ivory':'e3d8bd','ochre':'bd965e'}
for name,col in palette.items():
 c=tuple(bytes.fromhex(col));metal=name in ('brass','steel');k.styles[name]=(col,.43 if metal else .76,.38 if metal else .015)
 yy,xx=np.mgrid[0:256,0:256];u=xx/256;v=yy/256;rng=np.random.default_rng(sum(map(ord,name)))
 val=1.+rng.normal(0,.014,u.shape)
 if name in ('walnut','honey','ebony'):
  phase=3*sin(.7)*np.sin(2*pi*u)+2*np.sin(4*pi*u+2*pi*v)
  val+=.075*np.sin(23*2*pi*v+phase)+.055*np.sin(11*2*pi*v+phase*.6)+.036*np.sin(49*2*pi*v+phase*2)
 elif name in ('wine','leather','ink'):val+=.025*np.sin(53*2*pi*v)*np.sin(61*2*pi*u)
 elif metal:val+=.004*np.sin(32*2*pi*v)
 img=Image.fromarray(np.uint8(np.clip(np.array(c)[None,None,:]*val[:,:,None],0,255)));buf=io.BytesIO();img.save(buf,'JPEG',quality=84);f.texcache[name]=buf.getvalue()
exec((Path(__file__).parent/'finish_craft.py').read_text())
def poly(w,d,r,n=4):
 pts=[]
 for q,(x,z) in enumerate([(w/2-r,d/2-r),(-w/2+r,d/2-r),(-w/2+r,-d/2+r),(w/2-r,-d/2+r)]):
  for j in range(n+1):
   a=pi*.5*(q+j/n);pts.append((x+r*cos(a),z+r*sin(a)))
 return pts
def profile(name,x,y,z,levels,m): # levels are (height,width,depth,corner)
 sec=[]
 for h,w,d,r in levels:sec.append((y+h,[(x+dx,-z-dz) for dx,dz in poly(w,d,min(r,w*.46,d*.46))][::-1]))
 k.emit(name,'loft('+k.fmt(sec)+')',m)
def slab(name,x,y,z,w,d,h,m,r=.022):
 q=min(.012,h*.23,w*.08,d*.08)
 profile(name,x,y,z,[(0,w-2*q,d-2*q,r),(q,w,d,r),(h-q,w,d,r),(h,w-2*q,d-2*q,r)],m)
def rod(name,p,m,r):k.rod(name,p,m,r)
def lathe(name,x,y,z,prof,m,n=16):k.vessel(name,x,y,z,prof,m,sides=n)
def book(x,y,z,w,d,h,cover):
 slab('pressed_page_block',x,y+.012,z,w*.94,d*.95,h-.024,'cream',.008)
 for a in (0,h-.012):slab('overhanging_cloth_board',x,y+a,z,w,d,.012,cover,.007)
 slab('rounded_bound_spine',x-w*.46,y+.003,z,w*.09,d-.007,h-.006,cover,.007)
 for p in (-.32,.32):slab('binder_stamping',x-w*.474,y+h*.89,z+p*d,w*.062,.012,h*.12,'brass',.002)
def cup(x,y,z,s=1,m='ivory'):
 prof=[(0,.046),(.014,.055),(.024,.053),(.037,.067),(.111,.083),(.124,.082),(.127,.077)]
 lathe('glazed_cup_body',x,y,z,[(a*s,b*s) for a,b in prof],m,20)
 lathe('coffee_recess',x,y+.126*s,z,[(0,.073*s),(.001*s,.072*s)],'ebony',20)
 rod('pulled_ceramic_handle',[(x+dx*s,y+dy*s,z) for dx,dy in [(.073,.112),(.105,.118),(.132,.103),(.138,.080),(.132,.058),(.110,.047),(.065,.049)]],m,.010*s)
 lathe('saucer_fired_rim',x,y-.012*s,z,[(-.002*s,.060*s),(.004*s,.105*s),(.011*s,.116*s),(.015*s,.112*s)],'honey',20)
def leg(x,z,h=.98,s=1):
 p=[(0,.074),(.02,.094),(.065,.101),(.085,.089),(.118,.063),(.19,.054),(.30,.064),(.54,.078),(.64,.099),(.688,.108),(.727,.076),(.77,.081),(.798,.108),(.837,.107),(.872,.140),(.97,.139)]
 lathe('turned_baluster',x,0,z,[(a*h/.97,b*s) for a,b in p],'walnut')
 for y,rad in [(.069,.10),(.794,.106)]:lathe('ferrule_bead',x,y*h,z,[(0,rad*s),(.012,rad*s+.003),(.019,rad*s)],'brass')
def rect_trim(x,z,w,d,y,m,r=.008):
 pts=poly(w,d,min(w,d)*.07,5);rod('inlaid_perimeter',[(x+u,y,z+v) for u,v in pts+[pts[0]]],m,r)
def handle(x,y,z,w):
 rod('arched_pull',[(x-w/2,y,z),(x-w*.48,y+.006,z+.025),(x-w*.32,y+.016,z+.041),(x+w*.32,y+.016,z+.041),(x+w*.48,y+.006,z+.025),(x+w/2,y,z)],'brass',.009)
def drawer(x,y,z,w,h,m):
 slab('framed_drawer_front',x,y,z,w,.040,h,m)
 slab('inset_cushion_panel',x,y+.025,z+.018,w-.058,.023,h-.05,'honey',.022)
 handle(x,y+h*.5,z+.034,min(w*.27,.17))
def table(go=False):
 for x in (-1.03,1.03):
  for z in (-1.03,1.03):leg(x,z)
 for side in (-1,1):
  slab('framed_apron',0,.78,side*1.04,2.13,.098,.23,'walnut');slab('side_apron',side*1.04,.78,0,.098,2.06,.23,'walnut')
  for i in (-1,0,1):drawer(i*.63,.811,side*1.078,.57,.147,'walnut') if side==1 else None
 profile('table_ogee_milled_edge',0,.964,0,[(0,2.63,2.63,.068),(.024,2.67,2.67,.070),(.044,2.74,2.74,.073),(.070,2.70,2.70,.074),(.094,2.79,2.79,.078),(.122,2.81,2.81,.080),(.150,2.79,2.79,.078)],'honey' if go else 'walnut')
 for size in (2.66,2.59):rect_trim(0,0,size,size,1.116,'ebony' if go else 'brass',.006)
 for sg in (-1,1):
  for sz in (-1,1):
   x=sg*1.214;z=sz*1.214
   for j in range(4):
    a=j*pi/2;rod('marquetry_petal',[(x,1.115,z),(x+.055*cos(a)-.019*sin(a),1.116,z+.055*sin(a)+.019*cos(a)),(x+.093*cos(a),1.116,z+.093*sin(a)),(x+.055*cos(a)+.019*sin(a),1.116,z+.055*sin(a)-.019*cos(a)),(x,1.115,z)],'brass' if not go else 'walnut',.005)
def library():
 # Carcase with scalloped crown, recessed panels and real book fore-edges, not colored rectangles.
 for x in (-.79,.79):slab('shelf_stile',x,0,0,.070,.37,.74,'walnut')
 slab('beaded_cornice',0,.71,0,1.70,.41,.074,'honey')
 slab('captured_back',0,.017,-.168,1.53,.042,.70,'ebony')
 for y in (.026,.371):slab('rebated_shelf',0,y,0,1.65,.39,.050,'walnut')
 for r in range(2):
  for i in range(10):
   w=.102+(i%3)*.008;h=.205+.035*((i*7+r)%4);x=-.665+i*.143;y=.078+.345*r;z=-.002+.012*sin(i*1.3+r);mat=['leather','wine','honey','ebony'][(i*5+r)%4]
   slab('deckled_leaf_edge',x,y,z,w,.202,h,'cream',.007)
   for xx in (x-w/2,x+w/2):slab('cloth_book_board',xx,y-.001,z,.009,.222,h+.008,mat,.004)
   slab('raised_full_spine',x,y,z+.101,w+.012,.021,h+.004,mat,.010)
   for h2 in (.031,h-.033):slab('gilt_spine_band',x,y+h2,z+.112,w*.86,.007,.007,'brass',.002)
def lamp():
 lathe('cast_foot',0,0,0,[(0,.135),(.014,.17),(.024,.175),(.045,.157),(.054,.128),(.09,.096),(.105,.063),(.115,.070)],'brass',24)
 lathe('reeded_column',0,.105,0,[(0,.051),(.028,.056),(.045,.036),(.073,.025),(.365,.020),(.384,.039),(.406,.036)],'ebony')
 # Pleated linen truncated shade with open mouth; no glowing solid cone.
 rows=[]
 for t,r in [(0,.255),(.014,.259),(.282,.127),(.298,.124)]:
  rows.append([(cos(pi*j/24)*(r if j%2==0 else r*.957),.48+t,sin(pi*j/24)*(r if j%2==0 else r*.957)) for j in range(49)])
 for i in range(0,48,2):k.sheet('pleated_linen_shade',[row[i:i+3] for row in rows],'cream',.002)
 for t,r in [(.48,.255),(.778,.124)]:
  rod('rolled_shade_binding',[(r*cos(2*pi*j/32),t,r*sin(2*pi*j/32)) for j in range(33)],'brass',.007)
 rod('beaded_pull_chain',[(.06,.52,.039),(.075,.444,.044),(.07,.37,.046)],'brass',.004)
 lathe('chain_weight',.07,.35,.046,[(0,.011),(.011,.015),(.026,.008)],'brass',10)
def padded(width,depth,height,mat='leather'):
 profile('padded_box_cushion',0,0,0,[(0,width-.055,depth-.04,.055),(.025,width,depth,.065),(height*.63,width+.016,depth+.012,.075),(height*.88,width-.018,depth-.023,.095),(height,width-.10,depth-.07,.095)],mat)
 rect_trim(0,0,width-.008,depth-.018,height*.80,'honey',.0055)
def bench():
 for x in (-.64,.64):
  for z in (-.17,.17):leg(x,z,.37,.53)
 slab('bench_carcase',0,.30,0,1.54,.56,.14,'walnut')
 for i in (-1,0,1):
  x=i*.51
  profile('saddle_seat',x,.425,0,[(0,.499,.558,.045),(.032,.508,.579,.055),(.124,.506,.568,.063),(.18,.465,.516,.078)],'leather')
  rect_trim(x,0,.493,.553,.553,'honey',.006)
 for x in (-.70,.70):
  rod('bent_ash_back_stile',[(x,.35,-.18),(x,.61,-.212),(x,.95,-.264),(x,1.13,-.29)],'walnut',.037)
 for i in (-1,0,1):
  x=i*.506
  k.sheet('upholstered_back_panel',[[(x+w,y,z) for w in (-.236,-.14,.14,.236)] for y,z in [(.645,-.200),(.67,-.164),(.99,-.21),(1.095,-.267),(1.094,-.290)]],'leather',.040)
 slab('beaded_top_rail',0,1.095,-.282,1.50,.075,.05,'walnut')
def cabinet():
 for s in (-1,1):
  slab('tapered_side_panel',s*.466,.053,0,.067,.40,.83,'walnut')
  for z in (-.16,.16):lathe('bun_foot',s*.425,0,z,[(0,.041),(.028,.057),(.06,.046),(.08,.034)],'ebony')
 slab('recessed_box',0,.073,0,.89,.34,.78,'ebony')
 for i in range(3):drawer(0,.091+i*.235,.185,.845,.209,'walnut')
 profile('crown_top',0,.805,0,[(0,.95,.397,.036),(.028,.982,.423,.034),(.068,1.01,.449,.039),(.082,.99,.432,.039)],'honey')
def doors(fridge=False):
 # centered at 0, with standardized outside face (+z); handles follow hinge/slide via parent.
 mat='ivory' if fridge else 'ink'; w,h,d=1.,1.,.07
 profile('door_shell',0,-.5,0,[(0,.89,d*.78,.027),(.035,.98,d,.030),(.08,1.,d,.031),(.938,1.,d,.031),(.982,.97,d,.030),(1,.89,d*.78,.027)],mat)
 if fridge:
  slab('enamel_badge',.19,.33,.041,.19,.014,.051,'steel',.008)
  for i,l in enumerate([.091,.118,.074]):slab('embossed_letter',.18,.344+.009*i,.049,l,.006,.003,'ebony',.001)
  rod('chromium_lift_handle',[(.29,.076,.04),(.32,.107,.081),(.31,.144,.097),(.19,.178,.099),(.155,.164,.081),(.162,.143,.044)],'steel',.012)
 else:
  for s in (-1,1):slab('vertical_ogee_edge',s*.414,-.409,.038,.047,.021,.818,'honey',.010)
  for y in (-.409,.361):slab('cross_moulding',0,y,.038,.82,.020,.047,'honey',.008)
  slab('floating_raised_panel',0,-.348,.035,.747,.023,.70,'ink',.016);handle(.215,.054,.051,.172)
def author(name,fn):
 k.WORK=S/name;k.WORK.mkdir(exist_ok=True);k.kit='';k.begin(name);fn();k.finish();f.S=k.WORK
 f.model(name,(k.WORK/(name+'_batches.txt')).read_text().splitlines());refine_glb(name);k.kit=''
models={'salon_cup':lambda:cup(0,.013,0),'chess_inlay':lambda:table(False),'go_joinery':lambda:table(True),'archive':library,'reading_lamp':lamp,'club_bench':bench,'keepers_cabinet':cabinet,'kitchen_leaf':doors,'coldbox_leaf':lambda:doors(True)}
exec((Path(__file__).parent/'annex.py').read_text())
exec((Path(__file__).parent/'kitchen.py').read_text())
exec((Path(__file__).parent/'market.py').read_text())
exec((Path(__file__).parent/'station_small.py').read_text())
exec((Path(__file__).parent/'club.py').read_text())
exec((Path(__file__).parent/'annex_life.py').read_text())
exec((Path(__file__).parent/'platform_furniture.py').read_text())
exec((Path(__file__).parent/'yard.py').read_text())
exec((Path(__file__).parent/'utensils.py').read_text())
if __name__=='__main__':
 for name in sys.argv[1:] or models:author(name,models[name])
