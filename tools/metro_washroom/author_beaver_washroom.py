"""Blender 4.x, no imported stock geometry. Coordinates in game metres (x, y-up, z).
Hand-profiled sanitary porcelain, fitted brass plumbing and timber joinery.
Run: blender -b -t 2 -P author_beaver_washroom.py -- /tmp/output.glb
"""
import bpy, math, sys, random
from mathutils import Vector
from math import sin,cos,pi
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(name,c,r=.56,m=0):
    a=bpy.data.materials.new(name);a.diffuse_color=(*c,1);a.use_nodes=True
    p=a.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;p.inputs['Metallic'].default_value=m
    return a
glaze=mat('Warm ivory glazed pottery',(.72,.74,.62),.26); interior=mat('Interior wet glaze',(.52,.61,.53),.24)
water=mat('Shallow greenish water',(.19,.31,.277),.22,.13); seat=mat('Sealed forest-green oak',(.085,.18,.12),.34)
oak=mat('Oiled beaver oak',(.30,.145,.054),.61); oakend=mat('Dark end grain',(.142,.069,.032),.68)
brass=mat('Brushed brass fittings',(.52,.325,.098),.29,.70); bright=mat('Polished brass edges',(.68,.47,.205),.25,.62)
iron=mat('Dark screwed cast fittings',(.082,.083,.061),.45,.53); paper=mat('Flax paper',(.82,.76,.61),.83); soap=mat('Olive willow soap',(.46,.51,.245),.47)
mirror=mat('Silvered smoked mirror',(.33,.44,.40),.24,.60); mirrorlight=mat('Soft mirror tint',(.44,.55,.49),.31,.45)
grout=mat('Warm dark grout',(.095,.12,.099),.84); clay=[mat('Hand glazed tile '+str(i),c,.44+i*.035) for i,c in enumerate([(.164,.276,.209),(.188,.306,.23),(.22,.327,.246),(.14,.226,.183)])]
sand=mat('Willow ochre tile',(.43,.328,.171),.60); pale=mat('Pale slip inlay',(.67,.62,.44),.60); drain=mat('Drain apertures',(.039,.042,.034),.75)
txt=mat('Glazed ceramic lettering',(.10,.24,.17),.47)
def xyz(p):return (p[0],-p[2],p[1])
def mesh(n,v,f,m,smooth=False):
    a=bpy.data.meshes.new(n);a.from_pydata([xyz(p) for p in v],[],f);a.update()
    o=bpy.data.objects.new(n,a);bpy.context.collection.objects.link(o);o.data.materials.append(m)
    for p in o.data.polygons:p.use_smooth=smooth
    return o
def rings(n,rs,m,seg=36,caps=True): # each rs: x,y,z,rx,rz (elliptic, x is lengthwise)
    v=[(x+rx*cos(i*2*pi/seg),y,z+rz*sin(i*2*pi/seg)) for x,y,z,rx,rz in rs for i in range(seg)]
    f=[(j*seg+i,(j+1)*seg+i,(j+1)*seg+(i+1)%seg,j*seg+(i+1)%seg) for j in range(len(rs)-1) for i in range(seg)]
    if caps:f += [tuple(range(seg)),tuple((len(rs)-1)*seg+i for i in reversed(range(seg)))]
    return mesh(n,v,f,m,True)
def rectring(cx,cy,cz,rx,rz,rr,segments=4):
    out=[]
    for a,b,off in [(1,1,0),(-1,1,pi/2),(-1,-1,pi),(1,-1,3*pi/2)]:
        for i in range(segments+1):
            t=off+pi/2*i/segments;out.append((cx+a*(rx-rr)+rr*cos(t),cy,cz+b*(rz-rr)+rr*sin(t)))
    return out
