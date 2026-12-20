"""Parametric repose sculpt for Zhuchka. Geometry is modeled in Sculta 0.4.7."""
from pathlib import Path
import math
import random
import subprocess
import sys

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
cli = sys.argv[2]
standing = "standing" in sys.argv[3:]
high = "high" in sys.argv[3:]
props_only = "props" in sys.argv[3:]
with_y = .232 if standing else 0.
pose = "standing" if standing else "rest"
faces = 28000 if high else 7500
palette = {
    "coat": (.84, .74, .62), "leather": (.29, .095, .052),
    "brass": (.55, .34, .14), "nostril": (.028, .020, .016),
    "nose": (.083, .066, .053), "nasal_leather": (.090,.076,.061), "lid": (.19, .113, .064),
    "eyeglass": (.40, .308, .239), "iris": (.62, .39, .21),
    "pupil": (.042, .027, .019), "glint": (.9, .8, .64),
    "canvas": (.45, .34, .24), "stitch": (.67, .48, .32),
    "tooth": (.68, .59, .43), "tongue": (.43, .22, .18), "whisker": (.60, .54, .45), "muzzle_hair": (.59,.57,.52), "guard_hair": (.41,.28,.18), "rim": (.22, .37, .33), "bowl": (.70, .62, .49), "water": (.30, .32, .35),
}

def xyz(x,y,z):
    return x,-z,y

def f(a):
    if isinstance(a,list):return "["+",".join(map(f,a))+"]"
    if isinstance(a,tuple):return "("+",".join(map(f,a))+")"
    return f"{a:.6f}".rstrip("0").rstrip(".") if a else "0"

def ell(x,y,z,rx,ry,rz,tilt=0,seg=14,rings=8,yaw=0):
    return f"sphere(1,segs={seg},rings={rings}) | scale{f((rx,rz,ry))}" + (f" | rot(0,{tilt},{yaw})" if tilt or yaw else "") + f" | move{f(xyz(x,y,z))}"

def tube(pts,r):
    return f"tube({f([xyz(*p) for p in pts])},r={r})"

def ring(a,b,x=0,y=0,n=24):
    return [(x+a*math.cos(2*math.pi*i/n),y+b*math.sin(2*math.pi*i/n)) for i in range(n)]

def along(rows):
    # Local Sculta z rotates to Godot x, ring co-ordinates become y and z.
    rr=[(x,ring(ry,rz,-y,-z)) for x,y,z,ry,rz in rows]
    return "loft("+f(rr)+") | rot(0,90,0)"

def upright(rows):
    return "loft("+f([(y,ring(rx,rz,x,-z,20)) for y,x,z,rx,rz in rows])+")"

rows=['units("m")']
def part(n,expr,color=None):
    if color:
        metal=.45 if color in {"brass","bowl"} else 0
        rough=.20 if color in {"nose","iris","pupil","water","nasal_leather","eyeglass"} else .79
        expr+=f' | mat("{color}", color={f(palette[color])}, metallic={metal}, roughness={rough})'
    rows.append(f'{n} = {expr}')

