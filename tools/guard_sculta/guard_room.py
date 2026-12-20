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
    "faded": ("7b8b7b", .88, 0), "paint_high": ("8d9681", .91, 0),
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

# 1.50 m clear inside width and depth. x +/-0.75 bounds, rear z=-2.85.
# Keep the real window's jamb and exact opening/sash mounts and living gameplay anchors.
zf=-4.4
box('structural_floor',0,-.045,-3.62,1.63,.085,1.70,'floor_dark',.020)
for sign in [-1,1]:
    x=sign*.79
    for q in range(12):
        y=.089+q*.178
        box('tung_and_groove_siding',x,y,-3.62,.078,.172,1.65,'faded' if q%4 else 'paint_high',.006)
        for z in [-4.25,-2.97]:
            cylinder('board_peg',sign*.750,y,z,.0042,.0027,'iron','x',8)
    box('waxed_baseboard',sign*.744,.063,-3.62,.040,.093,1.53,'pine',.005)
    box('upper_cornice',sign*.749,2.088,-3.62,.034,.045,1.53,'trim',.005)
    box('corner_cover',sign*.735,1.05,-2.905,.046,2.055,.046,'pine',.004)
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
box('oiled_sill',0,1.173,zf+.043,.845,.060,.24,'trim',.011)
box('window_header',0,1.818,zf,.81,.042,.137,'cream',.007)
tube('curtain_rail',[(-.64,1.86,zf+.11),(.64,1.86,zf+.11)],.007,'chrome')
for q in range(11):
    box('rear_cladding',0,.103+q*.194,-2.81,1.65,.190,.094,'faded' if q%4 else 'paint_high',.005)
for x in [-.348,.332]:
    box('door_casing',x,1.02,-2.866,.045,2.05,.049,'pine',.005)
box('door_lintel',-.009,2.048,-2.867,.722,.052,.044,'pine',.006)
box('recessed_door',-.01,1.021,-2.878,.631,2.016,.031,'pine',.010)
for y in [.49,1.50]:
    box('raised_door_panel',-.01,y,-2.904,.511,.808,.023,'trim',.013)
box('lock_backplate',.250,.954,-2.909,.052,.103,.015,'iron',.007)
tube('drop_latch',[(.250,.979,-2.929),(.222,.979,-2.947),(.161,.979,-2.949)],.009,'brass')
for y in [.24,1.81]:
    box('door_hinge_leaf',-.319,y,-2.920,.067,.084,.013,'iron',.002)
    cylinder('door_hinge_knuckle',-.319,y,-2.931,.009,.094,'brass',segs=10)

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
box('paper_shelf',-.656,1.035,-3.244,.196,.035,.371,'pine',.007)
for side in [-1,1]:
    tube('paper_shelf_bracket',[(-.744,.944,-3.244+side*.141),(-.744,1.017,-3.244+side*.141),(-.574,1.017,-3.244+side*.141)],.009,'iron')
for q in range(5):
    box('folded_newspaper',-.653,1.060+.006*q,-3.235+.004*q,.145,.013,.245,'paper' if q%2 else 'cream',.002,-3+q)
for col in range(3):
    for line in range(9):
        box('newsprint_column',-.704+col*.05,1.091,-3.314+line*.019,rng.uniform(.028,.040),.0014,.0023,'ink')
box('headline',-.653,1.091,-3.333,.129,.0015,.008,'dark')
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

# Dressing grouped into surfaces; no lamp/switch/dog gameplay nodes in the pack.
box('floor_underlay',0,.002,-3.596,1.49,.018,1.49,'floor_dark')
for q in range(10):
    x=-.673+q*.149
    place=rng.uniform(-3.92,-3.28)
    for lo,hi in [(-4.339,place-.002),(place+.002,-2.853)]:
        box('oiled_broken_joint_floorboard',x,.014,(lo+hi)*.5,.145,.012,hi-lo,['floor','floor_light','floor_dark'][q%3],.0012)
        for z in [lo+.021,hi-.021]:
            cylinder('dark_floorboard_nails',x-.045,.021,z,.0027,.0015,'dark',segs=6)
