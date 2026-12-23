# Pressed shells under upholstery; unbroken aisle and old collision envelope.
def transit_row(n=4):
 w=.67*n
 profile('underseat_plinth',0,.01,0,[(0,w-.22,.43,.045),(.10,w-.17,.46,.05),(.26,w-.15,.47,.06),(.325,w-.08,.49,.06)],'ebony')
 for i in range(n):
  x=(i-(n-1)*.5)*.67
  # No thin coincident laminates. Separate one-piece cushion and raked squab by a real expansion gap.
  def shifted(id,levels,material):
   sections=[(h,[(x+dx,-oz-dz) for dx,dz in poly(w,d,r,5)][::-1]) for h,w,d,r,oz in levels]
   k.emit(id,'loft('+k.fmt(sections)+')',material)
  shifted('bench_shell_seat',[(.361,.599,.483,.038,.025),(.375,.642,.528,.047,.03),(.402,.647,.532,.048,.03),(.414,.63,.513,.047,.028)],'walnut')
  shifted('bench_upholstery_seat',[(.406,.604,.493,.050,.039),(.433,.626,.504,.060,.04),(.478,.627,.50,.062,.043),(.499,.605,.480,.065,.044),(.505,.565,.435,.064,.043)],'wine')
  shifted('bench_shell_back',[(.456,.58,.063,.017,-.244),(.498,.638,.076,.02,-.25),(1.067,.636,.083,.024,-.299),(1.139,.623,.082,.026,-.301),(1.162,.568,.072,.026,-.299)],'walnut')
  shifted('bench_upholstery_back',[(.515,.552,.060,.024,-.189),(.543,.608,.084,.032,-.190),(.714,.618,.103,.038,-.197),(1.004,.604,.091,.034,-.226),(1.108,.591,.085,.032,-.239),(1.132,.540,.073,.03,-.246)],'wine')
  for e in [-1,1]:
   rod('velour_edge_welt',[(x+e*.29,.496,.248),(x+e*.300,.489,.16),(x+e*.298,.489,-.061),(x+e*.285,.49,-.164)],'honey',.004)
def cuekit():
 for x in (-.43,.43):
  profile('routed_backboard',x,.13,0,[(0,.073,.06,.021),(.06,.099,.085,.023),(1.38,.096,.073,.023),(1.49,.069,.061,.021)],'walnut')
 for y in (.22,1.27):
  profile('incised_cue_ledge',0,y,0,[(0,.86,.12,.038),(.034,.931,.164,.042),(.062,.945,.17,.041)],'honey')
 for i in range(6):
  x=-.365+i*.146
  lathe('ferruled_club_cue',x,.284,.054,[(0,.018),(.021,.017),(.036,.015),(.42,.014),(.52,.013),(1.15,.007),(1.32,.006)],'honey',12)
  lathe('ebonised_cue_grip',x,.295,.054,[(0,.017),(.065,.0175),(.34,.0148),(.385,.014)],'ebony' if i%2 else 'wine',12)
  lathe('inlaid_mother_of_pearl_band',x,.656,.054,[(0,.015),(.018,.0148)],'ivory',12)
  lathe('chalked_leather_tip',x,1.598,.054,[(0,.007),(.013,.006)],'ink',10)
 for x in (-.33,.33):
  rod('forged_wall_bracket',[(x,.13,-.014),(x,.15,.02),(x,.28,.11)],'brass',.011)
def club_base():
 for x in (-.64,.64):
  for z in (-1.26,1.26):leg(x,z,.734,.98)
 for x in (-.64,.64):
  profile('moulded_long_apron',x,.61,0,[(0,.092,2.51,.02),(.032,.122,2.56,.024),(.068,.109,2.56,.024),(.125,.138,2.59,.025)],'walnut')
