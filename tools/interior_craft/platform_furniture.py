def plate(name,x,y,z,w,h,back=False):
 # Slightly set into header casing. Dedicated one-sided XY art face for orthographic atlas mapping.
 q=-1 if back else 1
 coords=[[(x-w/2,y,z),(x+w/2,y,z)],[(x-w/2,y+h,z),(x+w/2,y+h,z)]]
 k.sheet('vitreous_screenprinted_plate',coords,'plate_'+name,.004)
def drum(name,x,y,z,r,axis='z'):
 for j in range(0,32,4):
  for rr,m in [( (.015,r*.87),'cream'),((r*.87,r),'brass')]:
   k.sheet('enamel_clock_bezel',[[(x+s*cos(t*pi/16),y+s*sin(t*pi/16),z) for t in range(j,j+5)] for s in rr],m,.004)
 for j in range(12):
  a=j*pi/6;rod('clock_numeral_index',[(x+r*.69*cos(a),y+r*.69*sin(a),z+.009),(x+r*.82*cos(a),y+r*.82*sin(a),z+.009)],'ebony',.009)
 rod('clock_hand',[(x-r*.36,y+.04,z+.013),(x,y,z+.016),(x+r*.20,y+r*.53,z+.016)],'ink',.011)
def way(name):
 prim={'beaver':'honey','outcast':'ebony','spacex':'ivory','neutral':'leather','redneck':'walnut'}[name];metal='steel' if name in ('spacex','neutral') else 'brass'
 # Double-sided panels; decorative work hard-mounted to ceiling or wall, no floor footprint.
 profile('double_faced_timetable_case',0,0,0,[(0,2.67,.14,.045),(.052,2.79,.21,.057),(.12,2.75,.194,.04),(.89,2.75,.198,.04),(.945,2.82,.219,.055),(.986,2.7,.16,.04)],prim)
 plate(name,-.03,.102,.107,2.53,.755)
 for side in (-1,1):
  x=side*1.14
  rod('curved_load_hanger',[(x,.96,0),(x,1.08,-.021),(x+side*.11,1.18,-.034),(x+side*.11,6.52,-.034)],metal,.025)
  for f1 in (.17,.79):lathe('fastener_boss',x,f1,0,[(0,.025),(.013,.031)],metal,12)
 if name=='beaver':
  for j in range(3):
   rod('recurved_willow_crown',[(x,1.12+.05*(j%2)+.11*sin(i*.80+j),.02+.03*j) for i,x in enumerate([-.98,-.76,-.55,-.25,0,.25,.55,.76,.98])], 'walnut' if j==0 else 'honey',.022)
  for j in range(9):rod('alternating_laced_bark',[(j*.22-.91,.055,-.09),(j*.22-.86,.077,.113),(j*.22-.80,.08,.113)],'cream',.012)
 elif name=='outcast':
  for j,r in enumerate([.19,.25,.32,.25,.19]):
   x=-1.05+j*.525;rod('ogee_finial',[(x-.24,1.0,0),(x-.18,1.10,.01),(x-.08,1.13,.01),(x,1.0+r,.01),(x+.08,1.13,.01),(x+.18,1.10,.01),(x+.24,1.,0)],metal,.021)
 elif name=='spacex':
  for j in range(5):slab('diagnostic_light_diffuser',-.89+.45*j,.016,.111,.34,.026,.037,'ivory',.011)
 elif name=='redneck':
  for s in (-1,1):rod('truss_stay',[(s*1.23,.99,0),(s*.58,1.34,.005),(0,1.04,0)],'steel',.034)
 else:
  for s in (-1,1):
   rod('external_drooping_conduit',[(s*1.24,.91,-.043),(s*.86,1.05,.006),(s*.47,1.003,.034),(s*.12,1.162,.018)],'ebony',.018)
def slate():
 # Club's arch-topped honours board, engraved plaque, cue chalk and bead score-rail.
 profile('oak_palatine_scoreboard',0,0,0,[(0,1.88,.10,.03),(.05,1.98,.14,.035),(.12,1.89,.12,.026),(.96,1.89,.12,.026),(1.04,1.96,.14,.032),(1.09,1.84,.11,.029)],'walnut')
 plate('pool',0,.30,.079,1.72,.69)
 for yy in (.12,.21):
  rod('billiard_bead_rail',[(-.85,yy,.119),(.85,yy,.119)],'brass',.011)
  for i in range(10):
   x=(-.77+i*.052) if i<5 else (.47+(i-5)*.052)
   lathe('wooden_scorer_bead',x,yy-.026,.119,[(0,.018),(.021,.028),(.042,.023),(.053,.016)],'wine' if i<5 else 'honey',12)
