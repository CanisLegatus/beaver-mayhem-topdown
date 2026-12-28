"""R14 physical boundary. Authored corrugation, welded frames and original
teal material/UV scale. Infill existing visible holes without duplicate posts;
two independently mounted gate leaves use their existing eastern jambs."""
from pathlib import Path
src=Path('tools/guard_sculta/guard_transfer_yard_r11.py').read_text()
exec(compile(src[:src.index('# FRONT:')],'authored existing guard materials','exec'))
OUT=Path('.r14-work/perimeter').resolve()
OUT.mkdir(parents=True,exist_ok=True)
# These names are the same live R12 material override keys; their exact
# textures already ship and are shared at runtime. Do not copy their PNGs
# into the new glTF scene, keeping the APK increase to geometry only.
for key in ['teal','teal2','concrete']:
    for node in list(materials[key].node_tree.nodes):
        if node.type in ['TEX_IMAGE','NORMAL_MAP']:
            materials[key].node_tree.nodes.remove(node)

def leaf(x0,z0,x1,z1):
    a=Vector((x0,0,z0));b=Vector((x1,0,z1));dv=b-a
    axis=dv.normalized();normal=Vector((-axis.z,0,axis.x))
    # Factory rolled profile, individual panel bends; no old props or posts.
    count=max(1,math.ceil(dv.length/.22))
    for j in range(count):
        p0=a+dv*j/count;p1=a+dv*(j+1)/count
        curve=[p0,p0+(p1-p0)*.20+normal*.021,p0+(p1-p0)*.80+normal*.021,p1]
        verts=[tuple(p+Vector((0,y,0))+normal*depth) for depth in [-.008,.008] for y in [.18,1.83] for p in curve]
        faces=[(k,k+1,k+5,k+4) for k in range(3)]+[(k+12,k+13,k+9,k+8) for k in range(3)]
        for k in range(3):faces.extend([(k,k+8,k+9,k+1),(k+4,k+5,k+13,k+12)])
        faces.extend([(0,4,12,8),(3,11,15,7)])
        direct('teal' if j%5 else 'teal2',verts,faces)
    # Continuous rail, same top and bottom as neighboring perimeter.
    for y in [.22,1.82]:
        bar('steel',(x0,y,z0),(x1,y,z1),.027,8)
    for p in [a+dv*.04,b-dv*.04]:
        bar('steel',(p.x,.18,p.z),(p.x,1.85,p.z),.028,8)
    for k in [.27,.73]:
        p=a+dv*k
        for y in [.23,1.80]:bar('zinc',tuple(p+Vector((0,y,0))-normal*.035),tuple(p+Vector((0,y,0))+normal*.035),.014,6)

# Corresponding end posts already exist in keeper-walk-site and waste-yard.
for s in [-1,1]:
    zone='R14 continuous side infill '+str(s)
    leaf(s*8,-16.88,s*8,-15.58)
    # The outer screen is aesthetic only; no walkable hole in inner fence.
export('keeper-perimeter-r14.glb')
# Back central gap is permanently enclosed now; the actual vehicular gate is to east.
zone='R14 rear fence closed'
leaf(-1.53,5.63,1.53,5.63)
# Central joined span receives one structural post (no duplication at ends).
box('concrete',0,.09,5.63,.24,.18,.24,.018)
bar('steel',(0,.12,5.63),(0,1.94,5.63),.049,8)
box('zinc',0,1.94,5.63,.108,.036,.108,.008)

# The openable eastern corridor occupies the former 2.53 m gap exactly.
# North/south leaves turn from fixed existing jambs about independent Y axes.
for key,z0,z1 in [('North',3.13,4.355),('South',4.375,5.60)]:
    zone='R14 vehicle leaf '+key
    leaf(7.75,z0,7.75,z1)
    # diagonal back brace has actual metal section welded to the frame.
    if key=='North':za,zb=z0+.08,z1-.06
    else:za,zb=z1-.08,z0+.06
    bar('steel',(7.706,.29,za),(7.706,1.75,zb),.020,8)
    # Two real hinge knuckles anchored to the stationary jamb.
    pivot=z0 if key=='North' else z1
    for y in [.41,1.55]:
        box('steel',7.75,y,pivot,.086,.092,.057,.007)
        bar('zinc',(7.75,y-.065,pivot),(7.75,y+.065,pivot),.031,10)
    # Latch/handle at meeting stile, visible both directions.
    end=z1 if key=='North' else z0
    box('steel',7.75,1.03,end,.055,.16,.12,.008)
    for dx in [-.065,.065]:
        bar('zinc',(7.75+dx,.99,end-.06),(7.75+dx,1.11,end-.06),.022,10)
export('vehicle-gate-r14.glb')
