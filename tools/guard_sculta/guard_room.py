"""Sculta 0.4.7: inner shell and Soviet night-watch furnishing kit. No gameplay geometry."""
from pathlib import Path
from itertools import count
import math
import random
import subprocess
import sys

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
cli = sys.argv[2]
rng = random.Random(58)
palette = {
    "faded": ("7b8b7b", .88, 0), "paint_high": ("788875", .91, 0),
    "pine": ("624638", .63, 0), "trim": ("97704b", .69, 0),
    "floor": ("61452f", .79, 0), "floor_light": ("77563c", .75, 0),
    "floor_dark": ("563a2c", .76, 0), "cream": ("b8ad89", .78, 0),
    "paper": ("c1aa7d", .87, 0), "iron": ("3c4744", .59, .25),
    "chrome": ("828887", .38, .56), "warm": ("ffb75a", .38, 0),
    "dark": ("302f2b", .86, 0), "olive": ("565938", .88, 0),
    "rust": ("854e3c", .82, 0), "felt": ("694a3d", .96, 0),
    "brass": ("936939", .42, .53), "ink": ("4e433a", .91, 0),
    "blue": ("40565d", .74, .11), "map": ("7f8e71", .88, 0),
    "green_felt": ("2c5139", .95, 0),
}
names = count()
rows = []

def f(num):
    if isinstance(num, (list, tuple)):
        op, cl = ("[", "]") if isinstance(num, list) else ("(", ")")
        return op + ",".join(map(f, num)) + cl
    return f"{num:.6f}".rstrip("0").rstrip(".") or "0"

def p(x, y, z):
    return x, -z, y

def part(name, expr, key):
    rgb, r, metal = palette[key]
    rgb = tuple(int(rgb[i:i+2],16)/255 for i in (0,2,4))
    rows.append(f'{name}_{next(names)} = {expr} | mat("{key}",color={f(rgb)},metallic={f(metal)},roughness={f(r)})')

def box(name, x, y, z, w, h, d, key, b=0, turn=0):
    expr = "box" + f((w,d,h))
    if b:
        expr += f" | bevel(all,{f(b)},segs=1)"
    if turn:
        expr += f" | rot(0,0,{f(turn)})"
    part(name, expr + " | move" + f(p(x,y,z)), key)

def tube(name, points, rad, key):
    part(name, f"tube({f([p(*pos) for pos in points])},r={f(rad)})", key)

def cylinder(name, x, y, z, r, h, key, axis="y", segs=16):
    rt = {"x":" | rot(0,90,0)", "z":" | rot(90,0,0)", "y":""}[axis]
    part(name, f"cyl({f(r)},{f(h)},segs={segs})" + rt + " | move" + f(p(x,y,z)), key)

def ring(rad, sides=18):
    return [(rad*math.cos(math.tau*j/sides),rad*math.sin(math.tau*j/sides)) for j in range(sides)]

def lathe(name, x, y, z, levels, key, sides=18):
    part(name, 'loft('+f([(yy,ring(rad,sides)) for yy,rad in levels])+') | move'+f(p(x,y,z)), key)

def save(name):
    src = out / (name+".sculta")
    src.write_text("\n".join(rows) + "\n")
    subprocess.run([cli,"eval","--strict","--scene","--out",str(out/(name+".glb")),str(src)], check=True)
    rows.clear()

# 3.00 m clear width, 3.50 m clear depth. Gameplay desk and casement
# keep their original world coordinates; the room grows around them.
zf=-4.4
zr=-.9
zm=(zf+zr)*.5
box('structural_floor',0,-.045,zm,3.16,.085,3.66,'floor_dark',.020)
for sign in [-1,1]:
    x=sign*1.54
    box("stud_wall_backing",sign*1.563,1.072,zm,.046,2.16,3.588,"faded",.002)
    box("front_wing_backing",sign*1.177,1.072,zf-.028,.760,2.16,.045,"faded",.002)
    for q in range(12):
        y=.089+q*.178
        box('tung_and_groove_siding',x,y,zm,.078,.172,3.54,'faded' if q%4 else 'paint_high',.006)
        for z in [-4.25,-3.15,-2.16,-1.05]:
            cylinder('board_peg',sign*1.499,y,z,.0042,.0027,'iron','x',8)
    box('waxed_baseboard',sign*1.496,.063,zm,.040,.093,3.50,'pine',.005)
    box('upper_cornice',sign*1.496,2.088,zm,.034,.045,3.50,'trim',.005)
    for z in [zf+.025,zr-.025]:
        box('corner_cover',sign*1.477,1.05,z,.046,2.055,.046,'pine',.004)
    # Front infill is separate from the original casement and curtains.
    for q in range(12):
        box('front_wing_siding',sign*1.177,.089+q*.178,zf,.748,.172,.089,'faded' if q%4 else 'paint_high',.004)