def card_club():
 # Lap-bound tournament book with leather spines, chess clock, two brass winds and printed paper pad.
 book(-.19,0,0,.375,.235,.06,'wine')
 for i in (-1,1):
  x=.22+.093*i
  lathe('clock_push_stem',x,.197,.016,[(0,.009),(.02,.009),(.022,.016),(.034,.015)],'brass')
 profile('bakelite_chess_clock',.22,.012,0,[(0,.41,.141,.029),(.033,.433,.15,.03),(.156,.408,.143,.029),(.187,.351,.117,.026)],'walnut')
 for side in (-1,1):
  cx=.22+.105*side
  # Dial and bezel in XY, cylinder axis pointing towards front.
  pts=[[(cx+r*cos(2*pi*j/32),.112+r*sin(2*pi*j/32),z) for j in range(33)] for r,z in [(.065,.077),(.070,.083),(.067,.092),(.059,.092)]]
  for j in range(0,32,4):k.sheet('clock_bezel',[row[j:j+5] for row in pts],'brass',.0006)
  for a in range(0,32,4):k.sheet('ivory_dial',[[ (cx+.059*cos(2*pi*j/32)*r,.112+.059*sin(2*pi*j/32)*r,.091) for j in range(a,a+5)] for r in (.03,1.)],'ivory',.0005)
  for t in range(12):
   a=t*pi/6;rod('minute_index',[(cx+.048*cos(a),.112+.048*sin(a),.094),(cx+.055*cos(a),.112+.055*sin(a),.094)],'ebony',.0016)
  rod('black_clock_hands',[(cx-.026,.137,.095),(cx,.112,.095),(cx+.028*side,.093,.095)],'ink',.002)
models.update({'carriage_seats':transit_row,'cue_rack':cuekit,'pool_base':club_base,'chess_clock':card_club})
def go_bowls():
 for side in (-1,1):
  x=side*1.206;z=.45*side
  # Polished kaya bowl, open mouth rather than a solid flat cap. Stone stock sits inside the rim.
  lathe('kaya_bowl_foot',x,.0,z,[(0,.073),(.018,.087),(.033,.073)],'walnut',20)
  p=[(.027,.056),(.046,.103),(.091,.141),(.157,.153),(.198,.139),(.201,.132),(.181,.133),(.146,.139),(.105,.129),(.064,.091),(.049,.051)]
  # One closed-turn native lathe with continuous normals. Protect the bowl lip at mobile LOD.
  path=[(r,h) for h,r in p]+[(p[0][1],p[0][0])]
  k.emit('fixture_lathing_kaya_bowl','revolve('+k.fmt(path)+',segs=36) | move'+k.fmt((x,-z,0)),'honey')
  for j in range(10):
   rr=.091 if j<7 else .040;a=j*2*pi/(7 if j<7 else 3)
   lathe('slate_or_clamshell_stone',x+rr*cos(a),.170+.008*(j%3),z+rr*sin(a),[(0,.018),(.004,.024),(.010,.026),(.017,.020),(.019,.011)],'ebony' if side<0 else 'ivory',12)
  lathe('resting_bowl_lid',x,.005,z+.296*side,[(0,.121),(.012,.139),(.025,.137),(.048,.107),(.054,.080)],'walnut',20)
