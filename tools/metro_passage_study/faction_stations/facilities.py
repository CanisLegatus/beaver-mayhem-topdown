"""Common fitted and moving parts. The leaf unit's pivot is the actual hinge, not mesh centre.
All fixed models built in station-world metres; no LOD or asset may reduce signed-off door dimensions.
"""
from math import sin,cos,pi
doors=[
 ('wc',5.05,-4.35,1.18,2.2),('staff',5.05,.95,1.18,2.2),('cubicle_a',8.03,-6.15,.85,1.87),
 ('cubicle_b',8.03,-4.20,.85,1.87),('janitor',8.75,2.35,.86,2.07)]
def wall(k,x,z0,z1,h,mat,y=0):
 if z1-z0>.008:k.across('room_side_wall',z0,z1,[(x,y),(x+.012,y+h*.34),(x,y+h)],mat,.073)
def opening(k,x,z0,z1,h,src,mat):
 holes=sorted((z-w/2,z+w/2,H) for _,X,z,w,H in src if abs(X-x)<.0001)
 pos=z0
 for a,b,hi in holes:
  wall(k,x,pos,a,h,mat);wall(k,x,a,b,h-hi,mat,hi)
  for z in (a-.018,b+.018):
   k.along('door_reveal_jamb',x-.09,x+.095,[(0,z),(0,z+.022),(hi+.027,z+.022),(hi+.027,z)],'wood' if k.STYLE=='beaver' else 'iron',.033)
  wall(k,x-.045,a-.05,b+.05,.064,'brass' if k.STYLE=='spacex' else 'wood',hi+.01)
  pos=b
 wall(k,x,pos,z1,h,mat)
def collar(k,m):
 # The street vestibule and inner blind turn intersect in depth. Integral reveals fill their 20 mm diagonal seam without narrowing the walk opening.
 k.along('door_lintel_rebated_soffit',-1.10,1.10,[(2.275,-7.59),(2.275,-7.92),(2.46,-7.96),(2.48,-7.59)],m,.031)
 for side in (-1,1):
  x=side*1.034
  k.across('door_reveal_jamb_return',-7.94,-7.58,[(x-.051*side,.0),(x-.051*side,2.38),(x+.065*side,2.41)],m,.032)
def entry(k):
 k.along('room_floor',-5.06,5.06,[(-.07,-7.68),(-.04,-7.63),(-.04,3.98),(-.07,4.04)],'dark',.10)
 k.along('room_roof',-5.06,5.06,[(3.80,-7.68),(3.86,-7.47),(3.86,3.79),(3.80,4.04)],'body',.11)
 wall(k,-5.06,-7.68,4.03,3.85,'face');opening(k,5.05,-7.68,4.03,3.85,doors[:2],'wood' if k.STYLE=='beaver' else 'body')