for q in range(7):
    box('panel_below_sill',0,.089+q*.169,zf,1.6,.165,.084,'faded',.006)
for x in [-.59,.59]:
    for q in range(4):
        box('casement_side',x,1.249+q*.148,zf,.448,.145,.09,'faded',.005)
for q in range(2):
    box('header_panel',0,1.907+q*.171,zf,1.60,.167,.089,'faded',.006)
for sign in [-1,1]:
    x=.384*sign
    box('cream_casement_stile',x,1.49,zf+.005,.047,.676,.133,'cream',.008)
    for y in [1.29,1.72]:
        box('brass_casement_hinge',x*.97,y,zf-.066,.025,.054,.029,'brass',.003)
        cylinder('hinge_pin',x*.97,y,zf-.083,.005,.066,'chrome',segs=10)
    x=.385*sign
    z=zf-.068
    for y in [1.225,1.775]:
        tube('open_sash_rails',[(x,y,z),(x+.058*sign,y,z-.268)],.016,'cream')
    box('sash_end',x+sign*.058,1.50,z-.268,.035,.583,.031,'cream',.005)
    box('sash_open_latch',sign*.435,1.442, -4.718,.013,.067,.028,'brass',.004)
    for i in range(13):
        u=(i-6)*.010
        box('canvas_curtain_fold',sign*.566+u,1.635,zf+.109+.004*math.cos(i*1.6),.013,.387+u*.16,.026,'rust',.004)
    tube('braided_tieback',[(sign*.49,1.51,zf+.134),(sign*.575,1.495,zf+.153),(sign*.641,1.52,zf+.116)],.0073,'trim')
# Fully backed front wall sections leave only the original window aperture.
box('front_lower_backing',0,.601,zf-.031,1.617,1.211,.045,'faded',.002)
box('front_header_backing',0,1.978,zf-.031,1.617,.327,.045,'faded',.002)
for sign in [-1,1]:
    box('front_jamb_backing',sign*.596,1.505,zf-.031,.45,.655,.046,'faded',.002)
box('oiled_sill',0,1.173,zf+.043,.845,.060,.24,'trim',.011)
box('window_header',0,1.818,zf,.81,.042,.137,'cream',.007)
tube('curtain_rail',[(-.64,1.86,zf+.11),(.64,1.86,zf+.11)],.007,'chrome')
# Actual (not shader-clipped) rear opening. New rear wall leaves ample aisle.
for x,w in [(-.979,1.202),(.973,1.214)]:
    box('rear_cladding_backing',x,1.078,zr+.037,w,2.152,.040,'faded',.002)
    for q in range(11):
        box('rear_cladding',x,.103+q*.194,zr,w,.190,.094,'faded' if q%4 else 'paint_high',.005)
for x in [-.390,.380]:
    box('door_casing',x,1.026,zr-.054,.048,2.049,.101,'pine',.006)
box('door_lintel',-.005,1.993,zr-.052,.811,.174,.105,'pine',.006)
box('door_transom_cladding',-.005,2.095,zr,.807,.063,.10,'faded',.005)
box('door_threshold',-.005,.048,zr-.016,.809,.100,.193,'trim',.007)
for sign in [-1,1]:
    box('rear_skirt',sign*.984,.062,zr-.051,1.163,.086,.036,'pine',.006)
    box('exterior_rear_corner_cover',sign*1.507,1.06,zr+.043,.09,2.115,.034,'trim',.004)
# Broad, modelled return ledge supports radio and paperwork physically.
box('radio_ledge',-1.10,.772,-4.002,.735,.058,.607,'pine',.015)
box('radio_ledge_front_nose',-1.10,.778,-3.694,.711,.044,.026,'trim',.008)
for z in [-4.241,-3.76]:
    tube('radio_shelf_brace',[(-1.492,.448,z),(-1.459,.497,z),(-1.354,.609,z),(-.861,.744,z)],.021,'pine')
    box('radio_brace_wall_shoe',-1.461,.553,z,.065,.247,.083,'iron',.007)
    for y in [.47,.63]:
        cylinder('radio_brace_screw',-1.424,y,z,.008,.006,'brass','x',12)

