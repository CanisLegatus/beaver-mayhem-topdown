"""Timber & water. Boughs, riparian roots, wicker fish market, kerosene ticket office and counterweighted sluices."""
from math import cos,sin,pi
def decorate(k,room):
 Y=-6.4
 def loop(name,cx,y,cz,rx,rz,m,r=.012):
  k.rod(name,[(cx+rx*cos(i*pi/9),y,cz+rz*sin(i*pi/9)) for i in range(19)],m,r)
 def handle(cx,y,cz,w):
  k.rod('basket_handle',[(cx-w,y,cz),(cx-w*.76,y+w*.75,cz-.027),(cx,y+w*1.14,cz-.014),(cx+w*.77,y+w*.78,cz),(cx+w,y,cz)],'wood',.018)
 def woven(cx,y,cz,r,high):
  k.vessel('woven_creel',cx,y,cz,[(0,r*.65),(.025,r*.76),(high*.68,r),(high,r*.97)],'dark',.04,14)
  for i in range(7):
   v=i/6;rr=r*(.78+.22*sin(v*pi*.62));loop('bound_willow',cx+.04*high*v,y+.029+v*(high-.037),cz,rr,rr,'brass' if i%3==0 else 'wood',.015)
  for i in range(10):
   a=i*pi/5;k.rod('wicker_stake',[(cx+rr*cos(a),y+yy,cz+rr*sin(a)+.002) for yy,rr in [(0,r*.67),(high*.52,r*.96),(high,r*.97)]],'accent',.008)
  handle(cx,y+high,cz,r*.92)
 def cup(x,y,z):
  k.vessel('birch_bark_cup',x,y,z,[(0,.043),(.022,.056),(.089,.075),(.098,.077)],'face',.05,12)
  loop('cup_binding',x+.001,y+.030,z,.062,.062,'wood',.006)
 def oil(x,y,z,s=1.):
  if room=="facilities":
   from annex_hero_props import build
   build(k,"hurricane",x,y,z,s*(1.20/1.04 if y>.2 else .90/.76),1);return
  for n,m,pr in [('oil_reservoir','brass',[(0,.060),(.019,.1),(.055,.107),(.082,.069)]),('oil_wick_glass','glow',[(.082,.041),(.099,.064),(.17,.089),(.215,.082),(.281,.044)]),('lantern_chimney','dark',[(.28,.051),(.293,.102),(.314,.090),(.35,.030)])]:
   k.vessel(n,x,y,z,[(h*s,r*s) for h,r in pr],m,0.,12)
  for sg in (-1,1):
   k.rod('bent_lantern_guard',[(x+sg*.05*s,y+.04*s,z),(x+sg*.115*s,y+.14*s,z),(x+sg*.086*s,y+.265*s,z),(x+sg*.057*s,y+.303*s,z)],'iron',.010*s)
 def roots(cx,y,z,sg,n=4):
  for i in range(n):
   dx=(i-(n-1)*.5)*.23
   k.rod('twisting_load_bearing_root',[(cx+dx-.32,y+3.81,z+.055*sg),(cx+dx-.18+.21*sin(i*1.71),y+3.3,z+.14*sg),(cx+dx+.14,y+2.67,z+.18*sg),(cx+dx-.055,y+2.03,z+.194*sg),(cx+dx+.04,y+1.25,z+.15*sg),(cx+dx-.06,y+.43,z+.24*sg),(cx+dx-.25,y+.11,z+.41*sg)],'wood' if i%2 else 'dark',.041+(i%3)*.008)
   if i%2==0:
    k.rod('forked_root',[(cx+dx-.05,y+2.02,z+.20*sg),(cx+dx+.20,y+1.73,z+.22*sg),(cx+dx+.41,y+1.29,z+.16*sg)],'moss',.026)
 def stump(x,y,z,ra,high):
  # Irregular flared base with root toes, axe-marked top rings, not a perfect cylinder.
  for i in range(5):
   a=i*pi*2/5;k.rod('root_buttress',[(x+.62*ra*cos(a),y+.51*high,z+.62*ra*sin(a)),(x+.95*ra*cos(a+.07),y+.13*high,z+.95*ra*sin(a+.07)),(x+1.31*ra*cos(a-.09),y+.03,z+1.31*ra*sin(a-.09))],'wood',ra*.13)
  k.vessel('chopped_stump',x,y,z,[(0,ra*.99),(.05,ra*1.10),(.19*high,ra*.90),(.81*high,ra*.77),(high-.036,ra*.84),(high,ra*.79)],'wood',.06,11)
  for rr in (.31,.58,.74):loop('annual_growth_ring',x+high*.06,y+high+.003,z,ra*rr,ra*rr,'brass',.006)
 def stall(x,y,z,sg):
  for dx in (-1.20,1.20):
   k.rod('stall_lashed_post',[(x+dx,y+.02,z+.24*sg),(x+dx*.985,y+.74,z+.21*sg),(x+dx*1.02,y+1.51,z+.22*sg),(x+dx*.99,y+2.22,z+.23*sg)],'dark',.062)
   k.rod('awning_bow',[(x+dx,y+1.91,z+.03*sg),(x+dx*.98,y+2.19,z+.34*sg),(x+dx*.97,y+2.03,z+.83*sg),(x+dx*.96,y+1.89,z+1.08*sg)],'wood',.039)
  for i in range(8):
   a=x-1.30+i*.325;b=a+.336;sag=.035*sin(i*1.9)
   k.sheet('stitched_awning_gore',[[(a,y+2.13,z+.02*sg),(b,y+2.13,z+.02*sg)],[(a,y+2.23+sag,z+.36*sg),(b,y+2.21+sag,z+.36*sg)],[(a,y+2.04+sag,z+.81*sg),(b,y+2.02+sag,z+.81*sg)],[(a,y+1.91,z+1.08*sg),(b,y+1.91,z+1.08*sg)],[(a+.045,y+1.80+sag,z+1.09*sg),(b-.045,y+1.80+sag,z+1.09*sg)]],'cloth' if i%3 else 'moss',.016)
  k.along('vendor_counter',x-1.34,x+1.34,[(y+.70,z+.016*sg),(y+.76,z+.89*sg),(y+.82,z+.94*sg),(y+.855,z+.90*sg),(y+.86,z+.014*sg)],'face',.068)
  for i in range(3):woven(x-.64+.53*i,y+.88,z+.53*sg,.16+.025*(i%2),.20+.04*i)
  oil(x+1.01,y+.88,z+.56*sg,1.13)
  for x0 in (-.74,.47):k.rod('hanging_produce_tie',[(x+x0,y+2.1,z+.12*sg),(x+x0+.04,y+1.72,z+.14*sg)],'brass',.012)
 def catch(x,y,z,sg):
  for j,dx in enumerate((-.41,-.09,.29)):
   k.vessel('smoked_river_catch',x+dx,y+.13*(j%2),z,[(0,.018),(.055,.068),(.17,.103),(.26,.061),(.30,.023)],'accent' if j%2 else 'face',.14,11)
   k.rod('hanging_flax',[(x+dx,z*0+y+.29+.13*(j%2),z),(x+dx-.017,y+.48,z)],'brass',.011)
 if room=='entry':
  roots(2.94,0,-7.59,1,6)
  for dx in (-.56,.54):oil(-3.55+dx,1.075,-2.00,1.)
  woven(-4.44,0,-1.45,.29,.45);woven(-4.45,0,-.96,.21,.33)
  k.rod('counter_hazel_hook',[(-4.52,2.1,-2.05),(-4.26,1.99,-1.92),(-4.2,1.91,-1.78)],'brass',.021)
  for i in range(4):k.vessel('fare_token_stack',-3.78+i*.103,1.064,-2.02,[(0,.033),(.015*(i+1),.033)],'brass',0,10)
  stump(4.05,0,-4.12,.32,.43);stump(4.05,0,-5.51,.29,.39);oil(4.17,0,-6.42,1.41)
  k.rod('guardian_raft_beam',[(3.90,.41,-4.21),(4.04,.43,-4.67),(4.04,.43,-5.40)],'dark',.074)
 elif room=='shaft':
  for i,z in enumerate((5.06,7.81,10.45,13.21,15.46)):
   yy=-6.4*(z-4)/12;sgn=1 if i%2 else -1
   k.rod('woven_bank_stanchion',[(sgn*1.59,yy+.045,z),(sgn*1.55,yy+.79,z+.045),(sgn*1.51,yy+1.04,z+.10)],'wood',.038)
   if i%2==0:oil(sgn*1.68,yy+.20,z+.06,.74)
 elif room=='platform':
  stall(-8.14,Y,15.15,1);catch(-8.05,Y+1.53,15.48,1);roots(-10.63,Y,15.01,1,7)
  for x in (-5.85,-5.05):stump(x,Y,15.88,.27,.39)
  for i,x in enumerate((-.88,.0,.79,1.58)):
   k.along('wooden_sluice_gate',x-.34,x+.35,[(Y-.65,34.19),(Y-.55,34.08),(Y+1.86,34.07),(Y+1.96,34.18)],'wood',.085)
   for yy in (.12,1.46):k.along('forged_gate_band',x-.34,x+.35,[(Y+yy,34.01),(Y+yy+.06,34.03)],'iron',.02)
  for x in (-1.60,2.20):roots(x,Y-.98,34.08,-1,4)
  for z in (15.66,53.42):oil(4.82,Y+.92,z,1.21)
  stump(-6.43,Y,53.30,.64,.73);stump(-7.23,Y,53.02,.29,.39);stump(-5.60,Y,53.05,.26,.38)
  for j in range(3):cup(-6.75+j*.30,Y+.742,53.28+.07*sin(j))
  woven(-5.43,Y,53.50,.27,.32)
 elif room=='facilities':
  # Millkeeper's ledger room: a working gate map, movable level indicators, cleats, route message baskets with their own tools.
  x0=7.65;z=-1.24
  k.along('keeper_workbench',x0-.98,x0+.98,[(.76,z+.06),(.79,z+.58),(.85,z+.64),(.90,z+.55),(.90,z+.05)],'wood',.066)
  for xx in (x0-.81,x0+.82):
   k.rod('supporting_root',[(xx,.035,z+.21),(xx-.03,.36,z+.26),(xx+.015,.79,z+.35)],'dark',.074)
  for i in range(3):
   woven(9.03+i*.56,.025,-.86,.19,.28+.018*i)
  oil(8.15,.924,z+.27,1.04);cup(7.7,.923,z+.34)
  for i in range(3):
   xx=6.9+i*.42;hh=1.48+.12*i
   k.rod('keeper_river_levels',[(xx,1.29,z+.055),(xx+.07,hh,z+.07),(xx+.31,hh+.14,z+.075)],'brass',.020)
   for j in range(3):k.rod('sluice_notch',[(xx+j*.09,hh+j*.037,z+.073),(xx+j*.09+.025,hh+j*.037+.09,z+.078)],'accent',.012)
  for x in (6.38,7.23):roots(x,0,-7.42,1,2)
  woven(10.49,.011,-2.16,.22,.33);oil(7.80,.019,-7.08,.76)
  for i in range(4):k.rod('bundled_broom_willow',[(10.59,1.31,2.88+i*.024),(10.62,.45,2.8+i*.014),(10.49+i*.043,.03,2.75+i*.040)],'wood' if i%2 else 'moss',.014)
