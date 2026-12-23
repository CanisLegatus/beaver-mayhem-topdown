# Accompany actual work performed in each staff room. Do not scatter props down paths.
def keeper():
 beaver()
 # Keeper's travelling lunch on the open corner; two river fish with flat fins not generic blobs.
 for i in range(2):
  x=7.03;z=-.972+.083*i
  for s in (-1,1):
   rows=[]
   for dx,rr in [(-.201,.008),(-.143,.029),(-.081,.033),(.019,.032),(.089,.018),(.130,.009)]:
    rows.append([(x+dx,.963+.003*i+dy,z+s*rr*cos(dy/.035*1.35)) for dy in (-.032,-.018,.0,.016,.028)])
   k.sheet('smoked_river_trout',rows,'ochre',.003)
  k.sheet('forked_fish_tail',[[(x+.112,.960,z-.008),(x+.112,.966,z+.008)],[(x+.173,.950,z-.027),(x+.158,.979,z+.024)]],'honey',.002)
 # Wrapped birch-bark flask, stopped with hardwood and held inside a laced sheath.
 x=8.04;z=-1.
 lathe('keeper_water_flask',x,.91,z,[(0,.054),(.026,.078),(.199,.083),(.248,.062),(.265,.038),(.289,.039)],'honey',22)
 for i in range(3):lathe('wrapped_birch_band',x,.955+.056*i,z,[(0,.084),(.018,.083)],'cream',22)
 lathe('whittled_flask_stopper',x,1.197,z,[(0,.029),(.043,.024),(.058,.034)],'ebony',12)
 rod('buckskin_flask_loop',[(x+.032,1.17,z),(x+.123,1.21,z-.008),(x+.139,1.172,z),(x+.096,1.104,z)],'walnut',.008)
 # Tall handwoven fishing creel sits BELOW the desk and is visually useful at player height.
 x=8.08;z=-.96
 lathe('bent_ash_creel',x,.035,z,[(0,.12),(.04,.17),(.257,.188),(.311,.158),(.319,.155)],'walnut',22)
 for i in range(7):
  y=.092+i*.031;r=.168+(.019 if i in (3,4,5) else .012)
  rod('creel_hoop',[(x+r*cos(j*pi/14),y,z+r*sin(j*pi/14)) for j in range(29)],'honey',.006)
 for i in range(14):
  a=i*2*pi/14;rod('willow_stave',[(x+r*cos(a+off),y,z+r*sin(a+off)) for r,y,off in [(.15,.06,0),(.184,.19,.09),(.165,.318,.04)]],'cream' if i%4==0 else 'honey',.005)
def lunchroom():
 redneck()
 # Worker's red checked coat hung on the right woodshop locker; sleeves bent down instead of straight posts.
 x=10.12;z=-.91
 rows=[]
 for h,w,d in [(0,.143,.045),(.10,.146,.039),(.233,.125,.043),(.32,.147,.036),(.374,.049,.015)]:
  rows.append([(x+w*u,1.225+h+.010*sin(u*6),z+d*cos(u*6)*.28) for u in (-1,-.75,-.5,-.25,0,.25,.5,.75,1)])
 k.sheet('folded_check_coat',rows,'wine',.016)
 for h in (.06,.11,.21,.27):
  rod('woven_horizontal_check',[(x+w,1.225+h+.006*cos(24*w),z+.006) for w in (-.134,-.086,-.041,0,.041,.086,.134)],'ebony',.003)
 for s in (-1,1):
  rod('work_jacket_sleeve',[(x+s*.127,1.55,z),(x+s*.173,1.50,z+.016),(x+s*.156,1.437,z+.028),(x+s*.19,1.345,z+.021)],'wine',.029)
  rod('folded_collar',[(x+s*.005,1.53,z+.02),(x+s*.053,1.59,z-.004),(x+s*.079,1.546,z+.012)],'honey',.009)
 # Tall vacuum flask and drinking lid belonging to switch crew.
 x=7.88;z=-1.05
 lathe('thermos_ribbed_body',x,.91,z,[(0,.062),(.018,.076),(.299,.073),(.318,.065),(.334,.044),(.352,.042)],'ink',22)
 for h in (.024,.062,.27):lathe('chromed_thermos_band',x,.91+h,z,[(0,.075),(.013,.076)],'steel',22)
 lathe('fluted_screw_cap',x,1.231,z,[(0,.069),(.011,.074),(.079,.067),(.086,.060)],'ivory',20)
 cup(x-.172,.927,z+.051,.75)