# Desktop preserves the board and kettle surface; warmth comes from furniture.
box('desk_solid_wood_top',0,.751,-3.84,1.453,.070,.860,'pine',.016)
box('desk_rounded_edge',0,.745,-3.401,1.411,.042,.019,'trim',.008)
box('front_desk_skirt',0,.686,-3.423,1.303,.092,.032,'pine',.007)
for sign in [-1,1]:
    for z in [-4.18,-3.47]:
        box('squared_desk_leg',sign*.632,.368,z,.060,.715,.062,'pine',.007)
        box('black_foot_cap',sign*.632,.031,z,.061,.026,.064,'iron',.003)
    box('desk_lower_stretcher',sign*.633,.175,-3.82,.044,.069,.666,'trim',.004)
    for z in [-4.19,-3.48]:
        cylinder('desk_dowel',sign*.635,.678,z,.007,.004,'brass','x',10)
box('drawer',.439,.656,-3.393,.362,.105,.065,'pine',.007)
box('drawer_front',.439,.656,-3.355,.345,.092,.016,'trim',.004)
for x in [.388,.492]:
    cylinder('pull_seat',x,.660,-3.344,.013,.013,'brass','z',12)
tube('bent_drawer_pull',[(.388,.660,-3.345),(.388,.655,-3.316),(.492,.655,-3.316),(.492,.660,-3.345)],.0075,'chrome')
box('paper_shelf',-1.406,1.035,-3.244,.196,.035,.371,'pine',.007)
for side in [-1,1]:
    tube('paper_shelf_bracket',[(-1.494,.944,-3.244+side*.141),(-1.494,1.017,-3.244+side*.141),(-1.324,1.017,-3.244+side*.141)],.009,'iron')
for q in range(5):
    box('folded_newspaper',-1.403,1.060+.006*q,-3.235+.004*q,.145,.013,.245,'paper' if q%2 else 'cream',.002,-3+q)
for col in range(3):
    for line in range(9):
        box('newsprint_column',-1.454+col*.05,1.091,-3.314+line*.019,rng.uniform(.028,.040),.0014,.0023,'ink')
box('headline',-1.403,1.091,-3.333,.129,.0015,.008,'dark')
# Adjustable industrial lamp: cast base, two articulated arms and real rolled shade.
lx,lz=-.633,-4.075
lathe('lamp_weighted_base',-.651,.789,-4.110,[(.003,.064),(.011,.074),(.027,.064),(.033,.050)],'iron')
tube('lamp_cord',[(-.683,.806,-4.129),(-.719,.791,-4.194),(-.694,.790,-4.260),(-.664,.743,-4.282),(-.683,.548,-4.274)],.0035,'dark')
for o in [-.009,.009]:
    tube('lower_parallel_lamp_arm',[(-.654+o,.818,-4.111),(-.697+o,.990,-4.141)],.0054,'chrome')
    tube('upper_parallel_lamp_arm',[(-.697+o,.990,-4.141),(-.649+o,1.157,-4.106)],.0054,'chrome')
for x,y,z in [(-.654,.817,-4.111),(-.697,.989,-4.141),(-.648,1.155,-4.107)]:
    cylinder('lamp_pivot',x,y,z,.013,.028,'iron','x',12)
    cylinder('lamp_pivot_brass_cap',x+.016,y,z,.005,.008,'brass','x',12)
lathe('pressed_enamel_shade',lx,1.112,lz,[(0.,.079),(.009,.076),(.037,.061),(.071,.032),(.078,.021)],'olive',24)
cylinder('rolled_shade_lip',lx,1.114,lz,.080,.009,'iron',segs=24)
cylinder('reflector_bowl',lx,1.109,lz,.067,.0028,'cream',segs=24)
lathe('bulb',lx,1.093,lz,[(0.,.020),(.004,.031),(.013,.031),(.028,.015)],'warm',16)
save('keeper-window')

