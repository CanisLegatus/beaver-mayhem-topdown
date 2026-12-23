"""Authored room-scale faction station shell. Do not issue release, append or merge into a game scene."""
from pathlib import Path
import math,sys,os,importlib.util,types
import facilities as facilities
import craft_rooms
from math import sin,cos,pi
P=Path(__file__).parent;R=P.parent/'neutral_ruins';STYLE=sys.argv[1]
def load(name,path):
 s=importlib.util.spec_from_file_location(name,path);m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m
k=load('kernel',R/'author_ruins.py');k.STYLE=STYLE;k.Y=-6.4
pal={
 'beaver':['725038','bb8e58','3f3930','648352','ffc16c','9e7644','392f24','8f6c3e','607e55','b79e75','a3b8a2','dbc8a7'],
 'redneck':['8c4d39','d1af82','424749','52746a','ffd593','ad9060','38322c','855634','69594c','a34b42','95b7b2','e9dcb7'],
 'spacex':['a5b3bb','d9e3df','454e54','657b86','a4e7e1','b89a6b','282f35','78756a','658976','57727a','678995','c9dfdd'],
 'outcast':['49464a','898282','382c31','84383e','f7aa6c','a08b61','282529','5b463c','6f6b51','693843','6c4854','a79a79']}[STYLE]
names=['body','face','iron','accent','glow','brass','dark','wood','moss','cloth','glass','sign'];k.styles.update({a:(c, .73,.04 if a not in ('iron','brass') else .47) for a,c in zip(names,pal)})
# Map structural semantics from neutral engineering envelopes ONLY; all furnishings and public-floor architecture below are new families.
fallback={'tile':'face','concrete':'body','floor':'wood' if STYLE=='beaver' else 'dark','metal':'brass','paint':'accent','light':'glow','debris':'wood','sick':'moss','wet':'glass','booth':'sign','amber':'glow'}
emit=k.emit
def coloured(n,expr,m):emit(n,expr,fallback.get(m,m))
k.emit=coloured
exec((R/'envelope.py').read_text(),k.__dict__)
deco=load('local_faction',P/(STYLE+'.py'))
def decorate(room):
 deco.decorate(k,room)
 if STYLE in ('redneck','beaver'):
  craft_rooms.furnished(k,STYLE,room)
  # Independently reviewed add-on; candidate V2 is nevertheless fully reproducible before the add-on lands.
  if room=='facilities' and (P/'annex_occupations.py').is_file():load('occupations',P/'annex_occupations.py').decorate(k,STYLE,room)
def beam(name,rows,m='wood',t=.08):k.sheet(name,rows,m,t)
def lining(x0,x1,y,z,sg,height=3.9):
 # Station-scale local wall finishes and deep reveals, visibly different silhouettes (not a universal rail-station skin).
 if STYLE=='beaver':
  for row in range(math.ceil(height/.32)):
   yy=y+.015+row*.32
   k.along('hewn_log_wall',x0,x1,[(yy,z),(yy+.022,z+.071*sg),(yy+.07,z+.13*sg),(yy+.16,z+.15*sg),(yy+.25,z+.086*sg),(yy+.315,z+.025*sg)],'wood' if row%3 else 'body',.051)
 elif STYLE=='redneck':
  k.along('brick_and_plaster',x0,x1,[(y,z),(y+1.15,z+.034*sg),(y+1.24,z+.05*sg),(y+1.27,z),(y+height,z)],'body',.09)
  for yy in (.2,1.08):k.along('milled_wainscot',x0,x1,[(y+yy,z+.055*sg),(y+yy+.025,z+.09*sg),(y+yy+.084,z+.072*sg),(y+yy+.108,z+.043*sg)],'wood',.025)
 elif STYLE=='spacex':
  k.along('curved_pressure_skin',x0,x1,[(y,z+.015*sg),(y+.12,z+.09*sg),(y+.28,z+.13*sg),(y+.48,z+.03*sg),(y+height-.6,z+.03*sg),(y+height-.29,z+.16*sg),(y+height,z+.34*sg)],'face',.12)
 else:
  k.along('ossuary_masonry',x0,x1,[(y,z),(y+.22,z+.17*sg),(y+.34,z+.23*sg),(y+.46,z+.06*sg),(y+height-.75,z+.04*sg),(y+height-.29,z+.28*sg),(y+height,z+.41*sg)],'body',.12)