def church_table():
 # Original scriptorium silhouette retained; both original trestles completely jacketed in carved choir-stall ends.
 for x in (6.22,7.46):
  profile('trestle_splayed_shoe',x,0,3.29,[(0,.297,.54,.041),(.047,.326,.56,.05),(.083,.299,.50,.044),(.124,.244,.44,.036),(.19,.205,.41,.035)],'walnut')
  for y in (.19,.60):
   profile('gothic_carved_capital',x,y,3.29,[(0,.245,.44,.045),(.045,.274,.47,.055),(.079,.21,.442,.040),(.113,.241,.455,.027)],'honey')
  for z in (3.11,3.47):leg(x,z,.80,.62)
 for s in (-1,1):
  z=3.29+s*.247;slab('choir_stall_frieze',6.84,.588,z,1.52,.083,.177,'walnut',.025)
  for i in range(6):
   x=6.24+.24*i;rod('pointed_blind_arcade',[(x-.095,.598,z+s*.052),(x-.091,.644,z+s*.054),(x-.059,.687,z+s*.054),(x,.73,z+s*.055),(x+.059,.687,z+s*.054),(x+.091,.644,z+s*.054),(x+.095,.598,z+s*.052)],'brass',.009)
for name in ['beaver','redneck','spacex','outcast','neutral']:models['way_'+name]=lambda name=name:way(name)
models.update({'scorecase':slate,'church_trestle':church_table})
def trophy():
 # Wall-mounted physical club trophy case; plaques and shaped cups on separate moulded shelves.
 slab('case_back',0,0,0,1.52,.083,1.08,'walnut');slab('velvet_lining',0,.073,.049,1.39,.026,.925,'ink')
 for x in (-.735,.735):
  profile('hand_routed_side',x,.031,.067,[(0,.086,.218,.019),(.035,.073,.196,.016),(.989,.068,.186,.018),(1.034,.095,.244,.029)],'honey')
 for h in (.014,.48,1.034):slab('moulded_display_ledge',0,h,.066,1.62,.26,.055,'honey',.019)
 for i in range(5):
  x=(-.49+.49*i) if i<3 else (-.34+.68*(i-3));y=.086 if i<3 else .553;r=.75 if i==1 else 1.
  lathe('federation_cup',x,y,.11,[(a*r,b*r) for a,b in [(0,.084),(.019,.098),(.034,.082),(.053,.046),(.091,.030),(.134,.021),(.158,.033),(.189,.062),(.213,.085),(.281,.105),(.324,.11),(.34,.117),(.346,.105)]],'brass' if i%2==0 else 'steel',18)
  for v in [-1,1]:
   rod('filigree_cup_handle',[(x+v*a*r,y+b*r,.11) for a,b in [(.092,.305),(.145,.327),(.162,.301),(.144,.266),(.122,.251),(.075,.231)]],'brass',.009)
def velvet():
 rod('curtain_pole',[(-1.11,1.49,.044),(1.11,1.49,.044)],'brass',.021)
 for side in (-1,1):
  bands=[]
  for h,center,width in [(0,.82,.39),(.065,.82,.38),(.54,.91,.16),(1.03,.82,.32),(1.42,.82,.36)]:
   bands.append([(side*(center+width*(t/24.-.5)),h+.018*sin(t*.71)*(1. if h<.10 else .10),.075+.052*sin(t*pi/4)+.011*sin(t*.52+h)) for t in range(25)])
  k.sheet('box_pleated_velvet',bands,'wine',.009)
  rod('braided_tie_back',[(side*(.91+.115*cos(t*pi/10)),.55+.021*sin(t*pi/10),.080+.09*sin(t*pi/10)) for t in range(21)],'brass',.009)
  for j in range(5):rod('gold_tassel_fringe',[(side*.937,.53,.105),(side*(.96+j*.008),.38-j*.005,.122)],'honey',.004)
