"""Station domestic - coal cellar ceramics, hydraulic vault and escaped pressure-mites."""
import os,sys,math,random
from pathlib import Path
from math import sin,cos,pi
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'interior_craft'))
from author import k,f,slab,rod,lathe,profile,author
# Original seamless plastered brick & screed. Broad weathering instead of high frequency grit.
from PIL import Image,ImageDraw,ImageFilter
import numpy as np,io
def brick_finish(key,base,nrows):
 N=512; rng=np.random.default_rng(413 if key=='concrete' else 516)
 def noise(n):
  a=Image.fromarray(np.uint8(rng.uniform(0,255,(n,n)))).resize((N,N),Image.Resampling.BICUBIC)
  return (np.asarray(a).astype('f')-128)/100
 yy,xx=np.mgrid[0:N,0:N]
 shade=1.+.032*noise(8)+.034*noise(17)+.029*noise(42)+.009*noise(160)
 period=N//nrows
 u=(xx+(yy//period%2)*(N//4))%(N//2);v=yy%period
 dist=np.minimum(np.minimum(u,N//2-u),np.minimum(v,period-v))
 mortar=np.clip(1.-dist/(3. if key=='concrete' else 4.),0.,1.)
 shade-=mortar*(.10 if key=='concrete' else .23);shade+=.028*(dist==4)
 rgb=np.array(base)[None,None,:]*shade[:,:,None]
 im=Image.fromarray(np.uint8(np.clip(rgb,0,255)));buf=io.BytesIO();im.save(buf,'JPEG',quality=84);f.texcache[key]=buf.getvalue()
brick_finish('floor',(86,86,74),2);brick_finish('concrete',(137,127,110),5)
def tube(n,pts,r,m):rod(n,pts,m,r)
def band(n,xc,yc,zc,r,plane,m='brass',th=.021):
 p=[]
 for i in range(25):
  a=i*2*pi/24
  p.append((xc+r*cos(a),yc+r*sin(a),zc) if plane=='xy' else (xc,yc+r*cos(a),zc+r*sin(a)))
 tube(n,p,th,m)
def shell():
 slab('foundation',0,-.105,0,4.02,4.02,.105,'floor',.021)
 slab('concrete_soffit',0,3.10,0,4.04,4.04,.10,'concrete',.02)
 # Service drain/covers with each riveted slat separate
 slab('drain_flange',.92,.002,0,.40,3.98,.006,'brass')
 slab('drain_well',.92,.009,0,.34,3.98,.006,'iron')
 for i in range(15):slab('grate',.92,.014,-1.92+i*.26,.33,.041,.016,'steel')
def wall():
 # Local face towards positive Z, local origin on edge
 slab('concrete_substrate',0,-.11,-.085,4.035,.17,3.31,'concrete',.03)
 slab('damp_plinth',0,0,.017,4.02,.065,.22,'wet',.012)
 for j in range(4):
  for i in range(5):
   l=max(-2.,-2.+i*.99-(j%2)*.49);r=min(2.,-2.+(i+1)*.99-(j%2)*.49)
   if r-l>.02:slab('salt_glaze_tile',(r+l)/2,.235+j*.225,.015,r-l-.012,.048,.215,'paint' if j==3 else 'tile',.014)
 slab('bullnose_course',0,1.14,.033,4.015,.082,.046,'brass',.009)
 for x in (-1.88,1.88):
  profile('cast_arch_spring',x,0,.06,[(0,.16,.13,.025),(.14,.20,.16,.023),(.20,.15,.14,.012),(2.49,.14,.14,.022),(2.54,.21,.23,.034),(2.69,.23,.25,.032)],'iron')
 for i in range(2):
  y=1.583+.25*i;z=.11+i*.057
  tube('return_header',[(-2,y,z),(2,y,z)],.057 if i else .085,'metal' if i else 'paint')
  for x in (-1.32,1.25):band('paired_coupling',x,y,z,.072 if i else .105,'yz','brass',.022)
 for x in (-.99,.99):
  tube('rail_mount',[(x,2.77,.028),(x,2.82,.20),(x,2.86,.24)],.029,'iron')
 tube('copper_signal_conduit',[(-2,2.87,.245),(2,2.87,.245)],.022,'brass')
def arch():
 for z in (-.08,.08):
  path=[(-1.91,2.44,z),(-1.88,2.51,z),(-1.69,2.68,z),(-1.27,2.87,z),(-.74,2.99,z),(0,3.025,z),(.74,2.99,z),(1.27,2.87,z),(1.69,2.68,z),(1.88,2.51,z),(1.91,2.44,z)]
  tube('vault_girder',path,.064,'iron')
 for x in (-1.7,-1.25,-.68,0,.68,1.25,1.7):
  y=3.018-.355*(abs(x)/1.7)**2;tube('cast_crossbrace',[(x,y,-.10),(x,y,.10)],.032,'brass')
def pump():
 # Gauge manifold, large flywheel, thick glazed enamel receiver and drain tap
 for x in (-.52,.52):
  lathe('riveted_receiver',x,0,0,[(.06,.31),(.10,.39),(.17,.40),(.21,.32),(.28,.29),(.37,.40),(.47,.443),(1.26,.443),(1.36,.42),(1.44,.32),(1.49,.18),(1.55,.14)],'paint',24)
  for yy in (.48,1.23):lathe('tank_braze',x,yy,0,[(0,.444),(.012,.455),(.046,.455),(.061,.443)],'brass',24)
  tube('top_elbow',[(x,1.52,0),(x,1.64,0),(x,1.76,-.07),(x,1.80,-.22),(x,1.80,-.58)],.10,'brass')
  tube('gauge_siphon',[(x,.85,.39),(x,.87,.56),(x,.92,.60),(x,1.04,.60)],.035,'brass')
  band('gauge_enclosure',x,1.13,.61,.112,'xy','steel',.024)
  k.sheet('vitreous_gauge_face',[[(x-.09,1.035,.61),(x-.09,1.221,.61)],[(x+.09,1.035,.61),(x+.09,1.221,.61)]],'ivory',.014)
  tube('ruby_hand',[(x-.046,1.181,.626),(x,1.132,.626),(x+.015,1.121,.626)],.008,'wine')
 band('wheel_grip',0,.67,.67,.253,'xy','wine',.033)
 for i in range(5):
  a=2*pi*i/5;tube('five_spoke',[(0,.67,.65),(.233*cos(a),.67+.233*sin(a),.67)],.018,'brass')
def mite():
 # Floating six-legged pressure spirit, broken boiler-shell mask with gill vents, service serial.
 profile('copper_carapace',0,0,0,[(.15,.42,.49,.17),(.21,.76,.62,.23),(.36,.86,.70,.27),(.51,.68,.59,.22),(.64,.34,.36,.15),(.66,.09,.13,.04)],'metal')
 for s in (-1,1):
  # Segmented wing covers, panel laps, enamel crest and warm optical aperture.
  profile('enamel_wing_cover',s*.184,.371,-.026,[(0,.292,.595,.14),(.09,.314,.56,.14),(.174,.236,.449,.109),(.212,.09,.26,.039)],'paint')
  for jj in range(3):
   zz=-.21+jj*.17
   tube('embossed_wing_rib',[(s*.06,.588,zz),(s*.19,.574,zz+.035),(s*.31,.496,zz+.072)],.011,'brass')
  tube('curved_lower_feeler',[(s*.11,.292,.30),(s*.18,.241,.413),(s*.205,.212,.46),(s*.16,.187,.505)],.021,'brass')
  band('orbital_flange',s*.19,.39,.306,.121,'xy','brass',.026)
  k.vessel('heated_iris',s*.19,.317,.307,[(0,.072),(.045,.100),(.106,.098),(.15,.068)],'amber',sides=14)
  for i in range(3):tube('side_gill',[(s*.295,.49+i*.035,-.09),(s*.255,.52+i*.035,.085)],.013,'brass')
 for s in (-1,1):tube('feelers',[(s*.14,.55,.13),(s*.18,.73,.11),(s*.26,.86,.05),(s*.31,.91,-.06)],.017,'brass')
def leg():
 tube('articulated_coxa',[(0,0,0),(.09,.098,.025),(.22,.11,.08)],.061,'paint')
 tube('tapering_shin',[(.20,.10,.08),(.30,.053,.101),(.375,-.14,.134),(.41,-.245,.19)],.043,'iron')
 lathe('pinned_joint',.22,.056,.08,[(0,.052),(.024,.068),(.083,.061),(.1,.039)],'brass',12)
 tube('toe_spur',[(.41,-.23,.19),(.420,-.25,.25),(.38,-.24,.297)],.025,'brass')
def hatch():
 slab('hatch_reveal',0,.012,0,1.18,1.10,.049,'iron',.05)
 for i in range(5):slab('oak_tongue',-.43+i*.214,.065,0,.208,1.01,.036,'walnut',.015)
 for z in (-.37,.37):slab('forged_strap',0,.105,z,1.04,.066,.013,'steel',.013)
 tube('lifting_ring',[(-.10,.11,.08),(-.11,.16,.08),(-.07,.20,.08),(.07,.20,.08),(.11,.16,.08),(.10,.11,.08)],.017,'brass')
def lamp():
 slab('lamp_cradle',0,0,-.044,.36,.12,.43,'iron',.038)
 lathe('lamp_diffuser',0,.058,.044,[(0,.082),(.027,.109),(.226,.111),(.269,.083)],'light',16)
 for i in range(8):
  a=2*pi*i/8;tube('tapered_birdcage',[(.085*cos(a),.05,.044+.085*sin(a)),(.132*cos(a),.095,.044+.132*sin(a)),(.132*cos(a),.292,.044+.132*sin(a)),(.09*cos(a),.35,.044+.09*sin(a))],.012,'brass')
 for yy in (.025,.34):lathe('instrument_cap',0,yy,.044,[(0,.09),(.014,.133),(.04,.129),(.057,.09)],'iron',16)
def fork():
 # The already authored White Arc's open tuning fork, reproduced as a hand-held prop.
 for side in (-1,1):
  line=[(0,-.015,.14),(side*.055,-.01,.08),(side*.092,.025,.02),(side*.142,.048,-.035),(side*.157,.052,-.15),(side*.155,.046,-.25)]
  tube('enamel_fork_shank',line,.032,'ivory')
  tube('gold_inlaid_edge',[(x,y+.027,z) for x,y,z in line],.007,'brass')
  tube('ceramic_tooth',[(side*.155,.047,-.237),(side*.155,.047,-.287)],.037,'ivory')
  tube('capacitor_contact',[(side*.155,.047,-.293),(side*.155,.047,-.309)],.030,'brass')
 tube('leather_handle',[(0,-.04,.345),(0,-.029,.13)],.042,'leather')
 for j in range(5):band('braided_grip_ring',0,-.034,.165+.031*j,.041,'xy','walnut',.005)
 band('brass_ferrule',0,-.029,.141,.047,'xy','brass',.011)
 for side in (-1,1):
  for j in range(3):
   x=side*(.142+.006*j);z=-.078-.061*j
   tube('recessed_gold_flute',[(x,.076,z+.019),(x+side*.007,.080,z),(x,.074,z-.022)],.007,'brass')
  tube('sweeping_gilded_cheek',[(side*.034,-.025,.103),(side*.072,-.012,.067),(side*.119,.016,.005),(side*.154,.05,-.055)],.014,'brass')
  tube('four_ray_emblem',[(side*.037,.029,.063),(0,.048,.048),(0,.056,-.004)],.009,'brass')
 for z in (-.122,-.153,-.184):
  tube('luminous_fork_ripple',[(-.123,.046,z),(-.082,.054,z-.014),(-.027,.049,z+.017),(.016,.052,z-.009),(.080,.051,z+.009),(.124,.047,z)],.0045,'light')
def ladder():
 for x in (-.3,.3):
  tube('grip_stile',[(x,.015,.04),(x,2.50,.04),(x,2.68,.105),(x,2.72,.24)],.029,'steel')
 for j in range(9):tube('ribbed_rung',[(-.30,.16+.28*j,.04),(.30,.16+.28*j,.04)],.025,'brass')
def rack():
 for x in (-.71,.71):
  for z in (-.24,.24):slab('riveted_angle',x,.04,z,.044,.052,2.06,'steel',.006)
 for h in (.18,.83,1.48):
  slab('rack_lipped_shelf',0,h,0,1.52,.59,.056,'paint',.015)
  for x in (-.43,-.12,.21,.49):
   lathe('spare_insulator',x,h+.057,0,[(0,.054),(.016,.080),(.048,.086),(.068,.050),(.093,.046),(.106,.092),(.135,.093),(.164,.045),(.200,.043),(.225,.059),(.243,.056)],'ivory',14)
 for s in (-1,1):tube('diagonal_truss',[(-.68,.26 if s==1 else 1.74,-.244),(.68,1.74 if s==1 else .26,-.244)],.011,'iron')
def intake():
 # Original axial impeller, nine scalloped vanes in a riveted double cage.
 x=0;y=1.08;z=0
 for r,dep,w,mat in [(1.025,-.04,.102,'iron'),(.935,.01,.054,'brass'),(.890,.24,.046,'paint'),(.795,.25,.016,'steel'),(.62,.25,.014,'steel'),(.41,.25,.013,'steel'),(.187,.252,.017,'brass')]:
  band('rolled_fan_ring',0,y,dep,r,'xy',mat,w)
 for i in range(12):
  a=i*2*pi/12
  tube('grille_stay',[(.88*cos(a),y+.88*sin(a),.22),(.64*cos(a+.024),y+.64*sin(a+.024),.272),(.18*cos(a+.045),y+.18*sin(a+.045),.28)],.012,'steel')
  tube('duct_flange_rivet',[(.994*cos(a),y+.994*sin(a),.028),(.994*cos(a),y+.994*sin(a),.071)],.030,'brass')
 az=[2*pi*i/9 for i in range(9)]
 for a in az:
  rows=[]
  for r,b,lead in [(.15,-.06,.08),(.44,.07,.155),(.74,.19,.102),(.84,.24,.03)]:
   rows.append([(r*cos(a+b+t),y+r*sin(a+b+t),.08+lead*(.5-t)) for t in (0,.16,.29,.41)])
  k.sheet('pressed_ventilator_blade',rows,'paint',.021)
 band('boss',0,y,.181,.137,'xy','metal',.050)
 for side in (-1,1):
  tube('stand_leg',[(side*.64,.21,-.040),(side*.84,.055,.05),(side*.86,.019,.19)],.096,'iron')
def cabletrays():
 # Hard conduit & sagging cable ladder; matte rubber runs almost black against limewash.
 for x in (-.26,.26):tube('tray_edge',[(x,0,-1.99),(x,0,1.99)],.021,'steel')
 for i in range(13):
  z=-1.85+i*.30;tube('ladder_rung',[(-.26,-.013,z),(.26,-.013,z)],.013,'metal')
 for j in range(4):
  x=-.17+j*.11
  tube('lead_sheathed_line',[(x,.033,-2),(x+.012,.044,-1.57),(x+.033,.037,-.76),(x+.018,.031,.13),(x-.013,.058,.78),(x-.002,.036,1.58),(x,.033,2)],.021 if j else .028,'iron' if j%2 else 'leather')
 for z in (-1.48,1.45):
  for x in (-.28,.28):tube('hanger',[(x,.44,z),(x,.043,z),(x*.84,-.032,z)],.017,'brass')
def crate_contents():
 # A parts inventory rather than anonymous debris. Spare spool / strainers, glass oil bottle, adjustable gauge case.
 for x in (-.41,.03):
  lathe('rolled_spool',x,.04,.031,[(0,.108),(.023,.126),(.048,.116),(.059,.073),(.18,.073),(.182,.126),(.20,.126)],'brass',18)
 for z in (-.17,.16):
  lathe('vintage_oiler',.41,.022,z,[(0,.055),(.016,.09),(.11,.086),(.15,.040),(.212,.028),(.228,.035)],'glass',15)
def paw():
 # First‑person beaver paw, rounded pads and tapered dark nails over the grip.
 profile('umber_forearm',0,0,0,[(0,.125,.129,.054),(.08,.121,.136,.049),(.18,.091,.119,.039),(.207,.085,.084,.032)],'walnut')
 for i in range(3):
  x=-.043+.040*i
  tube('curled_foretoe',[(x,.127,-.030),(x-.010,.159,-.071),(x-.018,.152,-.090),(x-.025,.132,-.099)],.020,'honey')
  tube('keratin_tip',[(x-.025,.131,-.096),(x-.031,.119,-.094)],.009,'ebony')
if __name__=='__main__':
 for n,fn in [('shell',shell),('wall',wall),('arch',arch),('pump',pump),('mite',mite),('hatch',hatch),('lamp',lamp),('fork',fork),('ladder',ladder),('rack',rack),('intake',intake),('cabletrays',cabletrays),('crate_contents',crate_contents),('paw',paw),('leg',leg)]:
  if len(sys.argv)==1 or n in sys.argv[1:]:author('sump_'+n,fn)