def panel(n,c,d,m,b=.018):
    x,y,z=c;dx,dy,dz=[u/2 for u in d]
    v=[(x+i*dx,y+j*dy,z+k*dz) for j in (-1,1) for k in (-1,1) for i in (-1,1)]
    f=[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    o=mesh(n,v,f,m)
    if b:
        bev=o.modifiers.new('Hand eased edges','BEVEL');bev.width=b;bev.segments=1
        w=o.modifiers.new('Weighted face normals','WEIGHTED_NORMAL');w.keep_sharp=True
    return o
def tank(n,cx,z,levels,m):
    v=[p for y,w,d,r in levels for p in rectring(cx,y,z,w,d,r)]
    seg=len(v)//len(levels)
    f=[(j*seg+i,(j+1)*seg+i,(j+1)*seg+(i+1)%seg,j*seg+(i+1)%seg) for j in range(len(levels)-1) for i in range(seg)]
    f+=[tuple(range(seg)),tuple((len(levels)-1)*seg+i for i in reversed(range(seg)))]
    return mesh(n,v,f,m,True)
def tube(n,coords,r,m,closed=False,res=4):
    cu=bpy.data.curves.new(n,'CURVE');cu.dimensions='3D';cu.resolution_u=res;cu.bevel_depth=r;cu.bevel_resolution=1;cu.use_fill_caps=not closed
    sp=cu.splines.new('BEZIER');sp.bezier_points.add(len(coords)-1)
    for b,p in zip(sp.bezier_points,coords):
        b.co=xyz(p);b.handle_left_type='AUTO';b.handle_right_type='AUTO'
    sp.use_cyclic_u=closed
    ob=bpy.data.objects.new(n,cu);bpy.context.collection.objects.link(ob);ob.data.materials.append(m)
    return ob
def wafer(n,c,r,m,axis='y',depth=.008,nt=20):
    y=Vector(c); v=[]; deltas={'x':(Vector((0,1,0)),Vector((0,0,1)),Vector((1,0,0))),'y':(Vector((1,0,0)),Vector((0,0,1)),Vector((0,1,0))),'z':(Vector((1,0,0)),Vector((0,1,0)),Vector((0,0,1)))}
    a,b,u=deltas[axis]
    for h in [-depth/2,depth/2]:
        for j in range(nt):v.append(y+h*u+r*(cos(j*2*pi/nt)*a+sin(j*2*pi/nt)*b))
    f=[(j,nt+j,nt+(j+1)%nt,(j+1)%nt) for j in range(nt)]+[tuple(range(nt)),tuple(range(2*nt-1,nt-1,-1))]
    return mesh(n,v,f,m,True)
def bolt(n,p,r,axis='y'):
    wafer(n,p,r,bright,axis,.009,12)
def join(tag,prior):
    obs=[o for o in bpy.context.scene.objects if o not in prior]
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:o.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    bpy.context.object.name=tag
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY",center="BOUNDS")
    # Ensure imported mesh normals face outward incl. interior cutouts.
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
def furniture_start():return set(bpy.context.scene.objects)
for ii,z in enumerate((-6.19,-4.22),1):
    before=furniture_start()
    # Single continuous bowl wall: foot, trap base, bowl flare, rolled rim, interior and submerged throat.
    rs=[(10.215,.066,z,.274,.169),(10.215,.076,z,.293,.177),(10.24,.097,z,.292,.177),(10.25,.139,z,.219,.138),
        (10.245,.18,z,.164,.125),(10.177,.245,z,.193,.147),(10.116,.325,z,.280,.190),(10.101,.416,z,.327,.227),
        (10.106,.446,z,.333,.230),(10.106,.456,z,.325,.223),(10.106,.455,z,.293,.193),(10.103,.438,z,.278,.176),
        (10.120,.356,z,.252,.161),(10.165,.269,z,.163,.104),(10.216,.223,z,.11,.08),(10.231,.206,z,.067,.053)]
    rings('Continuous bowl and floor-mounted trap',rs,glaze)
    rings('Undersurface water seal',[(10.218,.230,z,.095,.063),(10.223,.235,z,.091,.060)],water,28)
    rings('Contour sealed seat and smooth inner rim',[(10.106,.460,z,.326,.228),(10.105,.470,z,.327,.230),(10.105,.488,z,.315,.221),(10.105,.496,z,.299,.209),(10.103,.493,z,.247,.165),(10.099,.482,z,.239,.156),(10.099,.465,z,.245,.162),(10.106,.460,z,.326,.228)],seat,48,False)
    for tz in (z-.142,z+.142):
        panel('Seat hinge backing plate',(10.384,.464,tz),(.075,.019,.063),brass,.008)
        wafer('Seat pivot barrel',(10.391,.489,tz),.022,bright,'z',.06,16)
        bolt('Brass fixture floor cap',(10.27,.087,tz),.016)
    tank('Porcelain rear deck seats the cistern onto the bowl and conceals the joint',10.462,z,
        [(.296,.097,.100,.029),(.339,.142,.149,.037),(.425,.186,.181,.045),(.454,.206,.188,.052),(.476,.187,.178,.050)],glaze)
    tank('Sanitary gravity cistern',10.69,z,[(.448,.121,.189,.035),(.461,.143,.215,.038),(.742,.151,.228,.045),(.80,.147,.226,.040),(.827,.137,.216,.038)],glaze)
    tank('Fitted cistern lid and lid seam',10.69,z,[(.822,.151,.229,.04),(.835,.159,.235,.047),(.855,.154,.230,.041),(.861,.143,.217,.037)],glaze)
    wafer('Flush rosette',(10.532,.751,z+.11),.034,bright,'x',.015)
    tube('Cast flush paddle',[(10.530,.75,z+.11),(10.502,.75,z+.11),(10.489,.755,z+.05)],.013,brass)
    wafer('Wall plumbing socket',(10.89,.27,z+.201),.042,iron,'x',.019)
    tube('Cold water inlet',[(10.878,.27,z+.2),(10.855,.27,z+.2),(10.793,.29,z+.2),(10.784,.36,z+.2),(10.777,.463,z+.2)],.016,brass)
    wafer('Stop valve wheel',(10.781,.351,z+.233),.023,seat,'z',.019)
    # Paper held by a real L bracket, fitted against side divider towards the front of the stall.
    wz=-7.367 if ii==1 else -5.077
    panel('Wall paper holder backplate',(9.39,.720,wz),(.165,.102,.018),oakend,.006)
    tube('Fixed paper spindle',[(9.318,.715,wz+.015),(9.309,.729,wz+.064),(9.337,.742,wz+.103),(9.45,.742,wz+.103)],.011,brass)
    wafer('Flax paper roll',(9.393,.742,wz+.115),.052,paper,'x',.107,24)
    wafer('Dark open paper core',(9.449,.742,wz+.115),.020,oakend,'x',.006,18)
    mesh('Folded free edge',[(9.34,.754,wz+.164),(9.446,.754,wz+.164),(9.439,.667,wz+.166),(9.345,.654,wz+.159)],[(0,1,2,3)],paper)
    panel('Hook brass rosette',(8.41,1.59,wz),(.069,.09,.019),brass,.008)
    tube('Bent coat hook',[(8.406,1.574,wz+.011),(8.405,1.563,wz+.048),(8.414,1.578,wz+.087),(8.420,1.608,wz+.089)],.012,bright)
    join('03_Ceramic_WC_%s'%(ii),before)
# Twin exposed carpentered vanity; separate enamel bowl, integrated tap, open furniture joinery.
for j,x in enumerate((6.27,7.22),1):
    before=furniture_start();z=-7.110
    # Slab apron cut through for real bowl, not a solid board through the drain.
    v=[];seg=36
    for yy,inner in ((.708,False),(.798,False),(.798,True),(.708,True)):
        for t in (i*2*pi/seg for i in range(seg)):
            a,b=cos(t),sin(t)
            if inner:rx,ry=.285,.179
            else:
                r=min(.38/max(.0001,abs(a)),.221/max(.0001,abs(b)))
                rx=ry=r
            v.append((x+rx*a,yy,z+ry*b))
    faces=[(j*seg+i,((j+1)%4)*seg+i,((j+1)%4)*seg+(i+1)%seg,j*seg+(i+1)%seg) for j in range(4) for i in range(seg)]
    mesh('Quarter-sawn apron with open sanitary cut-out',v,faces,oak)
    for side in (-1,1):
        a=x+side*.325
        panel('Tongued support beam',(a,.417,-7.015),(.064,.703,.071),oak,.013)
        panel('Pegged cross brace',(a,.369,-7.171),(.056,.067,.281),oakend,.008)
        wafer('Timber end peg',(a,.763,-6.944),.021,oakend,'z',.009,14)
    panel('Wiped base shelf',(x,.324,-7.148),(.624,.029,.319),oak,.004)
    for i in range(4):
        panel('Visible oil and end-grain slat',(x-.226+i*.152,.343,-7.15),(.135,.016,.308),oakend if i==0 else oak,.005)
    rs=[(x,.753,z,.242,.149),(x,.77,z,.271,.171),(x,.823,z,.300,.195),(x,.851,z,.305,.200),
        (x,.867,z,.299,.191),(x,.870,z,.268,.162),(x,.858,z,.244,.145),(x,.811,z,.192,.112),(x,.773,z,.057,.048)]
    rings('Integrated glazed porcelain washbowl and actual recessed cavity',rs,glaze)
    wafer('Brass drain grid',(x,.774,z),.045,brass,'y',.004,22)
    for i in range(6):wafer('Drain grid dark bore',(x+.022*cos(i*pi/3),.777,z+.022*sin(i*pi/3)),.0043,drain,'y',.003,10)
    wafer('Bridge faucet foot',(x,.876,-7.307),.047,bright,'y',.012)
    tube('Rising goose-neck tap',[(x,.873,-7.307),(x,.986,-7.307),(x,1.032,-7.277),(x,1.013,-7.222),(x,.973,-7.207)],.019,brass)
    wafer('Spout aerator',(x,.968,-7.207),.023,bright,'y',.012,16)
    wafer('Crosshead valve base',(x+.126,.881,-7.28),.026,brass,'y',.011,18)
    tube('Valve stem',[(x+.126,.878,-7.28),(x+.126,.925,-7.28)],.013,bright)
    for m in (-1,1):tube('Valve cross grip',[(x+.126-.032*m,.929,-7.28),(x+.126,.927,-7.28),(x+.126,.929,-7.28+.034*m)],.009,brass)
    tube('Wall fitted waste P-trap',[(x,.757,z),(x,.645,z),(x,.533,z+.021),(x,.481,z-.025),(x,.498,z-.093),(x,.578,z-.111),(x,.574,-7.405)],.029,brass)
    wafer('Trap wall flange',(x,.575,-7.399),.054,iron,'z',.016)
    panel('Hand-carved mirror bezel',(x,1.435,-7.389),(.582,.676,.036),oakend,.024)
    panel('Smoked silvered glass',(x,1.435,-7.366),(.526,.620,.014),mirror,.017)
    panel('Shallow matte mercury polishing facet',(x-.182,1.435,-7.357),(.022,.56,.0012),mirrorlight,.0005)
    for d in (-1,1):bolt('Brass mirror tack',(x+.27*d,1.176,-7.357),.012,'z')
    panel('Removable soap tray',(x+.265,.845,-7.315),(.117,.028,.105),brass,.015)
    panel('Leaf pressed soap',(x+.264,.868,-7.31),(.088,.028,.065),soap,.011)
    join('02_Handwash_%s'%(j),before)

# Warm dark green hand-glazed brick panels, bright lime edge and visibly spaced grout.
before=furniture_start();rng=random.Random(3017)
for z0,z1 in ((-7.385,-5.24),(-5.09,-3.22)):
    # Low back-wall tile, non-slip splash panel and end cap caulk.
    panel('Wet coaming substrate',(10.886,.545,(z0+z1)/2),(.026,1.09,z1-z0),grout,.006)
    for j in range(6):
        w=(z1-z0)/12;off=(j%2)*w*.5
        for i in range(13):
            a=max(z0,z0+i*w-off);b=min(z1,z0+(i+1)*w-off)
            if b-a>.06:panel('Glazed wall tile',(10.861,.096+j*.165,(a+b)/2),(.018,.158,b-a-.009),clay[rng.randrange(4)],.005)
    panel('Routed ivory tile cap',(10.847,1.107,(z0+z1)/2),(.052,.038,z1-z0),pale,.008)
    # Herringbone-toned ceramic spill zone, well inside the door arcs.
    xa,xb=8.24,10.891
    panel('Stall ceramic grout bed',((xa+xb)/2,.051,(z0+z1)/2),(xb-xa,.018,z1-z0),grout,.002)
    for i in range(9):
        for j in range(7):
            dx=(xb-xa)/9;dz=(z1-z0)/7
            m=clay[rng.randrange(4)] if (i+j)%5 else sand
            panel('Hex colour checked slip tile',(xa+(i+.5)*dx,.064,z0+(j+.5)*dz),(dx-.009,.012,dz-.009),m,.004)
    panel('Floor edge bevel',(xa,.062,(z0+z1)/2),(.053,.020,z1-z0),oakend,.005)
join('01_Ceramic_Wet_Stall_Walls_and_Floors',before)

before=furniture_start()
panel('Shared basin glazed backsplash substrate',(6.745,1.019,-7.415),(1.83,.256,.024),grout,.005)
for i in range(11):
    for j in range(2):
        panel('Hand glazed backsplash brick',(5.92+i*.164,.958+j*.123,-7.394),(.156,.114,.019),clay[(i+2*j)%4],.005)
panel('Backsplash edge',(6.75,1.154,-7.389),(1.84,.028,.040),pale,.008)
join('01_Backsplash',before)
out=sys.argv[sys.argv.index('--')+1]
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_apply=True, export_animations=False, export_yup=True)
