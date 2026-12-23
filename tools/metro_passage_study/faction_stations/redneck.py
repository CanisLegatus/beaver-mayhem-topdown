"""American mill-town depot: varnished ticket window, copper coffee urn, pie counter, brakeman's workbench, shaft cabling and family baggage."""
from math import sin,cos,pi
def decorate(k,room):
 Y=-6.4
 def lamp(x,y,z,h=1.):
  for n,c,pr in [('conical_enamel_shade','accent',[(0,.204),(.023,.22),(.074,.131),(.156,.044)]),('reading_bulb','glow',[(-.066,.037),(-.036,.063),(.008,.047)]),('ceiling_rose','brass',[(.18,.027),(.46,.018),(.48,.064)])]:
   k.vessel(n,x,y,z,[(yy*h,r*h) for yy,r in pr],c,0,14)
 def thermos(x,y,z):
  k.vessel('coffee_flask',x,y,z,[(0,.067),(.019,.079),(.25,.077),(.273,.057),(.297,.048),(.327,.055)],'accent',.014,13)
  for yy in (.045,.225):k.vessel('flask_steel_band',x,y+yy,z,[(0,.078),(.014,.079)],'brass',.014,13)
 def window(x,y,z,sg):
  for j in range(4):
   xx=x-.83+j*.55
   k.along('ticket_window_mullion',xx-.019,xx+.019,[(y+1.045,z),(y+2.09,z),(y+2.09,z-.04*sg),(y+1.045,z-.04*sg)],'wood',.019)
  for yy in (1.35,1.86,2.03):
   k.along('window_crossbar',x-.94,x+.94,[(y+yy,z),(y+yy+.035,z+.016*sg),(y+yy+.05,z-.025*sg)],'brass',.014)
  for dx in (-.76,.7):
   k.sheet('old_glass',[[(x+dx-.12,y+1.40,z-.026*sg),(x+dx+.12,y+1.40,z-.026*sg)],[(x+dx-.12,y+1.84,z-.026*sg),(x+dx+.12,y+1.84,z-.026*sg)]],'glass',.004)
 def clock(x,y,z,sg,rr=.36):
  for r,b,ma in [(rr,0,'wood'),(rr*.88,.04,'brass'),(rr*.78,.09,'face')]:
   k.rod('turned_clock_bezel',[(x+r*cos(q*pi/14),y+r*sin(q*pi/14),z+b*sg) for q in range(29)],ma,.026 if b else .042)
  for j in range(12):
   a=j*pi/6;k.rod('brass_hour_tick',[(x+rr*.66*sin(a),y+rr*.66*cos(a),z+.12*sg),(x+rr*.76*sin(a),y+rr*.76*cos(a),z+.12*sg)],'brass',.013)
  for dx,h in [(.11,.063),(-.14,.186)]:k.rod('turned_clock_hand',[(x,y,z+.13*sg),(x+dx,y+h,z+.14*sg)],'face',.015)
 def bench(x,y,z,sg,length=1.55):
  for j in range(4):
   zz=z+sg*(.10*j)
   k.along('varnished_bench_slats',x-length*.5,x+length*.5,[(y+.41,zz),(y+.439,zz+.026*sg),(y+.439,zz+.080*sg),(y+.414,zz+.092*sg)],'wood',.035)
  for j in range(3):k.along('scalloped_seat_back',x-length*.50,x+length*.50,[(y+.53+.11*j,z-.032*sg),(y+.56+.11*j,z-.039*sg),(y+.62+.11*j,z-.067*sg)],'wood',.027)
  for xx in (x-length*.36,x+length*.36):
   k.rod('cast_iron_bench_shoe',[(xx,y+.019,z-.015*sg),(xx,y+.21,z+.072*sg),(xx,y+.41,z+.04*sg),(xx,y+.62,z+.02*sg),(xx,y+.81,z-.05*sg)],'iron',.033)
   k.rod('cast_iron_front_foot',[(xx,y+.43,z+.29*sg),(xx+.024,y+.32,z+.17*sg),(xx+.043,y+.09,z+.34*sg),(xx+.062,y+.02,z+.37*sg)],'iron',.033)
 def counter(x,y,z,sg):
  k.along('diner_counter',x-1.11,x+1.09,[(y+.02,z),(y+.02,z+.49*sg),(y+.15,z+.54*sg),(y+.67,z+.51*sg),(y+.78,z+.61*sg),(y+.83,z+.57*sg),(y+.83,z)],'wood',.051)
  k.along('enamel_counter_top',x-1.18,x+1.18,[(y+.80,z-.06*sg),(y+.86,z+.60*sg),(y+.89,z+.63*sg),(y+.903,z+.54*sg),(y+.90,z-.03*sg)],'face',.025)
  xx=x-.68;zz=z+.26*sg
  if room=="facilities":
   from annex_hero_props import build
   build(k,"diner_urn",xx,y+.92,zz,1,sg)
  else:
   k.vessel('coffee_boiler',xx,y+.92,zz,[(0,.11),(.035,.14),(.09,.119),(.137,.151),(.33,.151),(.359,.136),(.384,.132),(.40,.062)],'brass',0,17)
   k.rod('coffee_spigot',[(xx,y+1.12,zz+.14*sg),(xx,y+1.10,zz+.19*sg),(xx,y+1.074,zz+.194*sg)],'iron',.012)
  for j in range(3):
   cx=x-.27+.15*j;k.vessel('stacked_diner_mug',cx,y+.915,zz,[(0,.038),(.018,.049),(.082,.053),(.088,.057)],'face',0,12)
   k.rod('ceramic_cup_handle',[(cx+.044,y+.98,zz),(cx+.081,y+.99,zz),(cx+.083,y+.948,zz),(cx+.045,y+.944,zz)],'face',.009)
  thermos(x+.61,y+.91,zz)
 def trunk(x,y,z,w):
  for j in (0,1):
   k.along('leather_baggage',x-w,x+w,[(y+.011+j*.19,z-.19),(y+.013+j*.19,z+.15),(y+.054+j*.19,z+.21),(y+.153+j*.19,z+.19),(y+.19+j*.19,z+.13),(y+.19+j*.19,z-.14),(y+.15+j*.19,z-.186)],'wood' if not j else 'cloth',.034)
  for i in (-.58,.58):
   k.rod('luggage_reinforcing_strap',[(x+w*i,y+.33,z-.18),(x+w*i,y+.38,z-.11),(x+w*i,y+.38,z+.125),(x+w*i,y+.33,z+.177),(x+w*i,y+.02,z+.18)],'brass',.018)
 def shaft_cables():
  for sg in (-1,1):
   for j in range(3):
    off=j*.10; k.rod('mill_belt_drive',[(sg*2.00,.48+off,4.0),(sg*2.03,-2.70+off,10.),(sg*1.99,-5.93+off,16.)],'iron',.023)
  for z in (5.70,9.3,12.70,15.65):lamp(1.37,3.05-6.4*(z-4)/12,z,.72)
 if room=='entry':
  window(-3.55,0,-2.08,1);clock(1.99,2.30,-7.45,1)
  for x,z in [(0,-2.20),(.96,1.67)]:lamp(x,3.06,z,1.07)
  bench(2.78,0,-7.23,1,2.33);trunk(3.12,0,-6.64,.34);trunk(3.83,0,-6.82,.25)
  thermos(-3.10,1.07,-1.98)
 elif room=='shaft':shaft_cables()
 elif room=='platform':
  counter(-8.3,Y,15.28,1);clock(-8.38,Y+2.22,15.19,1,.41)
  lamp(-8.36,Y+2.42,15.95,1.33);bench(-5.65,Y,15.45,1,1.68);trunk(-5.6,Y,16.20,.30)
  for x in (2.9,5.7):bench(x,Y,53.59,-1,2.02)
  for x in (-6.5,-.67,5.92):lamp(x,Y+3.25,18.3,.96)
  # Large bandsawn timber section reclaimed as an engine-room inventory cabinet behind the track; recessed catches and hanging keys, not a coat of arms.
  for xx in (-5.0,-3.9,-2.8,-1.7,-.6):
   k.along('timber_locker',xx-.44,xx+.44,[(Y-.9,34.21),(Y-.8,34.02),(Y+1.47,34.01),(Y+1.59,34.07),(Y+1.62,34.21)],'wood',.043)
   for yy in (.86,.93,1.0,1.07):k.along('louvers',xx-.25,xx+.23,[(Y+yy,34.00),(Y+yy+.027,33.96),(Y+yy+.046,34.015)],'iron',.012)
   k.rod('locker_latch',[(xx+.30,Y+.56,33.96),(xx+.31,Y+.45,33.91),(xx+.28,Y+.43,33.914)],'brass',.016)
  trunk(-8.44,Y,53.36,.51);trunk(-7.58,Y,53.36,.32)
 elif room=='facilities':
  # Dispatch counter, time clock, actual crew meal break (coffee, mugs and flasks), assigned lockers, working clothes.
  counter(7.36,.0,-1.23,1);clock(7.68,1.99,-1.23,1,.32);bench(6.7,.0,3.54,-1,1.82);trunk(7.75,0,3.49,.28)
  for i in range(3):
   x=9.14+i*.55
   k.along('personnel_lockers',x-.22,x+.22,[(.04,-1.23),(.08,-.98),(1.54,-.97),(1.67,-1.02),(1.68,-1.23)],'accent',.034)
   for yy in (1.21,1.28,1.35):k.along('staff_louver',x-.13,x+.12,[(yy,-.97),(yy+.018,-.942),(yy+.040,-.97)],'iron',.010)
  for x in (6.28,7.23):
   k.vessel('soap_bottle',x+.27,1.091,-7.37,[(0,.035),(.028,.044),(.082,.042),(.10,.019),(.13,.017)],'accent',0.,10)
  for z in (-6.2,-4.2):lamp(10.16,2.56,z,.69)