# Tongue-and-groove floor with staggered end joints and a real subfloor.
box('floor_underlay',0,.002,zm,2.998,.018,3.498,'floor_dark')
for q in range(20):
    x=-1.425+q*.150
    cuts=[-4.394,rng.uniform(-3.75,-3.35),rng.uniform(-2.39,-1.79),-.905]
    for lo,hi in zip(cuts,cuts[1:]):
        lo+=.0015;hi-=.0015
        box('oiled_broken_joint_floorboard',x,.014,(lo+hi)*.5,.146,.012,hi-lo,['floor','floor_light','floor_dark'][q%3],.0012)
        for z in [lo+.021,hi-.021]:
            cylinder('dark_floorboard_nails',x-.045,.021,z,.0027,.0015,'dark',segs=6)
# Frayed utility textile; not the dog's cushion.
box('utility_runner',.035,.024,-1.33,.429,.016,.432,'felt',.004)
for z in [-1.524,-1.506,-1.173,-1.155]:
    box('runner_woven_band',.035,.033,z,.421,.0035,.004,'trim')
for a in range(23):
    x=-.170+a*.0184
    for z in [-1.109,-1.550]:
        box('runner_hemp_fringe',x,.026+rng.uniform(-.002,.003),z,.0044,.004,.021+rng.random()*.016,'paper',turn=rng.uniform(-8,8))
# Left dog shelf, hand-painted packet, hooks and leather lead.
box('dog_shelf_lipped',-1.414,.718,-3.122,.166,.035,.283,'pine',.006)
box('dog_shelf_lip',-1.328,.720,-3.122,.018,.036,.281,'trim',.004)
for z in [-3.221,-3.025]:
    tube('shepherd_shelf_brackets',[(-1.492,.617,z),(-1.492,.701,z),(-1.343,.701,z)],.008,'iron')
box('biscuit_tin_body',-1.401,.788,-3.122,.109,.095,.102,'blue',.009)
box('rolled_tin_cover',-1.401,.841,-3.122,.117,.017,.108,'iron',.006)
box('biscuit_label_paper',-1.344,.788,-3.121,.003,.043,.076,'paper',.001)
for y in [.767,.810]:
    box('tin_label_rule',-1.342,y,-3.121,.002,.003,.071,'ink')
tube('s_curve_leash_hook',[(-1.495,.680,-3.266),(-1.451,.680,-3.266),(-1.441,.695,-3.266),(-1.446,.707,-3.266)],.005,'iron')
tube('broken_in_leather_leash',[(-1.442,.692,-3.266),(-1.423,.654,-3.261),(-1.421,.562,-3.232),(-1.435,.507,-3.224),(-1.445,.537,-3.209),(-1.443,.594,-3.228)],.0084,'rust')
cylinder('leash_clip',-1.442,.516,-3.227,.012,.014,'brass','x',12)
# Framed hand-pinned watch rota, pencil rail, and clipboard.
box('rota_frame',-1.483,.997,-3.531,.044,.302,.232,'trim',.006)
box('rota_paper',-1.458,.997,-3.531,.005,.271,.199,'paper',.001)
for q in range(6):
    y=1.008-float(q)*.022
    box('rota_ruling',-1.454,y,-3.531,.0017,.002,.157,'ink')
    box('rota_pencil_check',-1.453,y+.009,-3.587+rng.uniform(-.008,.008),.0017,.006,.011,'blue',turn=6)
for y in [.883,1.113]:
    cylinder('rota_pin',-1.453,y,-3.531,.0045,.004,'brass','x',8)
box('rear_notice_frame',-.514,.849,-0.96,.388,.396,.030,'pine',.005)
box('rear_notice_cork',-.514,.849,-0.978,.351,.353,.011,'felt',.002)
box('rear_notice_rolled_paper',-.509,.881,-0.987,.206,.229,.004,'paper',.002)
box('rear_map_sheet',-.541,.766,-0.992,.224,.193,.004,'map',.002)
for a,b in [((-.619,.827),(-.590,.793)),((-.590,.793),(-.554,.822)),((-.554,.822),(-.508,.766)),((-.508,.766),(-.459,.762)),((-.603,.718),(-.535,.748)),((-.535,.748),(-.509,.798))]:
    tube('pencil_trail',[(a[0],a[1],-0.995),(b[0],b[1],-0.995)],.0015,'ink')
for x,y,key in [(-.616,.974,'rust'),(-.421,.975,'brass'),(-.642,.833,'blue'),(-.455,.683,'rust')]:
    cylinder('map_pin',x,y,-0.995,.0049,.006,key,'z',10)
for x,y in [(-.596,.905),(-.571,.887),(-.533,.928),(-.501,.899)]:
    box('note_ink_strokes',x,y,-0.991,.041,.0022,.001,'ink')
