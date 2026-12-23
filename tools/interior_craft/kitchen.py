def ring(name,x,y,z,levels,m):
 # Sweep an open shell, incl inward-return rim/bowl, real cavity without a lid.
 for i in range(0,32,4):
  rows=[[(x+r*cos(j*pi/16),y+h,z+r*sin(j*pi/16)) for j in range(i,i+5)] for h,r in levels]
  for row in range(len(rows)-1):k.sheet(name,[rows[row],rows[row+1]],m,.0005)
def basin():
 x=y=z=0
 # Rolled stainless rim down into drawn enamel bowl and punched radial drain.
 sections=[(.022,.851,.569,.074),(.029,.828,.547,.077),(.030,.780,.501,.078),(.022,.748,.467,.076),(.005,.735,.455,.072),(-.082,.674,.403,.081),(-.135,.622,.349,.102),(-.152,.521,.256,.092),(-.158,.364,.179,.077)]
 paths=[[(u,h,v) for u,v in poly(w,d,r,5)] for h,w,d,r in sections]
 for j in range(0,24,3):k.sheet('pressed_sink_bowl',[[row[(j+t)%24] for t in range(4)] for row in paths],'steel',.003)
 slab('radiused_bowl_floor',0,-.169,0,.37,.183,.013,'steel',.081)
 lathe('drain_sunk',0,-.156,0,[(0,.049),(.002,.052),(.005,.046)],'ebony',24)
 ring('drain_lip',0,-.154,0,[(0,.049),(.004,.052),(.004,.046),(0,.045)],'steel')
 for j in range(5):rod('sink_basket_slot',[(.043*cos(j*pi/5),-.148,.043*sin(j*pi/5)),(-.043*cos(j*pi/5),-.148,-.043*sin(j*pi/5))],'steel',.003)
def tap():
 # Centreline of old water jet must remain local (0,.091,.181).
 lathe('faucet_turned_body',0,-.292,0,[(0,.057),(.011,.062),(.018,.056),(.031,.041),(.063,.036),(.078,.039),(.086,.033),(.165,.033),(.18,.028)],'steel')
 rod('bent_swan_neck',[(0,-.141,0),(0,.102,0),(0,.143,.012),(0,.168,.042),(0,.171,.089),(0,.168,.131),(0,.148,.165),(0,.125,.181)],'steel',.021)
 lathe('threaded_aerator',0,.091,.181,[(0,.022),(.006,.026),(.026,.026),(.032,.023)],'steel')
 for s in (-1,1):
  rod('bridge_outlet',[(0,-.19,0),(s*.070,-.19,0),(s*.085,-.174,0),(s*.085,-.153,0)],'steel',.014)
  x=s*.085;lathe('valve_cap',x,-.155,0,[(0,.026),(.014,.028),(.024,.017),(.036,.017)],'brass')
  for j in range(4):
   a=j*pi*.5+.32;rod('valve_cross',[(x,-.116,0),(x+.037*cos(a),-.111,.037*sin(a))],'steel',.008)
  lathe('porcelain_index',x,-.113,0,[(0,.012),(.007,.012)],'wine' if s==-1 else 'ink')
def countertop():
 # Straight hardwood worktop milled to the actual basin cut-out, no plane below its bowl.
 lo,hi=-2.01,2.21;front,back=-2.085,-2.955;x,z=.38,-2.51;w,d=.739,.461
 for a,b,c,e in [(lo,x-w/2,back,front),(x+w/2,hi,back,front),(x-w/2,x+w/2,back,z-d/2),(x-w/2,x+w/2,z+d/2,front)]:
  slab('solid_block_counter',(a+b)/2,.900,(c+e)/2,b-a,e-c,.070,'honey',.002)
 # Front endgrain laminated nosing/refined drip groove.
 slab('front_walnut_edge',.10,.91,front+.005,4.217,.028,.052,'walnut',.009)
 for j in range(8):
  x=-1.85+j*.545;rod('front_shaped_endgrain',[(x,.918,front+.021),(x+.055,.930,front+.021),(x+.118,.936,front+.021)],'honey',.0018)
