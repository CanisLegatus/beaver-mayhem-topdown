# Compact under-seat, counter, and baggage fittings. All mounting pivots Y=0, +Z is user-facing.
def birch_stall():
 for i in range(3):
  x=(i-1)*.52;w=.476;z=0
  profile('scooped_market_drawer',x,.031,z,[(0,w-.048,.165,.030),(.032,w,.183,.034),(.193,w+.017,.20,.045),(.219,w+.01,.185,.049)],'walnut')
  for m in (-1,1):
   rod('hazel_diamond_weave',[(x-.196,.144,z+.096),(x-.10,.145+m*.044,z+.101),(x,.145+m*.053,z+.105),(x+.10,.145+m*.044,z+.101),(x+.196,.144,z+.096)],'honey',.007)
  rod('antler_handle',[(x-.062,.090,.092),(x-.053,.094,.133),(x+.006,.100,.147),(x+.051,.091,.121),(x+.063,.085,.091)],'cream',.010)
 for q in (-.79,.79):
  for i in range(3):
   rod('flax_lash',[(q-.018,.015+i*.016,-.046),(q+.021,.017+i*.016,-.031),(q+.019,.02+i*.016,.02),(q-.016,.028+i*.016,.039)],'cream',.005)
def parcel():
 profile('travel_trunk',0,.007,0,[(0,.701,.392,.052),(.037,.76,.422,.056),(.315,.75,.418,.058),(.346,.731,.402,.063)],'wine')
 profile('vaulted_trunk_lid',0,.34,0,[(0,.76,.426,.062),(.03,.763,.428,.059),(.07,.747,.402,.056),(.104,.686,.334,.061),(.135,.62,.234,.059)],'walnut')
 for s in (-1,1):
  x=s*.252
  rod('leather_binding',[(x,.031,.208),(x,.338,.215),(x,.381,.206),(x,.462,.13),(x,.481,0),(x,.462,-.13),(x,.38,-.20),(x,.034,-.201)],'honey',.018)
  for t in (-1,1):slab('brass_trunk_toe',s*.338,.031,t*.205,.064,.035,.075,'brass',.011)
  slab('trunk_buckle',x,.29,.220,.071,.019,.082,'brass',.008)
 handle(0,.271,.213,.184)
def airkit():
 # Charging plinth with three open tool docks and two graphite earpiece cases.
 slab('satin_tool_base',0,0,0,.659,.226,.069,'steel')
 for i in range(3):
  x=-.210+i*.21
  profile('induction_dock',x,.065,0,[(0,.171,.194,.035),(.028,.168,.188,.034),(.038,.145,.165,.036)],'ebony')
  if i!=1:
   profile('hinged_earpiece_case',x,.102,0,[(0,.125,.095,.044),(.014,.146,.119,.052),(.085,.146,.122,.052),(.101,.140,.113,.048),(.124,.114,.083,.039)],'ivory')
   slab('earpiece_lid_seam',x,.18,.061,.099,.005,.006,'steel',.001)
   slab('receiver_charge_readout',x,.13,.062,.032,.006,.007,'ink',.002)
def gothic():
 # Illuminated folio in an iron chained cradle.
 book(0,.086,.009,.395,.276,.084,'wine');book(.021,.175,0,.309,.237,.057,'ebony')
 for s in (-1,1):
  rod('gothic_bracket',[(s*.21,.014,-.132),(s*.232,.07,-.127),(s*.213,.096,.113),(s*.197,.119,.140)],'brass',.009)
  for t in (-1,1):slab('corner_gilding',s*.12,.231,t*.087,.032,.031,.006,'brass',.003)
 for j in range(6):
  x=-.173-.012*j;y=.169-.017*j;z=.096+.004*j
  rod('chained_archive_link',[(x+.010*cos(t*pi/6),y+.015*sin(t*pi/6),z+.003*sin(t*pi/6)) for t in range(13)],'steel',.003)