# Bent beech work chair: clear seat, curved backrest, jointed legs and hardware.
# 138 mm to aisle side: keep the original eye over the seat, but give
# the far-left floor pads a real gap to Zhuchka's full-size bedding.
CHAIR_X=.138
def chair_box(name,x,*args,**kwargs):
    box(name,x+CHAIR_X,*args,**kwargs)
def chair_cylinder(name,x,*args,**kwargs):
    cylinder(name,x+CHAIR_X,*args,**kwargs)
def chair_tube(name,points,*args,**kwargs):
    tube(name,[(x+CHAIR_X,y,z) for x,y,z in points],*args,**kwargs)
for sign in [-1,1]:
    for z,o in [(-3.487,-.025),(-3.096,.036)]:
        chair_tube('chair_turned_leg',[(sign*.228,.028,z+o),(sign*.213,.12,z+o*.7),
             (sign*.202,.366,z),(sign*.193,.436,z)],.024,'pine')
        chair_cylinder('chair_vulcanized_feet',sign*.228,.026,z+o,.026,.016,'dark',segs=12)
    chair_box('chair_side_apron',sign*.193,.409,-3.288,.039,.061,.41,'pine',.009)
    chair_tube('chair_back_upright',[(sign*.192,.398,-3.095),(sign*.197,.562,-3.064),
         (sign*.201,.758,-3.026),(sign*.198,.960,-3.021)],.026,'trim')
    chair_tube('chair_low_stretcher',[(sign*.214,.166,-3.496),(sign*.211,.173,-3.283),
         (sign*.213,.172,-3.075)],.018,'pine')
    for y in [.780,.907]:
        chair_cylinder('chair_back_fastener',sign*.201,y,-2.996,.0085,.007,'brass','z',10)
for z in [-3.497,-3.090]:
    chair_box('chair_front_rear_apron',0,.405,z,.375,.060,.045,'pine',.008)
chair_box('chair_beech_saddle',0,.453,-3.293,.484,.063,.449,'pine',.029)
chair_box('chair_worn_seat_pad',0,.492,-3.287,.433,.048,.399,'felt',.022)
chair_tube('chair_contrast_binding',[(-.203,.495,-3.462),(-.203,.498,-3.123),
     (-.172,.501,-3.102),(.172,.502,-3.102),(.203,.498,-3.123),(.203,.495,-3.462)],.0046,'trim')
for y in [.79,.91]:
    chair_tube('chair_bent_back_rail',[(-.205,y,-3.026),(-.136,y+.013,-3.001),
         (0,y+.024,-2.981),(.136,y+.013,-3.001),(.205,y,-3.026)],.024,'trim')
for x in [-.125,-.041,.041,.125]:
    chair_tube('chair_back_flat_steam_bent_slats',[(x,.645,-3.061),(x,.762,-3.011),
         (x,.907,-2.997)],.018,'pine')

# A utility shelf unit for the back corner, with bent metal and timber details;
# its footprint leaves both the door approach and the right-side aisle clear.
sx,sz=-1.145,-1.333
for x in [sx-.265,sx+.265]:
    for z in [sz-.275,sz+.259]:
        box('utility_unit_uprights',x,.569,z,.040,1.10,.049,'iron',.007)
        box('shelf_floor_shoe',x,.037,z,.064,.029,.065,'dark',.006)
for y in [.185,.553,.935]:
    box('utility_unit_shelf',sx,y,sz,.59,.049,.617,'pine',.012)
    box('utility_timber_fascia',sx,y-.016,sz-.317,.578,.045,.027,'trim',.005)
    for x in [sx-.26,sx+.26]:
        cylinder('utility_shelf_rivet',x,y+.01,sz-.334,.008,.003,'brass','z',10)
for i in range(3):
    st=sx-.155+.153*i
    box('service_parts_tin',st,.634,sz-.119,.131,.119,.182,('blue','olive','rust')[i],.012,turn=(i-1)*4)
    box('tin_press_fit_lid',st,.702,sz-.119,.134,.021,.185,'iron',.006,turn=(i-1)*4)
    box('service_tin_old_label',st,.647,sz-.214,.083,.045,.003,'cream',.004,turn=(i-1)*4)
for i in range(3):
    box('stack_of_folded_service_cloths',sx-.112,.981+i*.025,sz+.031,.295-i*.009,.026,.29,('felt','olive','blue')[i],.012,turn=i*4)