def pot(which):
 r,h={'pot':(.149,.18),'pan':(.156,.041),'cup':(.06,.12)}[which];m={'pot':'ochre','pan':'ebony','cup':'ivory'}[which];y=-h/2
 ring('hammered_vessel',0,y,0,[(.002,r*.67),(.013,r*.79),(h*.33,r*.90),(h*.85,r*.97),(h,r),(h+.004,r-.002),(h-.006,r-.008),(h*.34,r*.85),(.018,r*.68)],m)
 lathe('inner_vessel_floor',0,y+.006,0,[(0,r*.71),(.012,r*.71)],m)
 ring('rolled_burnished_rim',0,y+h,0,[(-.009,r-.004),(-.004,r+.001),(.003,r),(.003,r-.005)],'steel' if which!='cup' else 'ink')
 if which=='pot':
  for s in (-1,1):
   rod('ear_cast_handle',[(s*.139,.029,-.043),(s*.176,.046,-.052),(s*.202,.054,-.032),(s*.207,.057,0),(s*.199,.054,.037),(s*.173,.046,.054),(s*.139,.029,.043)],'brass',.011)
   for t in (-1,1):slab('handle_rivet',s*.14,.021,t*.043,.014,.028,.022,'steel',.005)
 if which=='pan':
  rod('frying_pan_handle',[(r*.88,0,0),(.171,.006,0),(.230,.018,0),(.29,.030,0),(.315,.034,0)],'walnut',.018)
  for a in (.192,.267):lathe('frying_pan_rivet',a,.025,0,[(0,.006),(.004,.006)],'steel',10)
 if which=='cup':
  rod('porcelain_loop',[(.052,.045,0),(.084,.049,0),(.099,.033,0),(.099,.007,0),(.09,-.014,0),(.056,-.021,0)],'ivory',.008)
  ring('glazed_band',0,y+.081,0,[(0,.057),(.004,.058)],'ink')
def pantry():
 # Large visible stationery ensemble; wall mounted, beyond hand placement area. Not ingredient lookalikes.
 for i in range(2):
  y=1.72+i*.55
  profile('shelf_with_milled_lip',-1.60,y,-2.765,[(0,1.57,.30,.015),(.025,1.60,.33,.020),(.045,1.60,.345,.020),(.056,1.57,.341,.015)],'walnut')
  for s in (-1,1):
   x=-1.60+s*.573;rod('forged_shelf_corbel',[(x,y-.241,-2.911),(x,y-.210,-2.863),(x,y-.116,-2.803),(x,y-.061,-2.687),(x,y-.022,-2.624)],'brass',.014)
   slab('shelf_back_strap',x,y-.257,-2.904,.042,.019,.246,'ebony',.008)
  for j in range(4):
   x=-2.14+j*.348;z=-2.775;y0=y+.058
   if i==0:
    h=.19+.042*(j%3);r=.100
    lathe('stoneware_pantry_jar',x,y0,z,[(0,.070),(.018,.092),(.043,.10),(h-.037,.104),(h-.020,.085),(h,.077)],['ink','cream','wine','honey'][j],24)
    lathe('lidded_stoneware_jar',x,y0+h,z,[(0,.080),(.008,.088),(.018,.078),(.024,.036),(.042,.023),(.056,.026),(.059,.017)],'ivory',20)
    slab('ceramic_label',x,y0+.058,z+.100,.128,.009,.088,['tea','wheat','spice','saltjar'][j],.012)

   else:
    # Storage shelf: two nested bowls, hand grinder with flywheel crank, and copper jug.
    if j in (0,1):
     for t in range(j+2):
      ring('nesting_stoneware_bowl',x,y0+t*.034,z,[(0,.066),(.018,.079),(.075,.114),(.090,.127),(.090,.12),(.074,.109),(.014,.064)],'ivory' if t%2==0 else 'ink')
    elif j==2:
     slab('grinder_body',x,y0,z,.195,.181,.142,'walnut');drawer(x,y0+.014,z+.092,.151,.093,'walnut')
     lathe('grinder_hopper',x,y0+.139,z,[(0,.062),(.03,.065),(.078,.096),(.095,.092),(.10,.059)],'brass')
     rod('grinder_crank',[(x,y0+.24,z),(x,y0+.285,z),(x+.088,y0+.295,z+.026),(x+.104,y0+.302,z+.034)],'steel',.008)
     lathe('grinder_turned_grip',x+.104,y0+.299,z+.034,[(0,.013),(.015,.023),(.041,.019),(.045,.012)],'walnut')
    else:
     lathe('pitcher_body',x,y0,z,[(0,.073),(.025,.081),(.062,.102),(.179,.090),(.225,.064),(.243,.073)],'ochre',24)
     rod('pitcher_lifting_ear',[(x+.074,y0+.198,z),(x+.123,y0+.206,z),(x+.143,y0+.172,z),(x+.125,y0+.107,z),(x+.093,y0+.097,z)],'brass',.010)