def leaf(k,key,w,h):
 craft=k.STYLE;is_stall=key.startswith('cubicle');base='wood' if craft in ('beaver','redneck') else 'iron' if craft=='outcast' else 'face'
 bottom=.155 if is_stall else .035
 # Panel thickness ~52mm; z .026..w-.036 leaves an actual gap at the latch when closed.
 z0=.030;z1=w-.040
 k.across('physical_door_outer_leaf',z0,z1,[(0,bottom),(.014,bottom+.024),(.032,bottom+.058),(.032,h-.078),(.014,h-.031),(0,h-.022),(-.022,h-.026),(-.028,bottom+.029)],base,.026)
 n=4 if craft=='beaver' else 2 if craft=='redneck' else 1
 for side in (-1,1):
  x=side*.056
  if craft=='beaver':
   for j in range(4):
    a=z0+(z1-z0)*j/4+.007;b=z0+(z1-z0)*(j+1)/4-.007
    k.across('pegged_split_panel',a,b,[(x-.005*side,bottom+.12),(x+.016*side,bottom+.15),(x+.022*side,h-.15),(x,h-.11)],'face' if j==2 else 'wood',.013)
   for yy in (bottom+.29,h-.26):k.rod('cross_lashing',[(x+.031*side,yy,.12),(x+.043*side,yy+.018,w*.46),(x+.027*side,yy+.008,w-.11)],'brass',.020)
  elif craft=='redneck':
   for j in range(2):
    lo=bottom+.17+j*.80;hi=min(h-.16,lo+.60)
    if hi>lo+.1:k.across('raised_wood_field',.13,w-.14,[(x,lo),(x+.025*side,lo+.034),(x+.031*side,hi-.036),(x,hi)],'wood' if not is_stall else 'accent',.014)
  elif craft=='spacex':
   k.across('clipped_capsule_inset',.14,w-.12,[(x,bottom+.17),(x+.018*side,bottom+.29),(x+.028*side,h-.32),(x,h-.18)],'accent',.015)
   k.across('latch_ID_strip',w-.17,w-.125,[(x+.031*side,h-1.10),(x+.036*side,h-.42)],'glow',.008)
  elif craft=='outcast':
   k.rod('pointed_door_arch',[(x+.021*side,.45,.13),(x+.021*side,h-.60,.13),(x+.025*side,h-.37,w*.32),(x+.028*side,h-.22,w*.50),(x+.025*side,h-.36,w*.68),(x+.02*side,h-.6,w-.13),(x+.021*side,.43,w-.13)],'brass',.018)
  else:
   k.across('scarred_kickplate',.09,w-.07,[(x,bottom+.11),(x+.008*side,bottom+.34)],'iron',.011)
  y=1.0;z=w-.128
  k.rod('lever_rose',[(x,y,z),(x+.022*side,y,z)],'brass',.039)
  k.rod('crooked_door_lever',[(x+.018*side,y,z),(x+.074*side,y,z),(x+.091*side,y+.016,z-.053),(x+.087*side,y+.016,z-.135)],'brass',.017)
  if is_stall:
   k.across('occupied_slider',w-.24,w-.145,[(x+.01*side,1.15),(x+.018*side,1.176)],'accent',.012)
 for yy in (bottom+.25,h-.28):
  k.rod('hinge_barrel',[(0,yy-.087,.027),(0,yy+.091,.027)],'iron',.028)