for i in range(5):
    box('hanging_parts_gloves',sx+.15,.982+i*.003,sz-.046+i*.021,.103,.015,.11,'rust',.006,turn=-11+i*2)
# Coat hooks and a draped waxed-canvas apron, with articulated hem and ties.
box('coat_board',.971,1.652,-.965,.856,.142,.043,'pine',.013)
for x in [.603,.786,.97,1.16,1.35]:
    box('coat_hook_mount',x,1.650,-.994,.039,.077,.022,'iron',.007)
    for y in [1.625,1.673]:
        cylinder('coat_hook_screw',x,y,-1.007,.0048,.004,'brass','z',8)
    tube('forged_hook',[(x,1.653,-1.002),(x,1.626,-1.058),(x,1.635,-1.096),
        (x,1.690,-1.107)],.008,'iron')
for i in range(13):
    x=.89+i*.028
    y=1.332+math.cos(i*.38)*.042
    z=-1.08+math.sin(i*1.11)*.016
    box('waxed_canvas_folds',x,y,z,.030,.475+math.sin(i*.32)*.105,.027,'olive',.007,turn=(i-6)*1.6)
tube('apron_cotton_hanger',[(.92,1.52,-1.105),(1.087,1.691,-1.10),(1.20,1.514,-1.09)],.009,'trim')
tube('apron_tie',[(1.18,1.37,-1.106),(1.28,1.34,-1.127),(1.323,1.27,-1.106),
     (1.29,1.164,-1.108),(1.32,1.087,-1.093)],.006,'trim')

# Service radiator and its pipe route hug the side wall; no freestanding
# obstruction in the right-hand walking aisle.
for i in range(10):
    rz=-2.83+i*.087
    tube('radiator_pressed_upright',[(1.411,.195,rz),(1.392,.23,rz),
         (1.390,.535,rz),(1.407,.581,rz)],.027,'cream')
    for y in [.248,.514]:
        box('radiator_stamp_return',1.420,y,rz,.075,.032,.066,'cream',.007)
for y in [.213,.563]:
    tube('radiator_header',[(1.410,y,-2.945),(1.416,y,-2.7),(1.416,y,-1.96)],.033,'cream')
for z in [-2.771,-2.081]:
    box('radiator_wall_hook',1.462,.328,z,.075,.064,.038,'iron',.007)
tube('heating_riser',[(1.416,.214,-1.976),(1.415,.214,-1.818),(1.46,.214,-1.767),
     (1.467,.079,-1.767),(1.467,.033,-1.767)],.020,'iron')
cylinder('radiator_brass_valve_packing',1.414,.585,-2.930,.024,.044,'brass',segs=12)
cylinder('radiator_shutoff_wheel',1.414,.624,-2.930,.034,.014,'rust',segs=16)
# Two-pin painted frame and small stained list filed on the side wall.
box('side_pinwork_back',1.462,1.421,-2.297,.043,.288,.421,'pine',.006)
box('side_pinwork_cork',1.436,1.421,-2.297,.015,.263,.395,'felt',.004)
box('side_maintenance_list',1.426,1.431,-2.244,.009,.196,.146,'paper',.002)
box('side_torn_receipt',1.423,1.412,-2.390,.007,.155,.091,'cream',.002)
for i in range(7):
    box('maintenance_print',1.419,1.498-i*.019,-2.239,.002,.003,.075+i%3*.011,'ink',.001)
for y,z in [(1.52,-2.25),(1.473,-2.386)]:
    cylinder('colored_pin',1.413,y,z,.007,.004,'brass','x',10)
# Authored switch base; interactive lever stays a separate import with its pivot at zero.
box('bakelite_switch_box',-1.47,1.103,-3.396,.051,.080,.065,'cream',.007)
for y in [1.075,1.133]:
    cylinder('switch_cover_screw',-1.441,y,-3.396,.0045,.003,'iron','x',8)
# Cracked Thermos, spare ledgers and pencil materials on the side table, clear of cards.
lathe('bottle_thermos',.678,.787,-4.234,[(.001,.041),(.010,.046),(.145,.044),(.160,.038),(.174,.029)],'olive')
lathe('thermos_ridged_cap',.678,.950,-4.234,[(.002,.030),(.008,.035),(.028,.034),(.033,.026)],'iron')
for y in [.816,.821,.918]:
    cylinder('thermos_rivet_band',.678,y,-4.234,.045,.003,'brass')