models.update({'trophy_case':trophy,'club_curtain':velvet})
def island(n):
 if n=='beaver':
  # Fishmonger handcart with plank gantry, a woven sun-awning and a fly-speckled enamel weighing pan.
  for x in (-.68,.68):
   for z in (-.25,.25):
    lathe('greenwood_axle_stand',x,0,z,[(0,.06),(.08,.091),(.56,.061),(.78,.053)],'walnut',12)
  for i in range(7):
   slab('pegged_stall_front',-.61+.204*i,.269,.239,.193,.069,.48,'honey' if i%2 else 'walnut',.011)
  slab('counter_rubbed_slab',0,.755,0,1.63,.69,.078,'honey',.043)
  for x in (-.68,.68):
   rod('curved_ash_canopy_pole',[(x,.47,-.20),(x+.025,1.26,-.20),(x-.021,1.68,-.18),(x,2.01,-.12)],'walnut',.049)
  for i in range(11):
   x=-.77+i*.151
   k.sheet('thatched_bark_roof',[[(x-.082,2.03,-.39),(x+.082,2.03,-.39)],[(x-.081,2.19,-.11),(x+.083,2.19,-.11)],[(x-.083,1.998,.41),(x+.083,1.998,.41)],[(x-.061,1.92,.427),(x+.073,1.936,.425)]],'honey' if i%3 else 'walnut',.015)
  for x in (-.49,-.13,.24):
   lathe('reed_produce_basket',x,.826,.07,[(0,.093),(.04,.137),(.18,.149),(.194,.153)],'honey',16)
   for j in range(4):lathe('stored_orchard_pear',x+.051*cos(j*pi*.5),.996,.077+.056*sin(j*pi*.5),[(0,.027),(.035,.044),(.070,.029),(.080,.014)],'wine' if j==2 else 'ochre',10)
  lathe('market_scale',.53,.825,.055,[(0,.13),(.029,.151),(.063,.124),(.193,.028),(.208,.142),(.226,.167)],'steel',18)
 elif n=='neutral':
  # Bent wheeled reclamation cage; individual bars, loose radiator, stripped timber and paper from old deliveries.
  for x in (-.63,.63):
   for z in (-.258,.258):
    lathe('caster_hub',x,.025,z,[(0,.046),(.044,.075),(.098,.061)],'ebony',10)
    rod('canted_cage_stile',[(x,.101,z),(x*1.04,.71,z),(x*.95,1.099,z+.034)],'steel',.022)
  slab('welded_cart_floor',0,.125,0,1.39,.618,.068,'leather')
  for y in (.22,.61,1.02):
   for z in (-.29,.29):rod('buckled_guard_bar',[(-.67,y,z),(-.32,y-.029,z-.022),(.08,y+.017,z+.013),(.64,y+.053,z)],'steel',.018)
  for j in range(12):
   x=-.61+j*.112
   rod('waste_cart_wire',[(x,.16,.286),(x+.026,.65,.287),(x+.019,1.022+.033*x,.30)],'leather',.011)
  for i in range(6):
   x=-.47+i*.09
   profile('iron_radiator_salvage',x,.186,.06,[(0,.056,.132,.02),(.06,.080,.22,.026),(.61,.079,.20,.027),(.69,.055,.15,.022)],'ink')
  for i in range(4):
   x=.12+i*.103
   rod('splintered_crating',[(x,.174,-.11),(x+.13,.59,-.079),(x+.22,1.25+i*.06,-.21)],'walnut' if i%2 else 'honey',.054)
  for i in range(5):k.sheet('soaked_newsprint',[[(-.59+i*.13,.035,.43),(-.33+i*.13,.033,.44)],[(-.60+i*.13,.09,.55),(-.38+i*.13,.045,.58)],[(-.57+i*.13,.071,.68),(-.34+i*.13,.018,.72)]],'cream' if i%2==0 else 'leather',.003)
 elif n=='spacex':
  # Airport-style streamlined transit concierge with sloping interface, ribbed cooling and curved induction floor lip.
  profile('integral_scanner_base',0,0,0,[(0,1.22,.66,.21),(.063,1.30,.69,.23),(.123,1.12,.56,.18),(.255,.88,.40,.16),(.96,.76,.35,.13),(1.15,.88,.38,.14),(1.25,1.15,.41,.13),(1.74,1.13,.36,.15),(1.865,.97,.31,.14)],'ivory')
  slab('deep_moulded_black_glass',0,1.275,.198,1.046,.044,.456,'ink',.079)
  plate('spacex',0,1.31,.224,.89,.33)
  for i in range(6):slab('terminal_cooling_slot',0,.30+i*.061,.189,.52,.021,.022,'steel',.010)
  rod('continuous_chrome_handrest',[(-.56,1.13,.128),(-.56,1.16,.272),(-.43,1.18,.335),(.42,1.18,.335),(.56,1.16,.26),(.56,1.13,.119)],'steel',.027)
 elif n=='outcast':
  # Enclosed votive shrine: clustered Gothic piers, pointed ribbed vault, faceted oil chapel and low kneeler.
  profile('ossuary_moulded_base',0,0,0,[(0,1.31,.62,.06),(.07,1.38,.68,.069),(.123,1.29,.60,.059),(.31,1.11,.48,.05),(.58,1.17,.54,.05),(.65,1.31,.64,.043)],'ebony')
  for x in [-.53,.53]:
   for dz in [-.12,.12]:lathe('clustered_tapering_shrine_pier',x,.64,dz,[(0,.079),(.07,.091),(.11,.052),(.79,.051),(.83,.077),(.94,.07)],'walnut',12)
  for z in (-.14,.14):
   for s in (-1,1):
    rod('pointed_nave_arch',[(s*.53,1.55,z),(s*.49,1.67,z),(s*.37,1.80,z),(s*.17,1.94,z),(0,2.10,z)],'brass',.032)
  for i in range(5):
   x=(i-2)*.14;h=.12+((i*3)%4)*.059
   lathe('individual_votive_light',x,.664,.087,[(0,.045),(.032,.050),(h,.038)],'cream',12)
   lathe('lamplight',x,.664+h,.087,[(0,.009),(.021,.017),(.054,.003)],'ochre',10)
  book(.11,.668,-.092,.38,.22,.093,'wine')
 else:
  # Porter’s luggage trolley, plaid hamper, cast-iron wheels and curved pushing frame.
  for x in (-.57,.57):
   for z in (-.23,.23):
    lathe('cast_wheel_axle',x,.02,z,[(0,.07),(.045,.109),(.108,.10)],'steel',12)
  for i in range(5):slab('oak_trolley_deck',0,.143,(i-2)*.117,1.56,.111,.075,'honey',.010)
  for z in (-.25,.25):rod('pushing_frame',[(.62,.175,z),(.68,.32,z),(.74,.97,z),(.70,1.09,z),(.58,1.11,z)],'brass',.031)
  for x in (-.27,.33):
   profile('railway_baggage_case',x,.22,.016,[(0,.55,.44,.041),(.025,.598,.452,.053),(.35,.596,.448,.05),(.401,.576,.438,.046)],'walnut' if x<0 else 'wine')
   for s in (-1,1):
    rod('bound_case_strap',[(x+s*.16,.248,.232),(x+s*.16,.617,.232),(x+s*.16,.637,.18),(x+s*.16,.637,-.17),(x+s*.16,.596,-.212)],'honey',.016)
   handle(x,.488,.241,.124)
  rod('porter_coat_hook',[(.65,1.11,-.23),(.65,1.39,-.18),(.62,1.43,-.14)],'steel',.019)