models['go_stones']=go_bowls
def haberdashery():
 # Two gathered curtains: continuous pleated linen sheet with turned hems and a constricting tie.
 # Length and fullness vary down the drape, leaving the central glass and sill clear.
 for side in (-1,1):
  def cloth(u,v):
   y=2.65-.82*v+.017*sin(7*pi*u)*v
   pinch=math.exp(-((v-.67)/.17)**2)
   w=.22+.082*v-.139*pinch
   x=.45+side*(.91+.030*v+.08*pinch)+(u-.5)*2*w
   z=-2.71+.063*sin(u*7.4*pi+.22*v)*(1-.73*pinch)+.023*v*v
   return (x,y,z)
  for j in range(0,28,4):
   grid=[[cloth(i/28.,v) for i in range(j,j+5)] for v in (0.,.04,.26,.45,.56,.63,.67,.72,.83,.94,1.)]
   k.sheet('woven_curtain_folds',grid,'cream',.004)
  for v in [.043,.945,.973]:
   rod('embroidered_curtain_hem',[cloth(i/28.,v) for i in range(29)],'wine',.0035)
  rod('corded_tieback',[cloth(i/28.,.66+.015*sin(pi*i/28.)) for i in range(29)],'honey',.007)
  for i in range(5):
   x=cloth(i/4.,0.)[0];rod('brass_curtain_ring',[(x,2.669+.021*cos(t*pi/8),-2.712+.023*sin(t*pi/8)) for t in range(17)],'brass',.0035)
 for i in range(2):
  x=.92+i*.26;z=-2.69
  lathe('fired_seedling_pot',x,1.52,z,[(0,.046),(.015,.057),(.110,.080),(.115,.087),(.137,.088),(.141,.082)],'ochre',18)
  lathe('seed_compost',x,1.66,z,[(0,.075),(.007,.073)],'ebony',16)
  for j in range(7):
   a=2*pi*j/7+.6*i;h=1.79+.045*sin(j);end=(x+.072*cos(a),h,z+.072*sin(a))
   rod('marjoram_stalk',[(x,1.66,z),(x+.018*cos(a),1.73,z+.018*sin(a)),end],'ink',.0028)
   for e in (-1,1):
    def leaf(u,v):
     w=.024*sin(pi*v)*u*e
     return (end[0]+(.043*v*cos(a)-w*sin(a)),end[1]+.016*sin(pi*v)-.020*v+.005*(1-abs(u))*sin(pi*v),end[2]+.043*v*sin(a)+w*cos(a))
    k.sheet('marjoram_leaf',[[leaf(u,v) for u in (-1,0.,1)] for v in (.04,.28,.55,.80,.97)],'leather',.0012)
def chandelier():
 lathe('ceiling_escutcheon',0,.31,0,[(0,.048),(.024,.081),(.046,.124)],'brass',20)
 lathe('fluted_baluster_hub',0,0,0,[(0,.040),(.021,.071),(.066,.077),(.082,.043),(.19,.035),(.24,.063),(.266,.055),(.287,.024),(.335,.022)],'brass',20)
 for j in range(6):
  a=j*2*pi/6
  def pt(r,h):return (r*cos(a),h,r*sin(a))
  rod('bent_swan_arm',[pt(r,y) for r,y in [(.059,.05),(.111,.046),(.158,.008),(.245,-.058),(.325,-.062),(.374,-.033),(.388,.003)]],'brass',.012)
  x,_,z=pt(.385,0);lathe('lamp_socket',x,-.027,z,[(0,.021),(.015,.038),(.04,.04),(.055,.032)],'ebony',16)
  lathe('etched_opaline_tulip',x,.010,z,[(0,.026),(.018,.039),(.047,.063),(.072,.080),(.095,.080),(.132,.065),(.145,.066),(.150,.068)],'ivory',24)
  for h,rad in [(.016,.039),(.15,.068)]:
   rod('tulip_brass_binding',[(x+rad*cos(t*pi/14),h,z+rad*sin(t*pi/14)) for t in range(29)],'brass',.0028)
