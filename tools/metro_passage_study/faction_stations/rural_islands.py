"""Small islands leave a five metre-wide boarding band: a travelling herbal-tea punt / a working railroad baggage counter.
These are physical, outward-facing objects with distinct silhouettes, not emblems on another rectangular plinth.
"""
from math import sin,cos,pi
def add(k,style):
 X,Z,Y=-5.15,18.87,-6.4
 def P(x,h,z):return X+x,Y+h,Z+z
 def rod(name,pts,ma,r):k.rod(name,[P(*q) for q in pts],ma,r)
 def strip(name,rows,ma,t):k.sheet(name,[[P(*p) for p in row] for row in rows],ma,t)
 def ring(name,c,rad,ma,r,axis='z'):
  x,h,z=c;pts=[(x+rad*cos(i*pi/14),h+rad*sin(i*pi/14),z) if axis=='z' else (x+rad*cos(i*pi/14),h,z+rad*sin(i*pi/14)) for i in range(29)]
  rod(name,pts,ma,r)
 def vessel(name,x,h,z,profile,m,n=12):k.vessel(name,X+x,Y+h,Z+z,profile,m,0.,n)
 def loft(name,x,h,z,layers,m):
  # Station-local XY (front is +z); each section has independently rounded edges.
  sec=[(Y+h+hh,[(X+x+u,-(Z+z+v)) for u,v in layer]) for hh,layer in layers]
  k.emit(name,'loft('+k.fmt(sec)+')',m)
 def corners(w,d,r):
  return [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),(w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]
 def box(n,x,h,z,w,d,height,m):
  loft(n,x,h,z,[(0,corners(w-.015,d-.013,.038)),(.02,corners(w,d,.04)),(height-.015,corners(w,d,.042)),(height,corners(w-.012,d-.013,.038))],m)
 if style=='beaver':
  # Two gnawed spruce trestles carry an entire stitched riverside punt off the wet floor.
  for u in (-.87,.74):
   for j in (-1,1):
    rod('gnawed_boatyard_trestle',[(u-.10,.03,j*.38),(u-.045,.23,j*.28),(u+.03,.45,j*.17),(u+.07,.54,-j*.07)],'wood',.082)
  for sign in (-1,1):
   rows=[]
   for n in range(20):
    t=n/19;a=2*t-1;rise=.42*abs(a)**2.4;w=.06+.48*sin(pi*t)**.70;x=1.65*a
    rows.append([(x,.35+rise,sign*w*.07),(x,.42+rise,sign*w*.44),(x,.59+rise,sign*w*.81),(x,.74+rise,sign*w)])
   strip('bark_tea_punt_planked_side',rows,'face' if sign==1 else 'wood',.036)
   rod('bent_ash_steam_gunwale',[r[-1] for r in rows],'wood',.039)
   # visibly hand-stitched gunwale, anchored through the hull rather than free floating
   for i in range(2,17,2):
    a=rows[i][-1];b=rows[i+1][-2];rod('bent_willow_hull_stitch',[(a[0],a[1]+.007,a[2]+sign*.015),((a[0]+b[0])/2,(a[1]+b[1])/2,(a[2]+b[2])/2+sign*.026),(b[0],b[1],b[2]+sign*.012)],'dark',.013)
  for i in range(7):
   x=-.82+i*.25; w=.36+.085*cos((x+.08)*1.3)
   box('serving_thwart',x,.70,0,.118,w,.066,'wood' if i%2 else 'face')
  # Tall handcrafted willow frame holds a lantern and drying herbs above the kettle.
  rod('hanging_lantern_crook',[(-1.06,.54,-.22),(-1.18,1.14,-.25),(-1.05,1.67,-.23),(-.86,2.01,-.16),(-.50,2.18,-.07),(-.14,2.11,-.05),(.33,1.97,-.12),(.72,1.72,-.30)],'wood',.073)
  rod('fork_of_bough',[(-1.03,1.69,-.23),(-1.22,1.86,-.37),(-1.33,1.99,-.41)],'wood',.041)
  rod('kettle_spout',[(.31,1.05,.08),(.44,1.04,.10),(.56,1.16,.11),(.63,1.27,.13),(.67,1.28,.14)],'brass',.046)
  vessel('charcoal_tea_urn',.12,.765,.068,[(0,.124),(.04,.152),(.10,.145),(.15,.202),(.28,.225),(.39,.187),(.426,.125),(.444,.152),(.466,.156)],'brass',18)
  vessel('urn_cap_and_finial',.12,1.223,.068,[(0,.155),(.025,.147),(.051,.092),(.063,.028),(.092,.020),(.111,.032),(.123,.025)],'dark',12)
  for x in (-.62,-.42,-.22):
   vessel('turned_guest_cup',x,.77,.13,[(0,.038),(.018,.048),(.087,.064),(.105,.068)],'moss',10)
   ring('willow_cup_rim',(x,.874,.13),.060,'face',.007,'y')
  for xx,hh in [(-.47,2.12),(.10,2.02)]:
   rod('lamp_cord',[(xx,hh,-.06),(xx,hh-.11,-.06),(xx+.014,hh-.20,-.06)],'dark',.012)
   h=hh-.53;vessel('kerosene_burner',xx,h,-.06,[(0,.061),(.04,.105),(.081,.095),(.10,.058)],'brass')
   vessel('lit_lantern_bell',xx,h+.1,-.06,[(0,.058),(.028,.089),(.115,.095),(.158,.069),(.18,.059)],'glow')
   vessel('lamp_cowl',xx,h+.275,-.06,[(0,.077),(.035,.104),(.050,.092),(.079,.038)],'iron')
   for sg in (-1,1):rod('oil_lantern_bail',[(xx+sg*.089,h+.049,-.06),(xx+sg*.11,h+.21,-.055),(xx+sg*.088,h+.327,-.05),(xx,h+.34,-.06)],'brass',.012)
 else:
  # Weathered depot trolley inspired by hand-made prewar railroad baggage trucks; ringed wheels, plank bed and a real bent luggage hoop.
  for xx in (-.91,.85):
   rod('trolley_axle',[(xx,.29,-.51),(xx,.29,.51)],'iron',.041)
   for zz in (-.48,.48):
    ring('solid_rubber_trolley_tyre',(xx,.294,zz),.253,'dark',.033)
    ring('bent_cast_wheel_rim',(xx,.294,zz),.217,'iron',.025)
    for i in range(5):
     a=i*2*pi/5;rod('cast_wheel_spoke',[(xx,.294,zz),(xx+.206*cos(a),.294+.206*sin(a),zz)],'brass',.024)
  for j in range(6):
   z=-.43+.170*j;box('loaded_flatbed_ash_plank',0,.405,z,1.27,.078,.115,'wood' if j%2 else 'face')
  rod('arched_handrail_and_grip',[(1.19,.47,-.36),(1.39,.89,-.40),(1.42,1.28,-.35),(1.44,1.38,-.20),(1.44,1.38,.22),(1.42,1.28,.35),(1.39,.89,.40),(1.19,.47,.36)],'accent',.048)
  def case(x,h,z,w,d,H,m):
   box('aged_luggage_shell',x,h,z,w,d,H,m)
   for a in (-.54,.55):
    xx=x+a*w;rod('fitted_leather_baggage_strap',[(xx,h+.03,z+d+.009),(xx,h+H-.029,z+d+.012),(xx,h+H+.012,z+d-.03),(xx,h+H+.012,z-d+.021),(xx,h+H-.024,z-d-.01),(xx,h+.034,z-d-.01)],'dark',.020)
   rod('cantilever_luggage_grip',[(x-.13,h+H+.014,z+.038),(x-.121,h+H+.070,z+.027),(x-.085,h+H+.111,z+.021),(x+.089,h+H+.109,z+.021),(x+.125,h+H+.076,z+.029),(x+.13,h+H+.014,z+.038)],'brass',.018)
  case(-.57,.525,-.044,.57,.37,.45,'accent');case(-.64,.976,-.09,.39,.27,.25,'cloth');case(.32,.525,.01,.27,.32,.50,'wood')
  # Freestanding hand signal and mechanical station clock: different horizon from hanging beaver branches.
  vessel('clock_cast_shoe',-1.62,0,-.52,[(0,.24),(.08,.27),(.13,.21),(.31,.144),(.38,.095)],'iron')
  rod('fluted_clock_standard',[(-1.62,.35,-.52),(-1.62,1.75,-.52),(-1.62,2.01,-.52)],'accent',.058)
  cx,ch,cz=-1.62,2.29,-.52
  # The dial is a stamped, convex, vertical 16-sided plate rather than a texture billboard.
  xy=[(.304*cos(i*2*pi/28),.304*sin(i*2*pi/28)) for i in range(28)]
  k.emit('cast_station_clock_face','loft('+k.fmt([(0,[(u*.89,v*.89) for u,v in xy]),(.023,xy),(.060,xy),(.077,[(u*.95,v*.95) for u,v in xy])])+') | rot(90,0,0) | move'+k.fmt(k.pos(P(cx,ch,cz))),'face')
  ring('antique_clock_bezel',(cx,ch,cz+.076),.308,'brass',.023)
  for i in range(12):
   a=2*pi*i/12;rod('relief_hour_indices',[(cx+.228*sin(a),ch+.228*cos(a),cz+.082),(cx+.27*sin(a),ch+.27*cos(a),cz+.082)],'iron',.009 if i%3 else .015)
  rod('long_clock_hand',[(cx,ch,cz+.087),(cx+.084,ch+.19,cz+.087)],'dark',.012);rod('short_clock_hand',[(cx,ch,cz+.094),(cx-.125,ch+.048,cz+.094)],'dark',.016)