for name in ['beaver','redneck','spacex','outcast','neutral']:models['island_'+name]=lambda name=name:island(name)
def bay(n):
 # Tall, visibly different workshops set a hand's breadth out from otherwise bare platform wall.
 if n=='neutral':
  profile('sagging_maintenance_shutter',0,.19,0,[(0,2.38,.118,.031),(.27,2.41,.138,.027),(2.28,2.36,.137,.03),(2.48,2.29,.11,.029)],'leather')
  for i in range(13):
   y=.32+i*.155;rod('dent_across_roller_shutter',[(-1.07,y,.087),(-.58,y+.018,.10),(-.36,y-.045,.113),(.18,y-.031,.106),(1.04,y+.006,.081)],'steel',.021)
  for s in (-1,1):
   slab('worn_shutter_frame',s*1.22,.12,.02,.14,.29,2.66,'walnut',.021)
  for i in range(3):slab('torn_old_notice',-.77+.398*i,.72+.45*(i%2),.135,.272,.017,.41,'cream',.005)
  slab('repair_enamel_plate',.51,1.71,.155,.75,.062,.36,'ochre',.02)
  plate('neutral',.51,1.745,.193,.67,.26)
  for j in range(3):rod('sheared_supply_lead',[(.96-j*.056,2.48,.20),(.82-j*.051,2.23,.22),(.97-j*.055,1.99,.23),(.86-j*.053,1.77-j*.10,.245)],'ebony',.017)
 elif n=='spacex':
  # Conformal small-parts dispenser with physical hinged doors, inset seams, indicator columns and shoulder-height card bezel.
  for col in range(4):
   for j in range(3):
    x=(col-1.5)*.568;y=.34+j*.657
    profile('sealed_equipment_hatch',x,y,0,[(0,.49,.133,.035),(.028,.534,.163,.049),(.553,.534,.17,.052),(.604,.468,.145,.05)],'ivory')
    slab('hatch_push_catch',x+.145,y+.14,.094,.069,.021,.194,'steel',.016)
    slab('soft_status_bar',x-.116,y+.422,.095,.196,.025,.040,'ink',.012)
  for x in [-1.22,1.22]:profile('extruded_service_post',x,.13,0,[(0,.139,.223,.026),(.073,.152,.252,.027),(2.41,.15,.25,.036),(2.53,.125,.203,.031)],'steel')
  slab('service_header',0,2.329,0,2.25,.182,.45,'ink',.04)
  plate('spacex',0,2.365,.098,2.1,.333)
 elif n=='outcast':
  for s in [-1,0,1]:
   x=s*.86
   for v in [-1,1]:
    lathe('ossuary_column',x+v*.367,.15,0,[(0,.093),(.076,.119),(.148,.095),(.21,.066),(1.73,.064),(1.77,.094),(1.84,.104)],'walnut',12)
    rod('bronze_blind_arch',[(x+v*.365,1.98,.053),(x+v*.31,2.14,.073),(x+v*.19,2.29,.082),(x,2.48,.081)],'brass',.027)
   slab('memorial_slab',x,.40,0,.60,.10,1.31,'ebony',.055)
   for i in range(5):slab('scribed_inscription',x,.56+i*.095,.059,.40-(i%3)*.035,.014,.017,'honey',.002)
   lathe('reliquary_urn',x,1.13,.089,[(0,.068),(.053,.081),(.106,.061),(.156,.114),(.252,.139),(.34,.096),(.371,.105),(.405,.065),(.445,.035)],'brass',16)
 elif n=='redneck':
  for s in (-1,1):slab('storehouse_jamb',s*1.2,.085,0,.145,.215,2.63,'walnut')
  for j in range(9):
   x=(j-4)*.232
   slab('milled_storehouse_door_plank',x,.122,.014,.216,.139,2.26,'honey' if j%3==0 else 'walnut',.008)
  for h in (.33,1.84):
   slab('black_strap_hinge',0,h,.119,2.16,.041,.087,'steel',.010)
   for j in range(8):slab('riveted_hinge_pin',(j-3.5)*.263,h+.024,.15,.026,.008,.027,'brass',.004)
  for s in (-1,1):handle(s*.147,.99,.14,.147)
  plate('redneck',0,2.11,.138,1.88,.48)
 else:
  # Beaver bark-lashing visitor shelter. Stepped slats, leaning paddles, two woven delivery hampers.
  for s in (-1,1):
   for j in range(3):rod('triple_bent_ash_pillar',[(s*1.14,0,.03+j*.04),(s*1.13,.75,.057+j*.04),(s*1.18,1.62,.038+j*.04),(s*1.27,2.42,.037+j*.04)],'walnut' if j==1 else 'honey',.053)
  for j in range(8):slab('backrest_split_lath',0,.34+j*.185,.012,2.16-.09*(j%3),.119,.153,'walnut' if j%2 else 'honey',.022)
  for c in (-.63,.02):
   lathe('flax_freight_hamper',c,.06,.192,[(0,.13),(.082,.178),(.37,.189),(.421,.173)],'walnut',18)
   for j in range(4):lathe('wrapped_wicker',c,.13+j*.068,.192,[(0,.183),(.014,.186)],'honey',18)
  for j in range(2):
   x=.45+.21*j
   rod('ferried_river_oar',[(x,.13,.185),(x-.08,1.09,.175),(x-.19,2.08,.165)],'cream',.022)
   k.sheet('broad_paddle_blade',[[(x-.082,.147,.207),(x+.078,.161,.207)],[(x-.113,.39,.2),(x+.072,.402,.198)],[(x-.048,.65,.196),(x+.014,.64,.193)]],'honey',.024)
  plate('beaver',0,1.80,.134,2.14,.568)
 if n in ('beaver','neutral','redneck'):rod('deep_head_flashing',[(-1.37,2.83,-.03),(-1.24,2.79,.215),(0,2.78,.241),(1.23,2.79,.217),(1.37,2.83,-.029)],'steel' if n=='neutral' else 'honey',.043)
for name in ['beaver','redneck','spacex','outcast','neutral']:models['bay_'+name]=lambda name=name:bay(name)
