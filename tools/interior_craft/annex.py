# Authored garments, containers and fitted furnishings use hall-local metre coordinates.
def beaver():
 x,z=7.65,-.69
 # Front of sluice-keeper's bench: two pegged drawers; finger hole trim around bent willow grips.
 for s in (-1,1):
  xx=x+s*.44;drawer(xx,.58,z,.82,.19,'walnut')
  for sign in (-1,1):
   lathe('bench_peg',xx+sign*.325,.746,z+.022,[(0,.015),(.006,.018)],'brass',10)
 # Little scooped birch-bark fish tray at the unused left end. Real concave skin & separate curled lips.
 xx=7.06;zz=-.92
 points=lambda i,j:(xx+.31*cos(i*pi/20)*(j/4),.914+.092*(j/4)**2+.017*cos(i*pi/10)*(j/4),zz+.134*sin(i*pi/20)*(j/4))
 for i in range(0,40,4):k.sheet('hollow_bark_tray',[[points(t,j) for t in range(i,i+5)] for j in (1,2,3,4)],'honey',.008)
 lathe('tray_foot',xx,.906,zz,[(0,.083),(.021,.071)],'walnut')
 rod('woven_tray_rim',[points(i,4) for i in range(41)],'walnut',.011)
 for i in range(0,40,2):
  p=points(i,4);q=points(i,3);rod('stitched_bark_rim',[(q[0],q[1]+.003,q[2]),(p[0],p[1]+.009,p[2]),(p[0],p[1]-.015,p[2])],'cream',.004)
def redneck():
 for i in range(3):
  x=9.14+i*.55
  slab('locker_riveted_recess',x+.134,.71,-.952,.089,.019,.168,'ebony',.012)
  rod('pressed_lift_paddle',[(x+.129,.838,-.941),(x+.129,.8,-.928),(x+.128,.747,-.917),(x+.135,.742,-.932)],'steel',.011)
  for yy in (.33,1.08):slab('locker_hinge_knuckle',x-.193,yy,-.949,.024,.021,.082,'steel',.006)
  slab('stamped_nameplate',x,1.478,-.965,.185,.014,.066,'cream',.009)
  for n in range(2+i):slab('nameplate_etched_stroke',x-.055+n*.033,1.50,-.956,.019,.005,.011,'ebony',.003)
 # Fluted cup rack underside; service counter plinth/apron with foot rail and shaped standoffs.
 for xx in (6.45,7.36,8.26):
  rod('brass_rail_standoff',[(xx,.20,-.73),(xx,.19,-.66),(xx,.14,-.59),(xx,.13,-.57)],'brass',.020)
 rod('brakeman_boot_rail',[(6.38,.14,-.57),(6.42,.144,-.55),(8.30,.144,-.55),(8.34,.14,-.57)],'brass',.022)
 for xx in (6.62,7.36,8.08):drawer(xx,.46,-.70,.63,.184,'walnut')
def spacex():
 for row in (0,1):
  for col in (-1,1):
   x=6.96+col*.34;y=.71+row*.73;z=-.738
   # Two different ID marks; hard chin frame and two glove-operable over-centre latches.
   for s in (-1,1):
    rod('pack_guard_rail',[(x+s*.179,y+.123,z-.030),(x+s*.208,y+.15,z),(x+s*.211,y+.423,z),(x+s*.17,y+.486,z-.018)],'steel',.010)
    slab('latch_recess',x+s*.095,y+.231,z,.055,.014,.080,'ebony',.01)
    rod('folded_overcentre_latch',[(x+s*.095-.018,y+.284,z+.012),(x+s*.095-.017,y+.254,z+.024),(x+s*.095+.017,y+.254,z+.024),(x+s*.095+.018,y+.284,z+.012)],'ochre',.006)
   slab('serialized_wafer',x,y+.375,z,.152,.014,.070,'ivory',.011)
   for j in range(7):
    slab('id_bar',x-.059+j*.015,y+.39,z+.008,.005+(j+row)%3*.002,.004,.025,'ebony',.001)
def outcast():
 x=7.36;y=.854;z=3.30
 # Wax seal, matrix, bound folio and a cedar archival casket at the station scribe's hand.
 book(x,y,z,.42,.29,.097,'wine')
 profile('vaulted_casket',x,y+.10,z,[(0,.33,.23,.024),(.02,.35,.245,.023),(.10,.34,.235,.020),(.145,.327,.20,.030),(.172,.28,.136,.030),(.18,.26,.09,.020)],'ebony')
 for s in (-1,1):
  rod('chest_binding',[(x+s*.109,y+.123,z-.115),(x+s*.109,y+.244,z-.10),(x+s*.109,y+.278,z-.048),(x+s*.109,y+.278,z+.048),(x+s*.109,y+.244,z+.10),(x+s*.109,y+.123,z+.115)],'brass',.010)
  for t in (-1,1):slab('gilt_corner_shoe',x+s*.147,y+.108,z+t*.105,.041,.039,.037,'brass',.009)
 lathe('signet_burnisher',7.225,.857,3.072,[(0,.036),(.011,.041),(.018,.04),(.022,.023),(.054,.015),(.083,.037),(.12,.029),(.126,.021)],'brass',16)
def neutral():
 x,z=6.59,3.03
 # Toolbox laid next to the abandoned cart (not in transfer circulation); bent lid, piano hinge,
 # dissimilar latches, weathered handle and chipped enamel band.
 profile('broken_cantilever_toolbox',x,.006,z,[(0,.45,.255,.022),(.018,.474,.27,.030),(.151,.474,.27,.031),(.164,.46,.255,.022)],'ink')
 profile('folded_steel_lid',x,.162,z,[(0,.484,.276,.022),(.017,.49,.282,.024),(.043,.46,.254,.029),(.051,.41,.224,.036)],'leather')
 rod('carry_handle',[(x-.095,.21,z),(x-.092,.256,z),(x-.064,.277,z),(x+.073,.271,z+.007),(x+.091,.254,z+.006),(x+.095,.21,z)],'ebony',.013)
 for s in (-1,1):
  slab('chipped_latch_plate',x+s*.143,.102,z-.134,.046,.017,.081,'steel',.006)
  rod('crooked_toggle',[(x+s*.143-.020,.163,z-.143),(x+s*.143-.017,.131,z-.157),(x+s*.143+.019,.128,z-.155),(x+s*.143+.019,.163,z-.142)],'brass',.005)
 for j in range(5):slab('piano_hinge_knuckle',x-.16+j*.07,.16,z+.135,.042,.016,.018,'steel',.005)
for style,func in list(locals().items()):
 if style in ('beaver','redneck','spacex','outcast','neutral'):models['annex_'+style]=func