# A lofted spine from rump to skull, not an array of independent spheres.
# Preserve a rib bottom, tucked flank, high withers and forward thorax.
part("_trunk", along([
    (-.305,.145,.020,.039,.037),(-.280,.142,.017,.087,.085),
    (-.232,.149,.013,.106,.099),(-.177,.149,.010,.099,.100),
    (-.124,.153,.008,.092,.096),(-.068,.169,.003,.115,.106),
    (-.006,.181,.002,.122,.114),(.057,.201,.002,.133,.107),
    (.112,.211,.001,.131,.086),(.156,.238,.003,.113,.070),
    (.194,.261,.003,.082,.060),(.218,.293,.003,.046,.039),
]) + f" | move(0,0,{with_y})")
part("_neck",upright([
    (.165,.120,.002,.064,.067),(.203,.140,.002,.089,.073),
    (.246,.162,.003,.077,.066),(.290,.188,.005,.071,.061),
    (.337,.204,.004,.064,.062),(.372,.225,.006,.052,.054),
    (.395,.232,.006,.037,.036),
]) + f" | move(0,0,{with_y})")
part("_head",along([
    (.152,.382,.004,.037,.037),(.175,.389,.004,.074,.061),
    (.207,.391,.004,.074,.073),(.237,.388,.003,.068,.071),
    (.258,.381,.004,.058,.065),(.280,.369,.003,.052,.055),
    (.303,.359,.003,.043,.045),(.328,.360,.001,.035,.038),
    (.350,.364,0,.029,.035),(.372,.365,0,.022,.028),
    (.383,.367,0,.012,.018),
]) + f" | move(0,0,{with_y})")
part("_jaw",along([
    (.231,.345,.004,.040,.052),(.268,.335,.003,.026,.046),
    (.291,.333,.003,.021,.037),(.321,.337,0,.017,.032),
    (.353,.340,0,.012,.026),(.370,.348,0,.009,.022),
]) + f" | move(0,0,{with_y})")
paws_toes=[]
for s,k in ((-1,"l"),(1,"r")):
    off=.023 if k=="r" and not standing else 0
    q=lambda n:n*s
    if standing:
        # Elbow lies behind scapula, angled hock lies behind the stifle.
        # All paws plant on the same origin plane. The thinnest profiles
        # are wrists/hock, not a row of spherical knees.
        part(f"_fore_{k}",upright([(y,x,q(z),rx,rz) for y,x,z,rx,rz in [
            (.011,.135,.087,.033,.015),(.020,.143,.087,.055,.030),
            (.045,.142,.086,.055,.033),(.069,.127,.086,.038,.025),
            (.112,.118,.085,.023,.021),(.174,.103,.083,.024,.022),
            (.226,.078,.081,.027,.025),(.274,.063,.078,.039,.037),
            (.315,.073,.076,.044,.040),(.373,.092,.073,.060,.043),
            (.425,.097,.068,.063,.045),(.464,.090,.059,.042,.030),
        ]]))
        part(f"_hind_{k}",upright([(y,x,q(z),rx,rz) for y,x,z,rx,rz in [
            (.010,-.217,.107,.033,.016),(.019,-.206,.105,.052,.026),
            (.045,-.208,.103,.053,.029),(.069,-.229,.101,.032,.024),
            (.115,-.242,.100,.022,.021),(.152,-.227,.100,.025,.023),
            (.210,-.168,.097,.030,.026),(.269,-.125,.096,.043,.036),
            (.305,-.153,.086,.055,.045),(.355,-.207,.075,.069,.049),
            (.405,-.224,.073,.067,.043),(.448,-.224,.069,.045,.029),
        ]]))
    else:
        part(f"_fore_{k}",along([
            (.040,.137,q(.065),.064,.045),(.079,.096,q(.073),.062,.043),
            (.134,.069,q(.083),.035,.030),(.168,.057,q(.084),.024,.023),
            (.212,.051,q(.086),.020,.020),(.258+off,.052,q(.088),.020,.025),
            (.291+off,.052,q(.089),.023,.033),(.322+off,.050,q(.090),.021,.033),
            (.345+off,.052,q(.090),.014,.024),(.353+off,.053,q(.090),.010,.012)
        ]))
        part(f"_hind_{k}",along([
            (-.282,.097,q(.062),.033,.035),(-.256,.112,q(.074),.070,.049),
            (-.213,.120,q(.084),.076,.054),(-.171,.101,q(.104),.063,.045),
            (-.154,.071,q(.119),.035,.037),(-.115,.061,q(.120),.024,.032),
            (-.085,.057,q(.116),.023,.033),(-.055,.052,q(.111),.018,.027),
            (-.038,.052,q(.111),.010,.014),
        ]))
    # Pads and claw tips are real meshes, but tightly planted to the pose.
    # Each toe has a different taper and nail length.
    near_front=(.182 if standing else .344+off,.086 if standing else .09)
    near_rear=(-.157 if standing else -.044,.107 if standing else .111)
    for foot,(base,zside) in enumerate([near_front,near_rear]):
        for toe in range(4):
            side=zside+(toe-1.5)*.014
            x=base-(.008 if toe in [0,3] else 0)
            h=.031 if standing else .048
            toe_name=f"_toe_{k}_{foot}_{toe}"
            part(toe_name,ell(x-.009,h-.001,q(side),.023,.0136,.0086,-6,12,8))
            paws_toes.append(toe_name)
            part(f"claw_{k}_{foot}_{toe}",ell(x+.009,h-.002,q(side),.0085,.0034,.0038,6,8,4),"nose")
        h=.013 if standing else .040
        part(f"pad_{k}_{foot}",ell(base-.035,h,q(zside),.025,.008,.018,-5,10,5),"lid")
    # Fold-over spaniel-like ears: near ear tips sideward; far ear has
    # a higher fold ridge and different drape for a lifelike silhouette.
    near=k=="l"
    if near:
        ear=[
            (.312,.158,q(.097),.011,.010),(.335,.148,q(.111),.024,.016),
            (.374,.152,q(.112),.031,.020),(.417,.173,q(.089),.033,.024),
            (.449,.178,q(.069),.027,.023),(.458,.180,q(.058),.014,.014),
        ]
    else:
        ear=[
           (.405,.178,q(.052),.043,.031),(.442,.172,q(.061),.037,.031),
           (.467,.159,q(.074),.036,.025),(.486,.145,q(.085),.027,.021),
           (.508,.141,q(.089),.017,.015),(.520,.140,q(.089),.010,.010),
        ]
    part(f"_ear_{k}",upright(ear)+f" | move(0,0,{with_y})")
    # Almond aperture and softly shaded tissue rather than a dark
    # triangular flat patch around an iris button. The gentle upper
    # fold is part of the continuous body mesh, not a floating wire.
    part(f"_brow_{k}",ell(.249,.4145+with_y,q(.051),.043,.021,.027,10,20,12,yaw=15*s))
    part(f"_cheek_{k}",ell(.254,.372+with_y,q(.050),.039,.028,.026,-9,20,12,yaw=14*s))
    part(f"_upper_fold_{k}",ell(.262,.4130+with_y,q(.0615),.0280,.0090,.0130,6,20,12,yaw=14*s))
    part(f"_lower_fold_{k}",ell(.2635,.3950+with_y,q(.0605),.0220,.0080,.0132,4,20,12,yaw=14*s))
    part(f"_socket_{k}",ell(.268,.4038+with_y,q(.0698),.0225,.0129,.0144,5,24,16,yaw=13*s))
    part(f"globe_{k}",ell(.266,.403+with_y,q(.0527),.0210,.0127,.0132,6,24,16,yaw=14*s),"eyeglass")
    part(f"iris_{k}",ell(.2725,.4037+with_y,q(.065),.0111,.0093,.00265,7,20,13,yaw=14*s),"iris")