box('stacked_ledger_lower',.635,.793,-3.545,.151,.014,.216,'olive',.003,turn=-5)
box('ledger_pageblock',.634,.803,-3.545,.142,.009,.202,'paper',.001,turn=-5)
box('stacked_ledger_upper',.632,.811,-3.539,.151,.012,.214,'rust',.003,turn=-4)
box('ledger_label',.631,.819,-3.529,.103,.003,.035,'paper',turn=-4)
tube('carpenter_pencil',[(.607,.811,-3.433),(.683,.816,-3.468)],.0046,'trim')
tube('pencil_graphite',[(.604,.811,-3.432),(.607,.811,-3.433)],.002,'dark')
# Card rail, inset felt and a contrast stitch, matching board_space at scale .117.
S=.117
O=(0,.705,-3.84)
def tray(n,x,y,z,w,h,d,key,b=0):
    box(n,O[0]+S*x,O[1]+S*y,O[2]+S*z,w*S,h*S,d*S,key,b)
tray('inset_faded_green_felt',0,.80,.15,10.67,.045,5.78,'green_felt',.0013)
for z in [-2.74,3.03]:
    tray('formed_tray_rail',0,.841,z,10.88,.085,.10,'brass',.002)
    tray('linen_board_seam',0,.822,z*.966,10.25,.006,.013,'olive')
for x in [-5.3,5.3]:
    tray('formed_tray_side',x,.842,.15,.10,.09,5.82,'brass',.002)
for x in [-5.23,5.23]:
    for z in [-2.68,2.967]:
        xx, yy, zz=(x*S,.705+.874*S,-3.84+z*S)
        cylinder('tray_corner_pin',xx,yy,zz,.0023,.0013,'chrome',segs=10)
save('keeper-dressing')

# Native gameplay node mounts it at (-.687,1.103,-3.397) and rotates about Z.
box('switch_lever',0,0,0,.014,.036,.027,'warm',.004)
save('keeper-switch-lever')

# Clock in board-space units; the native face stays at (0,.135,.289).
box('beveled_bakelite_alarm_shell',0,0,0,.92,.44,.49,'olive',.055)
box('face_mount_raised_rail',0,.112,.245,.746,.255,.070,'iron',.026)
box('smoked_numeric_window',0,.133,.284,.622,.154,.006,'dark',.009)
box('gasket_top',0,.230,.245,.720,.018,.024,'chrome',.006)
for x in [-.302,.302]:
    box('rubber_alarm_foot',x,-.229,.02,.111,.035,.339,'dark',.012)
    box('alarm_knurled_key',x*.83,.253,-.048,.181,.076,.139,'brass',.020)
    for yy in [-.140,.173]:
        cylinder('alarm_slot_screw',x*1.17,yy,.274,.021,.017,'brass','z',10)
for x in [-.195,-.130,-.065,0,.065,.130,.195]:
    box('rear_clock_vent',x,.031,-.251,.036,.106,.007,'dark',.009)
save('keeper-clock')

# Actual exterior roof and a separate timber interior-facing landing surface.
box('ceiling_sarking',0,2.166,zm,3.088,.038,3.60,'cream',.005)
box('coated_folded_roof',0,2.218,zm,3.248,.092,3.784,'iron',.025)
for i in range(22):
    x=-1.545+i*.147
    box('folded_standing_seam',x,2.269,zm,.021,.019,3.733,'chrome',.004)
for z in [zf-.178,zr+.179]:
    box('roof_folded_drip_edge',0,2.185,z,3.241,.105,.032,'iron',.008)
tube('rainwater_downpipe',[(1.604,2.205,zf-.155),(1.615,1.974,zf-.155),
     (1.600,1.858,zf-.111),(1.600,.197,zf-.111),(1.601,.161,zf-.181)],.023,'iron')
for y in [.53,1.55]:
    cylinder('downpipe_hanger',1.60,y,zf-.114,.032,.025,'chrome',segs=14)
for i in range(15):
    box('tongued_ceiling_lining',0,2.145,zf+.113+i*.233,3.01,.047,.227,
        'cream',.003)
for z in [-4.277,-3.49,-2.61,-1.75,-1.017]:
    box('mortised_ceiling_tie',0,2.092,z,3.018,.083,.072,'pine',.01)
    for x in [-1.44,1.44]:
        cylinder('ceiling_tie_pin',x,2.047,z,.010,.007,'iron',segs=8)
save('keeper-roof')