def crockrack():
 for s in (-1,1):
  rod('wire_foot',[(s*.192,-.027,-.164),(s*.192,-.04,-.140),(s*.192,-.04,.138),(s*.192,-.025,.164)],'steel',.010)
 for j in range(7):
  x=-.176+j*.057
  rod('folded_plate_cradle',[(x,-.013,-.156),(x+.009,.069,-.143),(x+.019,.104,-.098),(x+.026,.055,-.042),(x+.026,.021,.033),(x+.019,.039,.106),(x+.012,.063,.149),(x,-.013,.16)],'brass',.006)
 for t in (-1,1):rod('cradle_continuous_spine',[(-.21,-.012,t*.155),(.21,-.012,t*.155)],'steel',.009)
def chair():
 for x in (-.148,.148):
  for z in (-.145,.145):leg(x,z,.426,.235)
 profile('chair_elm_seat',0,.406,0,[(0,.362,.329,.059),(.016,.390,.357,.066),(.036,.404,.37,.074),(.052,.379,.348,.075)],'honey')
 for s in (-1,1):
  rod('bow_back',[(s*.15,.41,.149),(s*.168,.54,.161),(s*.181,.82,.19),(s*.159,.885,.199),(s*.113,.91,.201),(0,.928,.205)],'walnut',.021)
 for j in range(-2,3):
  x=.052*j;rod('shaped_back_spindle',[(x,.457,.148),(x*1.14,.55,.161),(x*1.21,.767,.181),(x*1.2,.904-abs(j)*.007,.196)],'walnut',.0095)
 for s in (-1,1):
  rod('chair_side_stretcher',[(s*.149,.183,-.143),(s*.152,.183,.143)],'walnut',.012)
def kitchen_table():
 for x in (-.66,.66):
  for z in (-.35,.35):leg(x,z,.746,.48)
 for s in (-1,1):
  slab('table_front_apron',0,.605,s*.37,1.34,.052,.150,'walnut')
  slab('table_end_apron',s*.662,.60,0,.055,.719,.155,'walnut')
 profile('dining_table_edge',0,.742,0,[(0,1.56,.885,.040),(.022,1.62,.939,.053),(.037,1.61,.934,.051),(.059,1.624,.94,.045),(.10,1.623,.938,.045)],'honey')
 for t in (-1,1):drawer(t*.331,.623,.395,.607,.105,'walnut')
models.update(kitchen_basin=basin,kitchen_tap=tap,kitchen_counter=countertop,pantry_dresser=pantry,dish_cradle=crockrack,dining_chair=chair,dining_table=kitchen_table)
for which in ('pot','pan','cup'):models['kitchen_'+which]=lambda which=which:pot(which)