if standing:
    part("_tail",tube([(-.251,.374,.026),(-.302,.358,.033),(-.353,.292,.039),(-.408,.244,.055),(-.463,.225,.083)],.026))
    part("_tail_taper",ell(-.468,.226,.083,.044,.020,.023,-8))
else:
    part("_tail",tube([(-.251,.116,.048),(-.300,.105,.066),(-.345,.088,.083),(-.376,.070,.119),(-.377,.054,.157)],.028))
    part("_tail_taper",ell(-.358,.057,.161,.027,.016,.040,-15))
part("_base", "_trunk | add(_neck) | add(_head) | add(_jaw) | add(_fore_l) | add(_fore_r) | add(_hind_l) | add(_hind_r) | add(_ear_l) | add(_ear_r) | add(_brow_l) | add(_brow_r) | add(_cheek_l) | add(_cheek_r) | add(_upper_fold_l) | add(_upper_fold_r) | add(_lower_fold_l) | add(_lower_fold_r) | add(_tail) | add(_tail_taper)"
     + "".join(f" | add({toe})" for toe in paws_toes)
     + " | cut(_socket_l) | cut(_socket_r)")
part("hounds_coat",f"_base | remesh(voxel_size={.0039 if high else .0056}) | subsurf(levels=1) | decimate(faces={faces}) | smooth(angle=76)","coat")
part("_nose_core",along([
    (.352,.366,0,.019,.027),(.365,.367,0,.021,.033),
    (.375,.367,0,.022,.032),(.387,.366,0,.017,.025),
    (.395,.365,0,.011,.018),
]) + f" | move(0,0,{with_y})")
part("_nare_l",ell(.386,.372+with_y,-.0215,.009,.0068,.012,9,20,12,-16))
part("_nare_r",ell(.386,.372+with_y,.0215,.009,.0068,.012,9,20,12,16))
part("wet_nose","_nose_core | cut(_nare_l) | cut(_nare_r) | smooth(angle=56)","nasal_leather")
for s,k in ((-1,"l"),(1,"r")):
    q=lambda n:n*s
    part(f"nostril_{k}",ell(.380,.370+with_y,q(.0164),.0045,.0048,.005,7),"nostril")
    part(f"mouth_{k}",tube([(x,y+with_y,q(z)) for x,y,z in [(.264,.344,.039),(.289,.341,.041),(.317,.343,.035),(.347,.345,.027),(.369,.348,.020)]],.0011),"lid")

    # Whiskers in irregular curved tapered strands, plus few short
    # salt-colored muzzle guards. Roots follow the actual upper lip.
    strands=[
        (.331,.356,.034,.298,.344,.073),
        (.343,.354,.032,.311,.342,.090),
        (.325,.362,.038,.291,.350,.078),
        (.354,.354,.028,.325,.335,.072),
    ]
    if k=="r":strands.pop(2)
    for w,(x0,y0,z0,x1,y1,z1) in enumerate(strands):
        points=[xyz(x0,y0+with_y,q(z0)),
                xyz((x0+x1)*.5+.003,(y0+y1)*.5+.003+with_y,q((z0+z1)*.5)),
                xyz(x1,y1+with_y,q(z1))]
        rr=.00029+.000035*(w%3)
        face=[(-rr,0),(rr,-rr*.29),(rr,rr*.29)]
        part(f"whisker_{k}_{w}",f"sweep({f(face)},{f(points)},scale_end=.028)","whisker")
    for j in range(7):
        x=.313+j*.0059
        y=.354+(.0015*math.sin(j*2.7))
        z=.037-.00051*(j*j)
        points=[xyz(x,y+with_y,q(z)),xyz(x-.007,y+with_y-.003,q(z+.005)),xyz(x-.010,y+with_y-.007,q(z+.007))]
        face=[(-.00024,0),(.00021,-.00015),(.00022,.00011)]
        part(f"muzzle_guard_{k}_{j}",f"sweep({f(face)},{f(points)},scale_end=.04)","muzzle_hair")
    # Closed jaw: canines, molars, and tongue live behind the visible
    # lip seam, not on the outside of the muzzle.
    for n in range(5):
        h=.339+with_y+n*.0006
        part(f"tooth_{k}_{n}",ell(.280+.014*n,h,q(.023),.0035,.005,.0032,0,8,4),"tooth")