def ruinbag():
 # Scraped canvas duffel: body, stitched reinforced ends, sprung zipper and asymmetric handles.
 profile('oilcloth_duffel',0,.008,0,[(0,.592,.31,.095),(.048,.65,.371,.12),(.153,.687,.391,.139),(.229,.638,.365,.127),(.277,.476,.289,.114),(.294,.376,.205,.082)],'ink')
 for i in (-1,1):
  x=i*.176
  rod('frayed_carry_webbing',[(x,.042,.171),(x,.178,.192),(x,.255,.142),(x+i*.021,.345,.115),(x+i*.014,.359,.04),(x,.322,-.049),(x,.259,-.13),(x,.046,-.163)],'honey',.012)
 rod('brass_zip_track',[(-.287,.218,.120),(-.231,.272,.092),(0,.299,.071),(.24,.263,.102),(.29,.215,.113)],'brass',.005)
 slab('patched_luggage_tag',.152,.129,.19,.107,.009,.056,'cream',.006)
for id,fn in [('beaver',birch_stall),('redneck',parcel),('spacex',airkit),('outcast',gothic),('neutral',ruinbag)]:models['wares_'+id]=fn
def carriage(style):
 # Local x -2.5 is the *solid* between-door partition. Rack below ceiling, no headroom loss in aisle.
 if style=='beaver':
  for x in (-.59,.59):rod('branch_rack_brace',[(x,0,0),(x+.018,.196,.035),(x+.012,.287,.227),(x-.024,.30,.297)],'walnut',.023)
  for j in range(5):rod('sapling_shelf', [(-.669,.264+.01*sin(j),j*.054),(.04,.278+.014*cos(j),j*.054),(.661,.269+.007*j,j*.054)],'honey',.014)
  for x in (-.59,.59):
   for j in range(3):rod('lash_loop',[(x-.021,.254,.19+j*.020),(x+.020,.259,.18+j*.020),(x+.018,.29,.19+j*.020),(x-.017,.288,.20+j*.020)],'cream',.004)
 elif style=='redneck':
  for x in (-.56,.56):rod('cast_luggage_bracket',[(x,0,0),(x,.044,.059),(x,.231,.237),(x,.264,.307),(x,.31,.317)],'ebony',.023)
  for j in range(4):slab('bent_ash_baggage_slat',0,.25,j*.073,1.34,.056,.031,'honey',.008)
  rod('raised_brass_edge',[(-.67,.279,.23),(-.655,.296,.26),(.655,.296,.26),(.67,.279,.23)],'brass',.012)
 elif style=='spacex':
  for x in (-.54,.54):
   k.sheet('pressure_cast_bracket',[[(x-.035,y,z),(x+.035,y,z)] for y,z in [(0,0),(.025,.045),(.19,.10),(.243,.284),(.272,.29)]],'steel',.028)
  profile('airfoil_rack',0,.258,.115,[(0,1.22,.243,.054),(.027,1.29,.274,.068),(.055,1.26,.27,.065)],'ivory')
  for j in range(7):slab('restraint_slot',-.51+j*.17,.309,.126,.069,.112,.006,'ink',.014)
 elif style=='outcast':
  for x in (-.58,.58):
   rod('ogive_iron_bracket',[(x,0,0),(x,.077,.089),(x,.094,.154),(x,.163,.202),(x,.241,.287),(x,.323,.269)],'ebony',.017)
   for t in (-1,1):rod('swept_crochet',[(x,.143,.153),(x+t*.056,.177,.155),(x+t*.083,.216,.135),(x+t*.067,.242,.12)],'brass',.008)
  slab('mortuary_rack_shelf',0,.256,.124,1.34,.298,.047,'walnut',.022)
  for j in (-1,0,1):rod('gothic_retainer',[(j*.432-.19,.304,.265),(j*.432-.084,.327,.265),(j*.432,.376,.265),(j*.432+.084,.327,.265),(j*.432+.19,.304,.265)],'brass',.009)
 else:
  for x in (-.51,.51):rod('buckled_scrap_bracket',[(x,0,0),(x+.013,.132,.093),(x+.01,.207,.216),(x,.221,.319)],'steel',.017)
  for j in range(4):rod('sagging_baggage_tube',[(-.65,.249,j*.067),(-.30,.239,j*.067+.001),(.21,.229,j*.067+.012),(.64,.25-j*.007,j*.071)],'ebony' if j==2 else 'steel',.012)
  for j in range(7):rod('torn_loose_mesh',[(-.46+j*.144,.243,.011),(-.46+j*.144,.217-.007*(j%3),.10),(-.46+j*.144,.232,.20)],'honey',.005)
for st in ('beaver','redneck','spacex','outcast','neutral'):models['rack_'+st]=lambda st=st:carriage(st)