def ceiling_bents(x,z,y,w,h,axis='z'):
 # Individual articulated transverse bents with collar and ties supporting a real roof outside the walking clearance.
 mat='wood' if STYLE in ('redneck','beaver') else 'iron'
 style={'beaver':[(0,.0),(.03,.46),(.09,.67),(.19,.786),(.34,.92),(.5,.985)],'redneck':[(0,0),(.015,.72),(.025,.80),(.085,.87),(.17,.925),(.5,.947)],'spacex':[(0,0),(.005,.51),(.04,.77),(.13,.905),(.30,.96),(.5,.96)],'outcast':[(0,0),(.012,.43),(.05,.64),(.18,.83),(.36,.95),(.5,1.03)]}[STYLE]
 curve=[(-w+2*w*a,y+h*b) for a,b in style]+[(w-2*w*a,y+h*b) for a,b in reversed(style[:-1])]
 def q(u,yy,v):return (x+u,yy,z+v) if axis=='z' else (x+v,yy,z+u)
 for offset,thick,kind in [(-.09,.077,mat),(.09,.079,mat),(0,.018,'brass' if STYLE=='spacex' else mat)]:
  beam('ribbed_station_bent',[[q(u,yy,offset-.035),q(u,yy,offset+.035)] for u,yy in curve],kind,thick)
def floor(x0,x1,z0,z1,y):
 k.along('structural_deck',x0,x1,[(y-.10,z0),(y-.04,z0+.05),(y-.04,z1-.05),(y-.10,z1)],'dark',.10)
 spacing=.44 if STYLE=='beaver' else 1.64
 n=max(1,round((z1-z0)/spacing))
 for i in range(n):
  a=z0+i*(z1-z0)/n+.006;b=z0+(i+1)*(z1-z0)/n-.006
  k.along('walking_plank' if STYLE=='beaver' else 'dressed_flag',x0,x1,[(y-.004,a),(y+.009,a+.018),(y+.009,b-.018),(y-.004,b)],('wood' if i%4 else 'face') if STYLE=='beaver' else 'face' if STYLE=='spacex' else 'dark',.024)
def fascia(x,y,z,sg,w=1.19):
 col='wood' if STYLE=='beaver' else 'accent' if STYLE=='redneck' else 'face' if STYLE=='spacex' else 'iron'
 k.along('ticket_counter',x-w,x+w,[(y+.02,z-.64*sg),(y+.02,z+.03*sg),(y+.14,z+.10*sg),(y+.72,z+.09*sg),(y+.88,z+.18*sg),(y+.97,z+.20*sg),(y+1.0,z+.12*sg),(y+1.0,z-.66*sg)],col,.065)
 k.along('ticket_desk',x-w-.06,x+w+.06,[(y+.95,z+.21*sg),(y+1.01,z+.295*sg),(y+1.055,z+.245*sg),(y+1.055,z-.68*sg)],'brass' if STYLE=='spacex' else 'wood',.027)
 k.along('rounded_cabinet_hood',x-w-.15,x+w+.15,[(y+2.17,z-.70*sg),(y+2.31,z-.58*sg),(y+2.33,z-.11*sg),(y+2.28,z+.18*sg),(y+2.16,z+.28*sg),(y+2.05,z+.19*sg)],col,.055)
 for dx in (-w+.026,w-.026):
  k.along('ticket_side_return',x+dx-.034,x+dx+.034,[(y+1.02,z-.64*sg),(y+2.18,z-.64*sg),(y+2.18,z+.08*sg),(y+1.02,z+.08*sg)],'wood' if STYLE=='beaver' else 'iron',.026)
k.begin('entry');facilities.entry(k);facilities.collar(k,'wood' if STYLE in ('beaver','redneck') else 'iron');floor(-5.,5.,-7.63,3.99,0)
for a,b in [(-5.05,-1.03),(1.03,5.05)]:lining(a,b,0,-7.65,1,3.84)
k.along('door_lintel',-1.05,1.05,[(2.40,-7.65),(2.47,-7.59),(3.85,-7.65)],'wood' if STYLE=='beaver' else 'body',.08)
for a,b in [(-5.05,-2.14),(2.14,5.05)]:lining(a,b,0,4,-1,3.84)
for z in (-6.89,-1.70,3.30):ceiling_bents(0,z,0,4.86,3.70)
fascia(-3.55,0,-2.20,1);decorate('entry')
if os.getenv('ONLY_ROOM')=='entry':k.finish();sys.exit(0)
k.begin('shaft');k.shaft_sills()
for sg in (-1,1):
 beam('shaft_lining', [[(sg*x,-6.4*t+y,4+12*t) for x,y in [(2.17,0),(2.15,1.14),(2.18,2.52),(2.04,3.27),(1.86,3.70)]] for t in (0,1)],'wood' if STYLE=='beaver' else 'body',.09)
 k.rod('slope_rail',[(sg*1.77,.84,3.87),(sg*1.77,.90,4.01),(sg*1.77,-5.43,15.92),(sg*1.77,-5.49,16.14)],'wood' if STYLE=='beaver' else 'brass',.065)
