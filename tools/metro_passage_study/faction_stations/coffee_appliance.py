"""Kepler K-4: original standalone, free-standing canteen appliance. Local FWD = +Z.
A closed, rounded shell with a REAL aperture between brew head, rear liner, side stiles and drip pan. 
Each assembly stays addressable in the Sculta master; no painted-on cup or false inset."""
from math import cos,sin,pi
def build(f):
 k=f.k
 def shell(name,u,y,d,stations,material):
  secs=[]
  for h,w,dep,rad,shift in stations:
   r=min(rad,w*.47,dep*.47)
   rim=[]
   for xu,zd,ang in [(w/2-r,dep/2-r,0),(-w/2+r,dep/2-r,90),(-w/2+r,-dep/2+r,180),(w/2-r,-dep/2+r,270)]:
    for j in range(4):
     a=(ang+j*30)*pi/180;x,yy,z=f.p(u+xu+r*cos(a),y+h,d+shift+zd+r*sin(a));rim.append((x,-z))
   secs.append((yy,rim))
  k.emit('k4_'+name,'loft('+k.fmt(secs)+')',material)
 def tube(n,pts,m,r):f.line3('k4_'+n,pts,m,r)
 def panel(n,u,v,d,w,h,corner,mat,th=.017):
  # Rounded stamped bezel: lap successive rectangular bands instead of inflating hairline glyphs.
  rr=min(corner,h*.27,w*.20)
  f.strip('k4_'+n,[[(u+xx,v-h*.5+cut,d),(u+xx,v+h*.5-cut,d)] for xx,cut in [(-w/2,rr),(-w/2+rr,0),(w/2-rr,0),(w/2,rr)]],mat,min(th,h*.17,w*.15))
 def band(n,u,v,d,w,h,r,th,mat):f.sub(u,v,d).rim('k4_'+n,w,h,r,th,0,mat)
 def cyl(n,u,v,d,p,m,s=16):k.vessel('k4_'+n,*f.p(u,v,d),p,m,0,s)
 # Steel levelling feet, inset undercut, bent one-piece pedestal, separate access door.
 for u in (-.37,.37):
  for d in (.17,.69):cyl('levelling_foot',u,.012,d,[(0,.045),(.025,.055),(.047,.054),(.06,.029),(.092,.029)],'iron')
 shell('plinth',0,.085,.43,[(0,.79,.51,.070,0),(.07,.88,.57,.07,0),(.13,.92,.59,.07,0)],'dark')
 shell('cabinet',0,.21,.42,[(0,.90,.59,.07,0),(.05,.96,.65,.085,0),(.39,.96,.65,.085,0),(.42,.93,.64,.075,0)],'body')
 panel('service_panel',0,.41,.758,.797,.285,.05,'accent')
 for j in range(5):panel('laser_louver',-.12,.33+j*.037,.779,.42,.015,.006,'dark',.006)
 panel('quarter_turn_latch',.31,.43,.782,.050,.077,.015,'brass')
 # Back occupies only the back 18cm; cavity doors open onto air, NOT a dark slab with props superimposed.
 shell('backbone',0,.62,.19,[(0,.92,.26,.055,0),(.22,.91,.24,.055,0),(.91,.88,.20,.06,0),(1.21,.86,.24,.06,.02)],'iron')
 for u in (-.412,.412):
  shell('pressed_aluminium_stile',u,.60,.44,[(0,.118,.63,.035,0),(.09,.115,.60,.033,0),(.25,.095,.46,.03,-.07),(.53,.090,.40,.03,-.10),(.72,.100,.64,.03,0)],'face')
 shell('top_fairing',0,1.30,.44,[(0,.90,.65,.070,-.005),(.045,.955,.704,.08,0),(.32,.954,.71,.085,0),(.55,.944,.67,.085,-.01),(.65,.89,.61,.087,-.02),(.69,.78,.53,.08,-.03)],'body')
 band('display_rolled_seam',-.12,1.66,.794,.49,.30,.038,.020,'iron')
 panel('black_glass',-.12,1.66,.808,.444,.256,.025,'glass')
 # Original skyline mark plus three ordered coffee-strength bars printed under glass.
 for u,h in [(-.274,.044),(-.237,.073),(-.201,.112)]:
  panel('display_telemetry',u,1.66+h*.5-.055,.834,.018,h,.006,'glow',.003)
 for row,ww in enumerate((.145,.097,.125)):
  panel('display_readout',-.060,1.695-.046*row,.834,ww,.008,.003,'sign',.004)
 panel('contactless_reader',.274,1.69,.795,.142,.206,.026,'dark')
 for j in range(3): f.sub(.275,1.70,.818).line('k4_rf_arc',[(-.01+j*.018,-.042),(.009+j*.018,-.014),(.009+j*.018,.014),(-.01+j*.018,.04)],0,'sign',.006)
 for j,(u,m) in enumerate([(-.27,'sign'),(-.09,'accent'),(.09,'brass')]):
  panel('backlit_menu_key',u,1.429,.791,.115,.057,.015,m,.007)
 shell('diecast_group',-.08,1.25,.57,[(0,.225,.21,.039,0),(.046,.27,.25,.04,0),(.078,.249,.25,.045,0)],'iron')
 for u in (-.128,-.032):
  cyl('brass_spout',u,1.17,.585,[(0,.017),(.016,.022),(.065,.022),(.084,.032)],'brass')
 # Injection-moulded drip tray with individual perforations between real raised slats.
 shell('tray',0,.625,.55,[(0,.78,.41,.038,-.01),(.033,.83,.47,.055,0),(.051,.82,.47,.045,0)],'iron')
 for i in range(14):tube('drip_grille',[(-.332+i*.051,.684,.369),(-.332+i*.051,.688,.73)],'face',.0085)
 # Hollow cup: separately revolved inner wall and rim, not a closed cylinder.
 cup=f.sub(-.08,.693,.58)
 prof=[(.010,.060),(.017,.069),(.039,.071),(.118,.087),(.147,.093),(.153,.093),(.155,.087),(.147,.084),(.051,.062),(.032,.056)]
 ring=[]
 for i in range(21):
  a=i*2*pi/20;ring.append([(r*cos(a),v,r*sin(a)) for v,r in prof])
 for a,b in [(0,10),(10,20)]:cup.strip('k4_reusable_cup_wall',ring[a:b+1],'face',.0028)
 cup.line3('k4_cup_handle',[(.078,.118,0),(.116,.127,0),(.146,.111,0),(.146,.076,0),(.127,.051,0),(.072,.048,0)],'face',.011)
 for u in (-.30,.30):
  panel('head_fastener',u,1.876,.741,.027,.027,.007,'brass',.006)
 # Recessed maker's badge; inlaid K4 letters visible from normal standing distance.
 panel('service_badge',0,1.861,.780,.35,.103,.015,'dark',.014)
 for j,stroke in enumerate([[(-.115,-.031),(-.115,.032)],[(-.112,-.001),(-.064,.032)],[(-.106,.005),(-.061,-.032)],[(.016,.031),(-.016,-.009),(.036,-.009)],[(.024,.031),(.024,-.032)]]):
  f.sub(.004,1.86,.798).line('k4_badge_inlay',stroke,0,'sign',.006)
 for u in (-.35,.35):
  panel('service_latch',u,.44,.786,.035,.092,.008,'iron',.007)