def spaceward():
 spacex()
 # Transparent glass would cost an alpha pass; analog instrument includes the actual scale, indicator and swept cable.
 for j in range(2):
  x=6.56+j*.72;y=2.14;z=-.92
  profile('oxygen_regulator_rack',x,y-.15,z,[(0,.46,.115,.04),(.028,.481,.14,.054),(.236,.476,.14,.05),(.265,.442,.127,.046)],'ivory')
  for i in range(2):
   cx=x-.112+i*.23
   for a in range(0,32,4):
    def circle(r,v,t):(None)
    k.sheet('regulator_dial_face',[[(cx+r*cos(t*pi/16),y+r*sin(t*pi/16),z+.077) for t in range(a,a+5)] for r in (.005,.077)],'ink',.001)
   rod('anodized_valve_ring',[(cx+.078*cos(t*pi/16),y+.078*sin(t*pi/16),z+.081) for t in range(33)],'steel',.006)
   for t in range(8):
    a=pi*.2+t*.30;rod('pressure_tick',[(cx+.053*cos(a),y+.053*sin(a),z+.084),(cx+.065*cos(a),y+.065*sin(a),z+.084)],'ivory',.002)
   rod('gauge_needle',[(cx-.007,y-.009,z+.085),(cx+.044-i*.063,y+.041,z+.085)],'ochre',.003)
  rod('armoured_service_hose',[(x-.13,y-.134,z+.061),(x-.14,y-.207,z+.084),(x-.08,y-.279,z+.109),(x+.065,y-.297,z+.112),(x+.139,y-.249,z+.096),(x+.135,y-.155,z+.064)],'ebony',.011)
def scriptorium():
 outcast()
 # Tabletop reading lamp: trefoil brass stand, three narrow coloured panes and punched copper cap.
 x=7.54;y=.851;z=3.41
 lathe('ribbed_chapel_lamp_foot',x,y,z,[(0,.083),(.018,.095),(.034,.091),(.049,.051),(.063,.056),(.081,.031),(.202,.021),(.219,.048)],'brass',20)
 for n in range(6):
  def shape(r,h,i):a=(n*2+i)*pi/6;return (x+r*cos(a),y+h,z+r*sin(a))
  k.sheet('cathedral_lantern_pane',[[shape(r,h,i) for i in (0,1,2)] for r,h in [(.067,.20),(.089,.243),(.079,.337),(.042,.376)]],'wine' if n%2 else 'cream',.004)
  rod('cathedral_leading',[shape(r,h,0) for r,h in [(.067,.2),(.089,.243),(.079,.337),(.042,.376)]],'brass',.004)
 lathe('church_lantern_cap',x,y+.365,z,[(0,.059),(.015,.05),(.049,.015),(.064,.008)],'ebony',12)
 for i in range(3):
  cx=x-.16-.036*i;cz=z-.172+.013*i
  lathe('pooled_wax',cx,.852,cz,[(0,.041),(.009,.051),(.014,.036)],'ochre',12)
def nightrepair():
 neutral()
 # Long spanner rack and coiled red service lead occupy a dead wall behind the trolley.
 x=6.77;y=1.09;z=3.55
 profile('wet_wall_fitter_board',x,y,z,[(0,.88,.045,.02),(.021,.91,.05,.024),(.33,.90,.048,.025),(.362,.855,.045,.025)],'walnut')
 for i in range(5):
  xx=x-.349+.148*i;len_=.16+.03*(i%3)
  rod('fitted_box_spanner',[(xx,1.28,z-.044),(xx+.008,1.22,z-.048),(xx-.012,1.28-len_,z-.047)],'steel',.009)
  rod('open_spanner_jaw',[(xx-.031,1.33,z-.05),(xx-.03,1.293,z-.05),(xx,1.271,z-.05),(xx+.032,1.301,z-.05),(xx+.029,1.331,z-.05)],'steel',.007)
  rod('rusted_hanging_nail',[(xx,1.298,z-.02),(xx,1.298,z-.058),(xx,1.308,z-.06)],'ochre',.004)
 x=7.10;z=3.06
 for i in range(3):
  rod('coiled_appliance_cable',[(x+(.17+.017*i)*cos(j*pi/12),.036+.012*i+.011*sin(2*j*pi/12),z+(.11+.016*i)*sin(j*pi/12)) for j in range(25)],'wine',.009)
 rod('loose_service_tail',[(x+.17,.041,z),(x+.24,.035,z-.04),(x+.271,.023,z-.132),(x+.338,.012,z-.153)],'wine',.009)
 slab('old_bakelite_connector',x+.346,.006,z-.168,.039,.069,.028,'ebony',.007)
for village,c in [('beaver',keeper),('redneck',lunchroom),('spacex',spaceward),('outcast',scriptorium),('neutral',nightrepair)]:models['annex_'+village]=c