models['kitchen_textiles']=haberdashery;models['salon_chandelier']=chandelier
def guard_radio():
 # Soviet pocket radio: perforated linen speaker, cream tuning scale, two proud thumbwheels,
 # paired battery hatch screws, bent carrying handle, telescoping aerial and plugged flex.
 x=0
 slab('plywood_radio_shelf',0,0,0,.291,.143,.016,'walnut',.011)
 for x in (-.087,.087):rod('bent_shelf_bracket',[(x,-.043,-.055),(x,-.032,-.045),(x,.005,.046)],'ebony',.005)
 profile('bakelite_receiver_case',0,.015,0,[(0,.232,.071,.016),(.012,.253,.083,.018),(.124,.255,.087,.018),(.144,.240,.081,.013)],'wine')
 slab('wicker_speaker_panel',-.044,.037,.045,.138,.007,.092,'honey',.007)
 for j in range(10):
  rod('horizontal_grille_weft',[(-.106,.045+j*.008,.051),(-.052,.046+j*.008,.052),(.017,.045+j*.008,.051)],'cream',.0017)
 for j in range(11):
  xx=-.10+j*.010
  rod('diagonal_grille_warp',[(xx,.045,.054),(xx+.008,.079,.053),(xx+.013,.118,.053)],'walnut',.0014)
 slab('frequency_band_window',.064,.091,.045,.065,.008,.040,'ivory',.004)
 for j in range(12):
  xx=.037+.0047*j
  slab('printed_frequency_tick',xx,.097,.051,.001,.002,.006+j%3*.002,'ink',.0002)
 slab('sliding_station_needle',.066,.093,.052,.0015,.002,.033,'wine',.0002)
 for xx in (.043,.085):
  rod('knurled_tuner',[(xx,.060,.045),(xx,.060,.063)],'ebony',.014)
  rod('dial_indicator',[(xx-.006,.060,.065),(xx+.004,.066,.065)],'ivory',.0013)
 rod('chromium_receiver_handle',[(-.097,.154,0),(-.097,.181,0),(-.078,.195,0),(.080,.195,0),(.097,.181,0),(.097,.154,0)],'steel',.0036)
 rod('telescopic_radio_aerial',[(.107,.143,-.019),(.146,.239,-.031),(.178,.318,-.043)],'steel',.0017)
models['watch_radio']=guard_radio
def reed_satchel():
 profile('handstitched_seed_satchel',0,.006,0,[(0,.33,.13,.048),(.024,.364,.152,.057),(.102,.351,.156,.061),(.168,.317,.123,.052),(.198,.264,.098,.047)],'honey')
 k.sheet('rolling_bark_flap',[[ (u*.143,h,z) for u in (-1,-.5,0,.5,1)] for h,z in [(.15,-.062),(.192,-.052),(.203,-.023),(.20,.045),(.17,.067),(.10,.081)]],'cream',.005)
 for x in (-.11,.11):
  rod('stitched_satchel_strap',[(x,.02,.065),(x,.091,.087),(x,.178,.072),(x,.212,.04),(x,.207,-.047),(x,.161,-.066)],'walnut',.007)
  slab('bronze_satchel_eye',x,.117,.086,.029,.006,.034,'brass',.005)
