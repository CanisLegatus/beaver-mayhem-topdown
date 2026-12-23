def register():
 # One iconic object, not screen stuck to a cube: cast enamel base, coin drawer, raised key bank,
 # customer display with moulded hood and removable receipt spool with loose edge.
 profile('cast_register_base',0,0,0,[(0,.966,.79,.089),(.027,1.08,.88,.12),(.089,1.05,.86,.12),(.255,.99,.79,.106),(.308,.972,.76,.101)],'ink')
 drawer(0,.076,.404,.85,.153,'walnut')
 k.sheet('calculator_ramp',[[(-.43,h,z),(.11,h,z)] for h,z in [(.306,.29),(.326,.259),(.450,-.082),(.455,-.108)]],'ebony',.023)
 for j in range(3):
  for i in range(5):slab('typewriter_cash_key',-.365+i*.098,.337+j*.036,.227-j*.100,.068,.071,.028,'ivory' if i!=4 else 'ochre',.010)
 for s in (-1,1):
  lathe('monitor_column',s*.227,.306,-.244,[(0,.038),(.066,.031),(.32,.021),(.35,.03)],'brass')
 profile('display_hood',0,.635,-.245,[(0,.848,.139,.025),(.027,.91,.153,.028),(.275,.892,.160,.034),(.31,.848,.150,.023)],'ink')
 slab('display_recess',0,.676,-.159,.796,.015,.213,'ebony',.017)
 slab('thermal_paper_port',.275,.319,-.02,.277,.057,.020,'ebony')
 k.sheet('thermal_receipt',[[ (.16,h,z),(.379,h+.003,z)] for h,z in [(.337,-.014),(.408,-.01),(.484,-.025),(.508,-.041)]],'cream',.003)
 for j in range(4):slab('till_stub_ink',.26,.352+j*.027,-.004,.151-.02*(j%3),.005,.005,'ebony',.001)
def shopdesk():
 # Counters broken into serviceable cabinet units with stampings and kickplate; conveyor remains at its old height.
 for j in range(6):
  x=-3.75+j*1.50
  slab('shopfront_case',x,.068,2.21,1.48,1.465,.943,'walnut')
  for y in (.16,.54):drawer(x,y,2.944,1.33,.327,'walnut')
  for s in (-1,1):slab('face_stile',x+s*.711,.094,2.949,.044,.032,.88,'honey',.007)
 slab('checkout_kickboard',0,.013,2.21,8.9,1.29,.109,'ebony')
 slab('laminated_countertop',0,.99,2.21,9.0,1.52,.083,'honey')
 slab('recessed_conveyor',-.25,1.073,2.37,5.2,.99,.078,'ebony',.021)
 for t in (-1,1):slab('belt_side_track',-.25,1.096,2.37+t*.506,5.27,.064,.045,'steel',.012)
 for s in (-1,1):slab('conveyor_roller_guard',-.25+s*2.581,1.087,2.37,.09,.989,.065,'steel',.015)
def store_shelf():
 x=-1.85
 slab('back_liner',x,.075,-1.23,6,.25,2.96,'ink')
 for j in range(4):
  xx=-4.82+j*2.
  for zz in (-1.285,-.449):
   slab('folded_upright',xx,.045,zz,.078,.073,3.01,'steel',.014)
   for n in range(11):slab('locking_slot',xx,.41+n*.223,zz+.038,.028,.004,.058,'ebony',.004)
 for y in (1.1,2.55):
  slab('folded_display_shelf',x,y-.08,-.92,6,.99,.124,'honey')
  rod('front_price_channel',[(x-2.99,y-.025,-.416),(x+2.99,y-.025,-.416)],'brass',.027)
  for xx in (-3.82,-1.82,.18):slab('price_label_holder',xx,y-.083,-.404,.343,.024,.094,'ivory')
 slab('vintage_shop_header',x,2.775,-.71,6,.44,.81,'wine')
 for s in (-1,1):slab('metal_header_hem',x,3.178+s*.384,-.473,5.97,.025,.032,'brass')
def pallet():
 for x in (-1.02,0,1.02):
  slab('skid_runner',x,.024,0,.202,1.72,.091,'walnut')
  for z in (-.661,0,.661):slab('cargo_block',x,.106,z,.24,.222,.253,'honey')
 for z in (-.67,0,.67):slab('cross_runner',0,.358,z,2.58,.216,.083,'walnut')
 for i in range(6):
  z=-.725+i*.290
  slab('individual_deck_board',.007*sin(i),.441,z,2.59-(i%3)*.008,.243,.104,'honey')
  for xx in (-1.02,0,1.02):
   for t in (-1,1):lathe('flush_nail_head',xx+t*.036,.545,z,[(0,.011),(.002,.012)],'ebony',8)