def build(k):
 s=k.STYLE
 facing='wood' if s=='beaver' else 'body';plinth='wood' if s=='beaver' else 'face';metal='brass' if s in ('beaver','outcast') else 'iron'
 for z0,z1 in [(-7.48,-1.34),(-1.34,3.88)]:
  k.along('facility_floor',5.052,10.96,[(-.024,z0),(-.006,z0+.05),(-.006,z1-.05),(-.024,z1)],plinth,.11)
  k.along('facility_ceiling',5.025,10.99,[(2.98,z0),(3.10,z0+.18),(3.10,z1-.18),(2.98,z1)],facing,.12)
  wall(k,10.94,z0,z1,3.10,facing)
 for z in (-7.48,-1.34,3.88):
  k.along('room_endwall',5.05,10.95,[(0,z),(1.2,z-.025),(3.10,z)],facing,.085)
 for z in (-7.46,-5.17,-3.15):
  k.along('cubicle_partition',8.03,10.91,[(.12,z),(.23,z+.014),(1.95,z+.014),(1.99,z)],plinth,.055)
 opening(k,8.03,-7.46,-3.15,1.99,doors[2:4],plinth)
 k.along('facility_cleaner_divider',8.75,10.94,[(0,1.58),(2.50,1.58),(2.53,1.60)],plinth,.06)
 opening(k,8.75,1.58,3.87,2.53,doors[4:],plinth)
 def line(n,pts,ma='iron',r=.016):k.rod(n,pts,ma,r)
 def hoop(n,x,y,z,rx,rz,m,r=.012):line(n,[(x+rx*cos(i*pi/10),y,z+rz*sin(i*pi/10)) for i in range(21)],m,r)
 def basin(x,y,z,rx,rz,m,kind):
  shapes=[(-.36,.40),(-.22,.58),(-.095,.92),(0,1.0),(.025,.96)] if kind=='sink' else [(-.41,.51),(-.33,.48),(-.19,.47),(-.095,.76),(-.035,.95),(0,1.)]
  sec=[]
  for dh,r in shapes:sec.append((y+dh,[(x+rx*r*cos(q*pi/10),-(z+rz*r*sin(q*pi/10))) for q in range(20)]))
  k.emit('carved_basin' if kind=='sink' else 'sanitary_bowl','loft('+k.fmt(sec)+')',m)
  # Cavity reads as its depressed inner surface and three rings, not a featureless cylinder.
  for q,(rr,mm) in enumerate(((.86,m),(.68,'dark'),(.43,'glass'))):
   k.vessel('basin_shadow_floor',x,y+.01+q*.004,z,[(0,rx*rr),(.004,rx*rr*.96)],mm,0,18)
  hoop('rolled_basin_lip',x,y+.032,z,rx*.93,rz*.93,m,.016)
 for j,z in enumerate((-6.19,-4.22)):
  x=10.12;material='wood' if s=='beaver' else 'face'
  basin(x,.446,z,.288,.238,material,'toilet')
  k.across('cistern',z-.235,z+.235,[(10.52,.40),(10.53,.81),(10.58,.85),(10.84,.85),(10.87,.42)],material,.032)
  line('flush_chain',[(10.63,.88,z+.18),(10.59,1.29,z+.18),(10.61,1.62,z+.17)],metal,.009)
  line('manual_flush',[(10.59,.865,z),(10.52,.88,z+.064)],metal,.012)
  line('paper_roll_bracket',[(9.39,.74,z-.76),(9.39,.74,z-.69),(9.55,.74,z-.69)],metal)
  line('toilet_paper',[(9.4,.74,z-.69),(9.53,.74,z-.69)],'face',.066)
  k.sheet('paper_tail',[[(9.40,.73,z-.63),(9.51,.73,z-.63)],[(9.404,.645,z-.618),(9.50,.628,z-.613)]],'face',.006)
  line('coat_hook',[(8.68,1.58,z-.87),(8.68,1.56,z-.82),(8.68,1.62,z-.79)],metal,.014)
 for x in (6.28,7.23):
  basin(x,.85,-7.12,.294,.206,'wood' if s=='beaver' else 'face','sink')
  line('arched_tap',[(x,.85,-7.35),(x,1.01,-7.36),(x,1.055,-7.31),(x,1.055,-7.23),(x,1.018,-7.20)],metal,.022)
  line('p_trap',[(x,.53,-7.12),(x,.42,-7.12),(x,.37,-7.18),(x,.39,-7.26),(x,.48,-7.29),(x,.48,-7.44)],metal,.028)
  k.along('backed_mirror',x-.3,x+.3,[(1.08,-7.41),(1.12,-7.39),(1.78,-7.39),(1.82,-7.41)],'glass',.027)
  k.along('mirror_shelf',x-.34,x+.34,[(1.06,-7.4),(1.075,-7.315),(1.084,-7.316)],'wood' if s=='beaver' else 'iron',.015)
 for z in (-6.2,-4.2,-2.36,2.38):
  for xx in (7.12,9.81):
   k.along('facility_fixture',xx-.25,xx+.25,[(2.83,z-.075),(2.93,z-.10),(2.975,z+.08),(2.88,z+.09)],metal,.023)
   line('lamp_strip',[(xx-.207,2.84,z),(xx+.211,2.84,z)],'glow',.022)
 # Daily work items: visibly used and stored, never in the door's swing path.
 for j in range(3):
  z=3.10+.18*j;line('mop_shaft',[(10.60,.14,z-.13),(10.69,.67,z),(10.70,1.45,z+.023)],'wood',.022)
  for q in range(4):line('mop_tassel',[(10.60,.16,z-.13),(10.54+q*.031,.075,z-.12),(10.49+q*.063,.025,z-.08)],'cloth',.011)
 for z in (1.95,2.47):
  k.vessel('utility_pail',10.47,.012,z,[(0,.098),(.031,.105),(.205,.143),(.231,.147),(.243,.15)],metal,0,13)
  line('pail_handle',[(10.33,.237,z),(10.39,.34,z),(10.46,.38,z),(10.54,.35,z),(10.61,.24,z)],metal,.009)
 for yy in (.46,.94,1.42):
  k.along('utility_shelf',9.4,10.79,[(yy,3.50),(yy+.025,3.42),(yy+.069,3.41),(yy+.08,3.82)],'wood' if s in ('beaver','redneck') else 'iron',.025)
  for j in range(4):
   x=9.6+.30*j
   k.vessel('powder_tin',x,yy+.087,3.62,[(0,.047),(.028,.075),(.17,.067),(.193,.041),(.208,.039)],'accent' if j%2 else 'cloth',.023,10)
 for z in (-2.43,-1.95):
  k.across('towel_stand',z-.13,z+.13,[(10.79,.67),(10.79,.88),(10.86,.94)],'wood' if s=='beaver' else 'accent',.021)
  k.sheet('folded_towel',[[(10.73,1.05,z-.16),(10.73,1.05,z+.16)],[(10.68,.92,z-.17),(10.68,.92,z+.17)],[(10.69,.67,z-.15),(10.69,.70,z+.16)]],'cloth',.008)