part("tongue",ell(.316,.340+with_y,0,.049,.004,.016,0,10,5),"tongue")
# Saddlery: actual strap along the neck contour, rounded rolled piping,
# brass closure and a worn riveted nameplate. Separate from fur geometry.
# 24 evenly-spaced radii sampled on the original high neck surface,
# in a section facing the rise of the neck (not a horizontal torus).
NECK=[.08164,.08195,.08062,.07755,.07335,.06830,.06414,.06433,
      .06871,.07633,.08768,.09844,.10251,.09657,.08553,.07327,
      .06394,.05847,.05660,.05872,.06421,.07020,.07552,.07942]
def collar_pts(d):
    result=[]
    for i,r in enumerate(NECK):
        q=math.tau*i/len(NECK)
        separation=r+.0046
        across=math.cos(q)*separation
        result.append((.169+.9071*across+.421*d,.291+with_y-.421*across+.9071*d,math.sin(q)*separation))
    return result+[result[0]]
part("collar_band",tube(collar_pts(0),.0105),"leather")
part("top_collar_edge",tube(collar_pts(.0078),.0023),"stitch")
part("bottom_collar_edge",tube(collar_pts(-.0078),.0023),"leather")
part("tag_swivel",f"torus(.0071,.0020,segs=16,rings=6) | rot(0,90,0) | move(.249,.007,{.251+with_y})","brass")
part("_tag_blank",f"box(.0052,.0387,.030) | bevel(all,.0019,segs=2) | move(.249,.007,{.232+with_y})")
# Laser engraving represented by small contrasting vector strokes on
# the metal face, including non-Latin glyphs (no external font fallback).
plate_glyphs=[
    [((0,0),(.5,.47)),((1,0),(.5,.47)),((.5,0),(.5,1)),((0,1),(.5,.47)),((1,1),(.5,.47))], # Ж
    [((0,1),(.6,.39)),((1,1),(.60,.39)),((.6,.39),(.35,0))], # У
    [((0,1),(0,.48)),((0,.48),(1,.48)),((1,1),(1,0))], # Ч
    [((0,0),(0,1)),((.01,.44),(1,0)),((.01,.44),(1,1))], # К
    [((0,0),(.5,1)),((.5,1),(1,0)),((.22,.40),(.79,.40))], # А
]
def plate(x,y,depth):
    # Engrave the front-facing tag, not a dark mark floating over brass.
    u=(x-2.95)*.0051;v=(y-.55)*.0087
    return (.2516+depth,.232+with_y+v,-.007-u)