def keeperbox():
 # Wall-mounted key press: bevelled case, five open hooks, numbered enamel tags and real warded keys
 # intentionally in the upper wall, clear of the board, kettle, glazing, and dog silhouette.
 slab('key_press_solid_back',0,0,0,.418,.034,.222,'walnut',.010)
 for y in (.016,.192):slab('key_press_frame',0,y,.018,.434,.049,.025,'honey',.008)
 for s in (-1,1):slab('key_press_posts',s*.202,.030,.018,.019,.042,.163,'honey',.006)
 for i in range(5):
  x=-.150+i*.075
  slab('station_enameled_tag',x,.14,.025,.052,.008,.031,'cream',.006)
  for j in range(1+i%3):slab('key_notation',x-.013+j*.010,.151,.031,.004,.002,.014,'ebony',.001)
  rod('bent_key_hook',[(x,.121,.023),(x,.117,.037),(x,.122,.049),(x,.132,.049)],'brass',.003)
  if i in (0,2,3):
   rod('key_bow',[(x+.013*cos(j*pi/8),.111+.014*sin(j*pi/8),.047) for j in range(17)],'steel',.0028)
   rod('warded_shaft',[(x,.096,.047),(x-.006,.058,.048),(x-.005,.042,.049)],'steel',.0036)
   slab('key_ward',x+.001,.05,.049,.012,.007,.008,'brass',.0015)
def oval():
 # Table posts in fluted millwork, elliptic inlaid band and padded rail, preserving card heights.
 for x in (-.81,.81):
  lathe('turned_pedestal',x,.015,.12,[(0,.278),(.054,.31),(.088,.301),(.119,.238),(.181,.188),(.288,.137),(.473,.118),(.61,.151),(.666,.202),(.716,.212),(.764,.184),(.83,.268),(.9,.298)],'walnut',24)
  for s in (-1,1):
   rod('swept_feet',[(x,.173,.12+s*.12),(x,.106,.12+s*.27),(x,.071,.12+s*.41),(x,.065,.12+s*.47)],'walnut',.067)
 # True ellipses, rolled pad and piping with 12 handstitched seam lines.
 def loop(rx,rz,y):return [(rx*cos(j*pi/36),y,rz*sin(j*pi/36)) for j in range(73)]
 for rx,rz,y,r,m in [(1.878,1.192,1.04,.057,'walnut'),(1.880,1.19,1.079,.012,'brass'),(1.847,1.158,1.096,.036,'wine'),(1.810,1.123,1.108,.008,'brass')]:
  rod('oval_padded_rail',loop(rx,rz,y),m,r)
 for i in range(12):
  a=i*pi/6
  rod('padded_rail_seam',[(1.818*cos(a),1.115,1.134*sin(a)),(1.845*cos(a),1.132,1.159*sin(a)),(1.87*cos(a),1.114,1.183*sin(a))],'honey',.003)
models.update(shop_register=register,shop_counter=shopdesk,shop_shelf=store_shelf,dock_pallet=pallet,keepers_keypress=keeperbox,card_salon=oval)
def crate():
 # Wooden return crate. Four sides remain genuinely slatted; built-in grip in the top short board.
 for x in (-.641,.641):
  for z in (-.323,.323):slab('inside_corner_post',x,.014,z,.067,.067,.457,'walnut',.005)
 for j in range(3):
  for s in (-1,1):
   slab('horizontal_crate_slat',0,.015+j*.155,s*.37,1.396,.042,.137,'honey',.007)
   if j<2:slab('crate_short_slat',s*.675,.015+j*.155,0,.043,.694,.137,'honey',.007)
   else:
    for t in (-1,1):slab('handle_end',s*.676,.325,t*.229,.043,.239,.133,'honey',.009)
    slab('lift_grip',s*.677,.426,0,.048,.686,.043,'walnut',.01)
 for s in (-1,1):
  for t in (-1,1):slab('galvanized_corner_angle',s*.662,.02,t*.393,.053,.013,.431,'steel',.003)
 for j in range(5):slab('bottom_slat',-.55+j*.275,0,0,.24,.71,.039,'honey',.004)
def grainloaf():
 for i in range(3):
  x=(i-1)*.142
  profile('handshaped_batard',x,.028,0,[(0,.124,.445,.049),(.029,.162,.489,.071),(.084,.173,.497,.074),(.15,.16,.47,.073),(.187,.12,.421,.052),(.208,.039,.282,.018)],'honey')
  for j in range(4):
   z=-.158+j*.103
   rod('bakers_score',[(x-.050,.177,z-.025),(x-.025,.201,z-.017),(x+.014,.21,z+.005),(x+.047,.178,z+.024)],'cream',.005)
 slab('bakery_paper',0,0,0,.538,.551,.028,'cream')
def milk():
 lathe('returnable_milk_bottle',0,0,0,[(0,.134),(.031,.164),(.079,.184),(.53,.185),(.63,.164),(.70,.114),(.745,.091),(.803,.09),(.833,.101)],'ivory',28)
 lathe('crown_cap',0,.826,0,[(0,.102),(.014,.11),(.039,.109),(.045,.096)],'ink',24)
 slab('dairy_label',0,.257,.185,.230,.010,.20,'milk_label')
def juice():
 profile('waxed_juice_carton',0,0,0,[(0,.391,.331,.017),(.03,.418,.359,.019),(.516,.414,.356,.020),(.539,.416,.357,.018),(.637,.412,.153,.011),(.704,.405,.022,.005)],'wine')
 slab('carton_fold',0,.695,0,.413,.023,.039,'ivory',.004)
 slab('pear_label',0,.134,.181,.315,.009,.29,'juice_label')
 for s in (-1,1):rod('folded_corner',[(s*.2,.531,.166),(s*.2,.655,.033),(s*.179,.7,.008)],'cream',.003)
models.update(slat_crate=crate,bakers_loaf=grainloaf,dairy_bottle=milk,orchard_juice=juice)