beam('sloping_ceiling',[[(-2.20,3.75,4),(2.20,3.75,4)],[(-2.20,-2.65,16),(2.20,-2.65,16)]],'body',.11)
if STYLE=='beaver':
 for sg in (-1,1):
  beam('willow_river_bank', [[(sg*x,.016+y-6.4*t,4.+12*t) for x,y in [(.94,.01),(1.11,.12),(1.31,.16),(1.63,.18),(1.69,.13)]] for t in (0,1)],'wood',.13)
 beam('real_waterway', [[(-1.11,-.055-6.4*t,4.+12*t),(0,-.077-6.4*t,4.+12*t),(1.11,-.051-6.4*t,4.+12*t)] for t in (0,1)],'glass',.11)
 for i in range(24):
  t=(i+.3)/24;yy= -.037-6.4*t;zz=4.+12*t;sh=.21*sin(i*.94);wid=.41+.28*sin(i)
  k.rod('water_ripple',[(-wid+sh,yy,zz),(-.17+sh,yy+.005,zz+.05),(sh,yy+.014,zz+.092),(.29+sh,yy+.005,zz+.043),(wid+sh,yy,zz-.025)],'accent',.008)
else:
 for i in range(34):
  z=4+i*12/34;ze=4+(i+1)*12/34;yy=-(i+.80)*6.4/34
  k.across('ribbed_step',z,ze,[(-1.68,yy-.06),(-1.65,yy),(1.65,yy),(1.68,yy-.06)],'dark',.13)
  k.along('step_hem',-1.65,1.65,[(yy+.005,ze-.07),(yy+.012,ze-.023),(yy+.004,ze)],'brass',.014)
for z in (4.72,8.35,12.0,15.5):ceiling_bents(0,z,-6.4*(z-4)/12,2.12,3.68)
decorate('shaft')
k.begin('platform');Y=-6.4
k.platformshell()
for a,b in [(-24,11.67),(14.56,24)]:
 for sg in (-1,1):lining(a,b,Y-.98,34.5+.18*sg,sg,4.18)
for near in (True,False):
 front=15 if near else 54;edge=26.23 if near else 42.77;sg=1 if near else -1
 lo,hi=sorted([front,edge]);floor(-14.35,14.35,lo,hi,Y)
 for a,b in ([(-14.35,-2.14),(2.14,14.35)] if near else [(-14.35,14.35)]):lining(a,b,Y,front,sg,4.10)
 for a,b in [(-14.35,6.6),(14.60,16.)]:k.along('coffered_ceiling',a,b,[(Y+3.90,lo),(Y+4.16,lo+.60),(Y+4.16,hi-.60),(Y+3.90,hi)],'body',.16)
 for xx in (-12.15,-7.30,-2.85,2.55):ceiling_bents(xx,(lo+hi)*.5,Y,(hi-lo)*.49,3.99,'x')
 for q in range(13):
  x=-14.30+2.2*q;k.along('warning_nose',x,x+2.17,[(Y+.022,edge-.28*sg),(Y+.040,edge-.19*sg),(Y+.022,edge),(Y-.20,edge)],'brass',.028)
k.along('ballast',-29,29,[(Y-1.06,26.35),(Y-1.0,27),(Y-1.,42),(Y-1.06,42.68)],'dark',.16)
for centre in (29.32,39.68):
 for i in range(40):
  x=-19+i;k.along('sleeper',x-.09,x+.12,[(Y-.94,centre-1.14),(Y-.82,centre-1.05),(Y-.82,centre+1.05),(Y-.94,centre+1.14)],'wood',.09)
 for dz in (-.77,.77):
  k.along('rolled_rail',-26,26,[(Y-.82,centre+dz-.07),(Y-.80,centre+dz-.024),(Y-.70,centre+dz-.022),(Y-.665,centre+dz-.04),(Y-.655,centre+dz+.04),(Y-.70,centre+dz+.022),(Y-.79,centre+dz+.023),(Y-.82,centre+dz+.07)],'iron',.02)
decorate('platform')
k.begin('facilities');facilities.build(k);decorate('facilities')
for identifier,width,height in [('public',1.18,2.2),('cubicle',.85,1.87),('janitor',.86,2.07)]:
 k.begin('leaf'+identifier);facilities.leaf(k,identifier,width,height)
k.finish()