# Frayed utility textile; not the dog's cushion.
box('utility_runner',.251,.024,-3.116,.429,.016,.432,'felt',.004)
for z in [-3.310,-3.292,-2.959,-2.941]:
    box('runner_woven_band',.251,.033,z,.421,.0035,.004,'trim')
for a in range(23):
    x=.045+a*.0184
    for z in [-2.895,-3.336]:
        box('runner_hemp_fringe',x,.026+rng.uniform(-.002,.003),z,.0044,.004,.021+rng.random()*.016,'paper',turn=rng.uniform(-8,8))
# Left dog shelf, hand-painted packet, hooks and leather lead.
box('dog_shelf_lipped',-.664,.718,-3.122,.166,.035,.283,'pine',.006)
box('dog_shelf_lip',-.578,.720,-3.122,.018,.036,.281,'trim',.004)
for z in [-3.221,-3.025]:
    tube('shepherd_shelf_brackets',[(-.742,.617,z),(-.742,.701,z),(-.593,.701,z)],.008,'iron')
box('biscuit_tin_body',-.651,.788,-3.122,.109,.095,.102,'blue',.009)
box('rolled_tin_cover',-.651,.841,-3.122,.117,.017,.108,'iron',.006)
box('biscuit_label_paper',-.594,.788,-3.121,.003,.043,.076,'paper',.001)
for y in [.767,.810]:
    box('tin_label_rule',-.592,y,-3.121,.002,.003,.071,'ink')
tube('s_curve_leash_hook',[(-.745,.680,-3.266),(-.701,.680,-3.266),(-.691,.695,-3.266),(-.696,.707,-3.266)],.005,'iron')
tube('broken_in_leather_leash',[(-.692,.692,-3.266),(-.673,.654,-3.261),(-.671,.562,-3.232),(-.685,.507,-3.224),(-.695,.537,-3.209),(-.693,.594,-3.228)],.0084,'rust')
cylinder('leash_clip',-.692,.516,-3.227,.012,.014,'brass','x',12)
# Framed hand-pinned watch rota, pencil rail, and clipboard.
box('rota_frame',-.733,.997,-3.531,.044,.302,.232,'trim',.006)
box('rota_paper',-.708,.997,-3.531,.005,.271,.199,'paper',.001)
for q in range(6):
    y=1.008-float(q)*.022
    box('rota_ruling',-.704,y,-3.531,.0017,.002,.157,'ink')
    box('rota_pencil_check',-.703,y+.009,-3.587+rng.uniform(-.008,.008),.0017,.006,.011,'blue',turn=6)
for y in [.883,1.113]:
    cylinder('rota_pin',-.703,y,-3.531,.0045,.004,'brass','x',8)
box('rear_notice_frame',-.514,.849,-2.890,.388,.396,.030,'pine',.005)
box('rear_notice_cork',-.514,.849,-2.908,.351,.353,.011,'felt',.002)
box('rear_notice_rolled_paper',-.509,.881,-2.917,.206,.229,.004,'paper',.002)
box('rear_map_sheet',-.541,.766,-2.922,.224,.193,.004,'map',.002)
for a,b in [((-.619,.827),(-.590,.793)),((-.590,.793),(-.554,.822)),((-.554,.822),(-.508,.766)),((-.508,.766),(-.459,.762)),((-.603,.718),(-.535,.748)),((-.535,.748),(-.509,.798))]:
    tube('pencil_trail',[(a[0],a[1],-2.925),(b[0],b[1],-2.925)],.0015,'ink')
for x,y,key in [(-.616,.974,'rust'),(-.421,.975,'brass'),(-.642,.833,'blue'),(-.455,.683,'rust')]:
    cylinder('map_pin',x,y,-2.925,.0049,.006,key,'z',10)
for x,y in [(-.596,.905),(-.571,.887),(-.533,.928),(-.501,.899)]:
    box('note_ink_strokes',x,y,-2.921,.041,.0022,.001,'ink')
# Authored switch base; interactive lever stays a separate import with its pivot at zero.
box('bakelite_switch_box',-.720,1.103,-3.396,.051,.080,.065,'cream',.007)
for y in [1.075,1.133]:
    cylinder('switch_cover_screw',-.691,y,-3.396,.0045,.003,'iron','x',8)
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
