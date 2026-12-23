"""Portable, separately sourced station assets (metres). No real-time lights or effects.
Defined at local origin, placed by rigid transforms in production; nothing gets fused to an architectural wall."""
from math import sin,cos,pi
def build(k,name,x,y,z,size=1,face=1):
 def pt(a):return (x+a[0]*size,y+a[1]*size,z+face*a[2]*size)
 def rod(n,arr,m,r):k.rod('hero_'+name+'_'+n,[pt(a) for a in arr],m,r*size)
 def surf(n,rows,m,th=.014):k.sheet('hero_'+name+'_'+n,[[pt(a) for a in row] for row in rows],m,th*size)
 def turned(n,u,v,d,prof,m,seg=20):
  k.vessel('hero_'+name+'_'+n,*pt((u,v,d)),[(h*size,r*size) for h,r in prof],m,0,seg)
 def bezel(n,u,v,d,rr,m,rad):
  rod(n,[(u+rr*cos(a*pi/12),v+rr*sin(a*pi/12),d) for a in range(25)],m,rad)
 if name=='hurricane':
  # Hurricane lantern; reservoir seam, external air tubes and bail form the identifiable silhouette.
  turned('fuel_font',0,0,0,[(0,.077),(.009,.110),(.019,.117),(.039,.108),(.054,.114),(.073,.104),(.094,.074),(.104,.067)],'brass')
  turned('knurled_fill_cap',-.062,.081,.034,[(0,.028),(.009,.034),(.026,.034),(.031,.029)],'iron',12)
  turned('burner',0,.091,0,[(0,.062),(.018,.069),(.039,.052),(.047,.046)],'dark')
  turned('wick',0,.136,0,[(0,.026),(.018,.032),(.043,.023),(.083,.012),(.098,.003)],'glow',12)
  # An open wire guard allows light to be seen; no opaque yellow sphere.
  for u in (-1,1):
   rod('cold_blast_air_tube',[(u*.074,.059,-.015),(u*.119,.106,-.020),(u*.126,.214,-.018),(u*.102,.295,-.007),(u*.069,.312,0)],'iron',.016)
   for d in (-1,1):rod('chimney_guard',[(u*.060,.113,d*.016),(u*.067,.149,d*.067),(u*.035,.215,d*.088),(u*.056,.266,d*.059),(u*.076,.288,d*.025)],'brass',.0053)
   rod('wick_key',[(u*.049,.113,.016),(u*.085,.119,.039)],'brass',.008)
  turned('heat_shield',0,.263,0,[(0,.061),(.013,.079),(.020,.087),(.031,.087),(.038,.065),(.049,.058),(.068,.056),(.073,.073),(.083,.069),(.097,.047),(.106,.030)],'iron')
  rod('folding_bail',[(-.106,.266,0),(-.143,.345,0),(-.129,.419,0),(-.068,.461,0),(.017,.475,0),(.093,.452,0),(.143,.402,0),(.144,.331,0),(.106,.266,0)],'dark',.006)
 elif name=='diner_urn':
  # Commercial urn, spun copper belly; two heat-isolated handles, pressure dial and removable lid.
  turned('heater_foot',0,0,0,[(0,.118),(.012,.139),(.030,.145),(.055,.14),(.067,.119),(.080,.121)],'iron')
  turned('copper_tank',0,.068,0,[(0,.115),(.032,.153),(.071,.164),(.211,.162),(.275,.16),(.287,.168),(.299,.163)],'brass',24)
  turned('porcelain_lid',0,.366,0,[(0,.167),(.012,.17),(.024,.158),(.043,.113),(.052,.055)],'face')
  turned('lid_knob',0,.418,0,[(0,.021),(.013,.024),(.024,.034),(.038,.030),(.045,.018)],'wood',14)
  for s in (-1,1):
   rod('grip_stanchion',[(s*.146,.317,.045),(s*.19,.314,.054),(s*.206,.284,.054),(s*.202,.242,.050),(s*.164,.238,.048)],'iron',.009)
   rod('handle_grip',[(s*.204,.252,.047),(s*.206,.29,.052)],'wood',.018)
  rod('valve_body',[(0,.183,.141),(0,.184,.198),(0,.168,.218),(0,.135,.220)],'brass',.018)
  rod('tap_toggle',[(0,.183,.190),(0,.221,.199),(.043,.249,.197)],'dark',.009)
  bezel('pressure_dial_rim',.045,.298,.153,.036,'iron',.007)
  surf('ivory_gauge_face',[[(-.003,.279,.155),(.076,.279,.155)],[(.010,.317,.155),(.064,.317,.155)]],'face',.003)
  rod('dial_needle',[(.043,.292,.161),(.058,.310,.162)],'dark',.003)
 elif name=='quill':
  # Handcut writing implement in a stoppered cut-glass black-ink pot; feather barbs are one tapering pennant mesh, not a spike.
  turned('ink_bottle',0,0,0,[(0,.076),(.012,.082),(.025,.083),(.079,.078),(.103,.061),(.108,.039),(.134,.039),(.138,.047),(.154,.045)],'glass',8)
  turned('ink_lip',0,.145,0,[(0,.046),(.010,.049),(.014,.042)],'brass',12)
  rod('feather_rachis',[(.005,.147,.002),(.030,.236,.009),(.079,.33,.017),(.142,.419,.03),(.200,.484,.038)],'brass',.0043)
  surf('split_vane',[[ (u-w*.7,v+.012*w/.04,d),(u,v,d+.005),(u+w,v-.024*w/.04,d) ] for u,v,d,w in [(.038,.25,.011,.003),(.06,.301,.014,.028),(.084,.340,.019,.036),(.111,.375,.022,.030),(.13,.402,.026,.037),(.149,.429,.030,.023),(.171,.454,.033,.019),(.196,.479,.038,.002)]],'sign',.004)
  for j in range(5):
   u=.068+j*.021;v=.317+j*.03
   rod('barb_mark',[(u-.014,v+.012,.023+.003*j),(u,v,.025+.003*j),(u+.017,v-.008,.023+.003*j)],'iron',.0028)
 elif name=='yard_cart':
  # Damaged municipal collection cart. Real tapering three-height basket; dent limited to front right.
  for u in (-.40,.40):
   for d in (-.24,.24):
    bend=.085 if u>0 and d<0 else 0
    rod('caster_fork',[(u,.29,d),(u-bend*.38,.189,d+.019),(u-bend,.132,d+.052)],'metal',.024)
    r=.080 if not bend else .066;uu=u-bend
    for side in (-1,1):rod('rim_and_tyrewall',[(uu+side*.021,.093+r*cos(a*pi/10),d+.035+r*sin(a*pi/10)) for a in range(21)],'iron',.016)
    rod('wheel_axle',[(uu-.041,.093,d+.035),(uu+.041,.093,d+.035)],'metal',.016)
  for d in (-.23,.23):rod('underframe',[(-.40,.20,d),(-.43,.238,d),(.37,.247,d),(.41,.211,d)],'iron',.020)
  for h,ra in [(.251,.76),(.40,.85),(.56,.94),(.69,1)]:
   rod('basket_band',[(ra*u,h+delta,ra*d) for u,d,delta in [(-.47,-.29,0),(.34,-.29,0),(.48,-.205,-.054),(.46,.29,-.035),(-.47,.29,0),(-.47,-.29,0)]],'metal',.012)
  for j in range(13):
   u=-.44+j*.071
   rod('folded_wire',[(u,.68,-.28),(.78*u,.25,-.219),(.78*u,.25,.21),(u,.68,.28)],'metal',.006)
  for s in (-1,1):
   rod('handle_stanchion',[(s*.39,.27,-.23),(s*.43,.69,-.27),(s*.43,.80,-.39),(s*.39,.85,-.44)],'metal',.022)
  rod('scuffed_handle',[(-.42,.85,-.44),(-.34,.855,-.445),(.34,.855,-.445),(.42,.85,-.44)],'paint',.027)
  surf('old_enamel_id_plate',[[(-.16,.45,.273),(.16,.45,.273)],[(-.17,.57,.287),(.15,.55,.287)]],'paint',.012)
  for u in (-.115,-.056,.018,.083):rod('serial_mark',[(u,.474,.286),(u-.009,.518,.292)],'debris',.005)