cutter=[]
for c,glyph in enumerate(plate_glyphs):
    for j,(a,b) in enumerate(glyph):
        pt=lambda u,depth:plate(c*1.25+u[0],u[1],depth)
        key=f"_groove_{c}_{j}"
        cutter.append(key)
        part(key,tube([pt(a,-.00023),pt(b,-.00023)],.00082))
        part(f"engraving_{c}_{j}",tube([pt(a,-.00070),pt(b,-.00070)],.00049),"leather")
part("tarnished_tag","_tag_blank"+"".join(f" | cut({n})" for n in cutter),"brass")

# Three-sided thin taper cards follow the contour rather than placing
# dots/spheres on the skin. Modeled, not transparent fur billboards.
rng=random.Random(3017)
for side,mark in [(-1,"l"),(1,"r")]:
    for j in range(16):
        x=.109+rng.uniform(-.041,.039);y=.177+j*.008+rng.uniform(-.004,.003)
        z=side*(.064 + .032*math.exp(-((y-.225)/.088)**2)+rng.uniform(-.0021,.0021))
        length=.009+rng.random()*.013
        points=[xyz(x,y+with_y,z), xyz(x-length*.5,y+with_y-.003,z+side*.002),
                xyz(x-length,y+with_y-.007,z+side*.003)]
        face=[(-.00078,0.),(.00082,-.00016),(.00083,.00018)]
        part(f"coat_guard_hair_{mark}_{j}",f"sweep({f(face)},{f(points)},scale_end=.02)","guard_hair")

# Concave enamel feeding bowl (separate water meniscus) plus an unevenly
# compressed dog mattress, real binding and stitching.
def pillow_ring(rx,rz,cy,n=48):
    points=[]
    for i in range(n):
        t=2*math.pi*i/n
        comp=1+.025*math.sin(3*t)+.013*math.cos(7*t)
        points.append((-.044+rx*math.copysign(abs(math.cos(t))**.45,math.cos(t))*comp,
         -cy+rz*math.copysign(abs(math.sin(t))**.54,math.sin(t))*comp))
    return points
def pillow(y,rx,rz):
    return y,pillow_ring(rx,rz,.0)
if not standing:
    part("worn_mattress","loft("+f([pillow(.002,.378,.181),pillow(.008,.407,.203),pillow(.021,.413,.215),pillow(.032,.402,.206),pillow(.048,.367,.184),pillow(.051,.322,.160)])+") | subsurf(levels=1) | decimate(faces=1350) | smooth(75)","canvas")
    rp=pillow_ring(.400,.207,.0)
    part("mattress_binding",tube([(x,.033,-y) for x,y in rp+[rp[0]]],.0053),"stitch")
    for i in range(0,len(rp),2):
        x,y=rp[i]
        xn,yn=rp[(i+1)%len(rp)]
        part(f"binding_darn_{i}",tube([(x*.989,.038,-y*.986),((.66*x+.34*xn)*.989,.039,-(.66*y+.34*yn)*.986)],.0014),"stitch")
    bowl=(.39,.191)
    part("enamel_bowl","revolve([(.047,.004),(.058,.005),(.067,.016),(.081,.055),(.082,.059),(.080,.064),(.076,.064),(.073,.057),(.062,.025),(.048,.019),(.008,.019),(.008,.011),(.047,.004)],segs=42) | smooth(62) | move(.39,-.191,0)","rim")
    part("rolled_bowl_rim","torus(.079,.003,segs=42,rings=7) | move(.39,-.191,.061)","bowl")
    part("water_meniscus","revolve([(0,.033),(.064,.033),(.066,.036),(.063,.0368),(0,.0368)],segs=42) | move(.39,-.191,0)","water")

if props_only:
    prefixes=("worn_mattress", "mattress_binding", "binding_darn_", "enamel_bowl",
        "rolled_bowl_rim", "water_meniscus")
    rows=[row for row in rows if row.startswith(prefixes) or row.startswith("units")]
src=out/"zhuchka.sculta"
src.write_text("\n".join(rows)+"\n")
subprocess.run([cli,"eval","--strict","--scene","--out",str(out/"zhuchka.glb"),str(src)],check=True)