models['reed_satchel']=reed_satchel
def salon_wall():
 # Original club interiors: velvet curtain falls follow a shallow continuous ripple, no row of cylinders.
 for center in (-3.05,-2.20,2.2,3.05):
  for j in range(0,30,3):
   grid=[]
   for height,full in [(.65,.07),(.72,.084),(1.32,.081),(1.92,.048),(2.47,.061),(2.97,.070),(3.015,.064)]:
    grid.append([(center+(u/30-.5)*.81,height+.012*sin(6*pi*u/30.),-2.835+full*cos(8*pi*u/30.+.18*height)) for u in range(j,j+4)])
   k.sheet('silk_stage_drape',grid,'wine',.003)
  for sx in (-1,1):
   rod('curtain_gilt_cord',[(center+sx*.397,.649,-2.773),(center+sx*.397,1.34,-2.760),(center+sx*.398,2.07,-2.79),(center+sx*.397,3.012,-2.775)],'brass',.006)
 for sg in (-1,1):
  x=sg*1.29;z=-2.785;y=1.69
  profile('marquetry_championship_niche',x,y,z,[(0,.63,.080,.039),(.047,.69,.095,.052),(.070,.667,.107,.041),(.58,.65,.1,.041),(.626,.642,.10,.043),(.667,.563,.085,.043)],'walnut')
  slab('velvet_medal_tray',x,y+.071,z+.057,.540,.019,.491,'ink',.031)
  for e in (-1,1):
   rod('enamel_ribbon',[(x+e*.096,y+.49,z+.077),(x+e*.052,y+.397,z+.080),(x,y+.322,z+.083)],'wine',.019)
  # Large minted medallion and eight sculpted laurel leaves.
  for i in range(0,32,4):
   k.sheet('antique_brass_medal',[[ (x+r*cos(t*pi/16),y+.274+r*sin(t*pi/16),z+.083+dz) for t in range(i,i+5)] for r,dz in [(.007,.010),(.101,.010),(.111,.015),(.116,.011),(.112,.001)]],'brass',.001)
  for s in (-1,1):
   rod('laurel_spray',[(x,y+.131,z+.081),(x+s*.09,y+.139,z+.081),(x+s*.177,y+.205,z+.081),(x+s*.212,y+.33,z+.081)],'honey',.006)
   for j in range(4):
    xx=x+s*(.082+j*.039);yy=y+.15+j*.041
    rod('embossed_laurel_leaf',[(xx,yy,z+.084),(xx+s*.028,yy+.005,z+.085),(xx+s*.044,yy+.035,z+.084),(xx+s*.022,yy+.022,z+.085),(xx,yy,z+.084)],'brass',.0035)
  slab('etched_winner_plate',x,y+.082,z+.076,.216,.021,.049,'brass',.005)
models['club_honours']=salon_wall
def stove():
 profile('rolled_enamel_hob',0,-.053,0,[(0,.705,.705,.049),(.014,.724,.725,.052),(.071,.724,.728,.052),(.096,.739,.739,.055),(.110,.724,.724,.052)],'ivory')
 for x in (-.16,.16):
  for z in (-.15,.15):
   lathe('spun_burner_housing',x,.056,z,[(0,.126),(.007,.129),(.016,.117),(.018,.101),(.009,.089)],'steel',24)
   lathe('vented_flame_cap',x,.068,z,[(0,.071),(.006,.078),(.014,.080),(.021,.071),(.025,.042)],'ebony',24)
   for j in range(4):
    a=j*pi/2
    pts=[(x+r*cos(a),h,z+r*sin(a)) for r,h in [(.148,.063),(.139,.074),(.102,.079),(.093,.089),(.067,.093)]]
    rod('firegrate_branch',pts,'ebony',.008)
 for s in (-1,1):
  rod('trivet_side_bar',[(s*.293,.068,-.293),(s*.307,.068,-.283),(s*.307,.067,.283),(s*.293,.068,.293)],'ebony',.007)
  for t in (-1,1):lathe('hob_mounting_screw',s*.329,.055,t*.329,[(0,.008),(.004,.008)],'steel',10)
def buffet():
 for x in (-.34,.34):
  for z in (-.42,.42):leg(x,z,.52,.34)
 profile('kitchen_server_carcase',0,.46,0,[(0,.81,.97,.033),(.038,.84,.99,.031),(.47,.85,.98,.037),(.503,.875,1.005,.035)],'ink')
 for j in range(2):drawer((j-.5)*.406,.72,.495,.376,.174,'walnut')
 for s in (-1,1):
  slab('server_framed_side',s*.421,.50,0,.027,.91,.38,'honey',.016)
  slab('server_side_inset',s*.433,.532,0,.016,.84,.318,'ink',.012)
 profile('butcherblock_edge',0,.958,0,[(0,.912,1.057,.042),(.019,.932,1.080,.047),(.038,.932,1.080,.047),(.06,.918,1.066,.045)],'honey')
 for j in range(11):slab('endgrain_glue_joint',-.418+j*.083,1.017,0,.001,1.01,.001,'walnut',.0002)
models['enamel_hob']=stove;models['kitchen_server']=buffet
models['city_seat']=lambda:transit_row(1)
