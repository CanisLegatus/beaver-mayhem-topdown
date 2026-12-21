"""Raincoat II: original Sculta geometry. Design in metres, Z-up, +X forward."""
from math import *
from pathlib import Path
import os,sys
tier=os.environ.get('RAINCOAT_MOBILE','0')
mobile=tier in {'1','far'}
far=tier=='far'
out=[]
colors={
"wax":(.14,.211,.172),"heavy":(.10,.166,.143),"cuff":(.083,.12,.099),"wet":(.115,.161,.119),
"edge":(.227,.271,.199),"cord":(.157,.176,.17),"shirt":(.179,.084,.056),
"canvas":(.239,.127,.072),"sack":(.346,.269,.171),"strap":(.098,.059,.038),
"face":(.457,.364,.298),"skin":(.438,.352,.289),"skinshade":(.367,.207,.140),"lip":(.359,.188,.132),"lid":(.438,.351,.286),
"iris":(.338,.239,.129),"pupil":(.021,.017,.013),"sclera":(.411,.377,.326),"hair":(.128,.092,.068),
"boot":(.070,.073,.065),"sole":(.083,.077,.053),"metal":(.33,.31,.236),"thread":(.282,.223,.139)}
def fmt(a):
 if isinstance(a,(list,tuple)):return ('[' if isinstance(a,list) else '(')+','.join(map(fmt,a))+(']' if isinstance(a,list) else ')')
 return f'{a:.5f}'
def assign(name,expr,mat,angle=70):
 if far:
  if any(k in name for k in ("eyeball_visible","pigmented_lid","iris_in","round_pupil","sculpted_lip","tragus","continuous_ear",
    "oxidi","placket_stitch","heel_backstitch","edge_stitched","piping","storm_seam","cut_jute_end","hood_inner_warm_welt","soft_bound_collar_edge")):return
  if name.startswith("hand") and any(k in name for k in ["finger0","finger3"]):return
  if "cross_laces" in name and not name[-1] in "13":return
 out.append(f'{name} = {expr} | smooth(angle={angle}) | mat("{mat}",color={fmt(colors[mat])},roughness={.5 if mat in ("skin","iris","metal") else .83})')
def reduce_seq(seq,keep):
 n=len(seq)
 if n<=keep:return seq
 return [seq[round(i*(n-1)/(keep-1))] for i in range(keep)]
def skin(name,grid,mat,t=.005,closed=False):
 if mobile and not any(k in name for k in ("eyeball","lip","iris")):
  keep=max(5 if far else 6,round(len(grid[0])*(.39 if far else .65)))
  grid=[reduce_seq(row,keep) for row in grid]
  if len(grid)>6:grid=reduce_seq(grid,max(6 if far else 8,round(len(grid)*(.57 if far else .73))))
 assign(name,f'sheet({fmt(grid)},t={t:.5f},closed={str(closed).lower()})',mat,65)
def loft(name,data,mat):assign(name,f'loft({fmt(data)})',mat)
def tube(name,pts,r,mat):
 if far:pts=reduce_seq(pts,max(4,round(len(pts)*.23)))
 elif mobile and len(pts)>11:pts=reduce_seq(pts,max(11,round(len(pts)*.56)))
 if len(pts)<2:return
 assign(name,f'tube({fmt(pts)},r={r:.5f})',mat,70)
def gap(t,c):return atan2(sin(t-c),cos(t-c))
def g(x,x0,width):return exp(-((x-x0)/width)**2)
def R(theta,z,ax,ay,cx,cy,phase,fold=0):
 c,s=cos(theta),sin(theta)
 # Directional crease families, not a series of concentric ribs.
 dz=fold*(.4*sin(theta*5.+z*8+phase)+.28*sin(11*theta-z*15+phase)+.42*cos(3*theta+phase))
 u=1+.06*sin(theta+.2+phase)+.03*sin(theta*3.1)
 return (cx+c*(ax*u+dz),cy+s*(ay*u+dz),z)
def profile(name,rows,mat,detail=36,phase=0):
 rings=[]
 if far:detail=max(9,round(detail*.36));rows=reduce_seq(rows,max(5,round(len(rows)*.59)))
 elif mobile:detail=max(12,round(detail*.68))
 for z,x,y,a,b,w in rows:
  r=[R(i*tau/detail,z,a,b,x,y,phase,w)[:2] for i in range(detail)]
  rings.append((z,r))
 loft(name,rings,mat)
# Traditional waxed cotton outer coat. Torso is smoothly tailored, not a block.
rows=[
 (.876,-.031,0,.165,.195,.005),(.917,-.021,0,.171,.187,.007),
 (.970,-.006,.002,.154,.168,.006),(1.044,.006,-.003,.146,.168,.008),
 (1.110,.013,-.009,.160,.188,.011),(1.168,.017,-.008,.178,.204,.010),
 (1.229,.007,-.009,.188,.216,.012),(1.280,-.005,-.009,.173,.224,.010),
 (1.321,-.009,-.007,.161,.232,.007),(1.356,.005,-.005,.136,.207,.004),
 (1.390,.022,-.006,.120,.152,.003),(1.420,.046,-.007,.092,.096,.003)]
profile("torso__body_undercoat",rows,"wax",54)
# Open asymmetrical coat-skirt, its sewn edge is a continuous doubled contour.
def coat(z,v):
 hem=1-max(0,min(1,(z-.57)/.44))
 t=.04+(.33*hem+.12)*cos(.6+z)+v*(tau-.66*hem-.22)
 a=.155+.067*hem;b=.17+.077*hem
 c,s=cos(t),sin(t)
 fold=(.012+.015*hem)*(sin(5.5*t+1.6*hem)+.4*sin(11*t-4*hem)+.3*cos(18*t-5*hem))
 swing=(.006+hem*.044)*cos(t+1.18)*hem
 nick=hem**4*(.011*cos(t*4+.41)-.027*(1-c)/2+.016*g(t,5.25,.25))
 x=-.016+(a+fold+swing)*c-.064*hem
 y=.004*cos(2*t)+(b+fold+swing)*s-.014*hem
 return x,y,z+nick
zlow=[.562,.575,.611,.656,.711,.767,.827,.887,.944,.986,1.014]
strip=[[coat(z,i/64) for i in range(65)] for z in zlow]
skin("skirt__integrated_fishtail_with_front_opening",strip,"wax",.005)
skin("skirt__folded_hem",[[coat(z,i/64) for i in range(65)] for z in [.562,.571,.579]],"edge",.006)
for k,f in enumerate((0.,1.)):
 tube("skirt__welt"+str(k),[(x+.002,y,z) for x,y,z in [coat(z,f) for z in zlow]],.0033,"edge")
# Side shoulder material layering, charcoal collar and copper scarf.
def yoke(z,t):
 (x,y,zz)=R(t,z,.179,.223,-.006,0,1.4,.010)
 return (x-.004,y,zz-.034*abs(sin(t))-.019*sin(t+.6))
skin("torso__floating_storm_cape",[[yoke(z,pi*.44+i*pi*1.14/41) for i in range(42)] for z in [1.207,1.221,1.251,1.278,1.31,1.335]],"heavy",.005)
tube("torso__storm_seam",[yoke(1.208,pi*.44+i*pi*1.14/30) for i in range(31)],.003,"edge")
# Soft scarf forms an open collar around a real neck rather than a solid
# cuboid under the bare diagnostic portrait; two cloth laps cross at the left.
def collar(s, i):
 t=pi+.069+i*(tau-.138)/42.;c=cos(t);j=sin(t)
 fold=(.009+.004*s)*cos(3.*t+.85+s)+.004*cos(6*t-s*3.1)
 ry=.071+.008*(1.-s)+.002*cos(3*t)
 rx=.088+.008*(1.-s)
 z=1.381+.064*s+.022*(1.-c)*.5+.009*j-.015*g(c,1.,.28)
 x=.018+c*(rx+fold)-.003*s
 y=j*(ry+fold)
 return x,y,z
skin("torso__wrapped_wool_collar",[[collar(v,i) for i in range(43)] for v in [0,.16,.34,.50,.61,.79,.92,1.]],"shirt",.0035)
tube("torso__soft_bound_collar_edge",[collar(.975,i) for i in range(0,43,2)],.0021,"shirt")
tab=[]
for n in range(9):
 v=n/8.;z=1.412-v*.112
 tab.append([(.100+.047*v+.006*cos(i*pi/8),-.033-v*.038+.032*(i/8-.5),z+.005*sin(pi*i/8)) for i in range(9)])
skin("torso__tucked_scarf_tail",tab,"shirt",.0032)
# Hood is literally hollow: a fitted cloth surface and fabric thickness built from
# transverse rings returning along a front lip; there is no solid behind the eyes.
def hood(row,i):
 dep,xc,zc,rz,ry=row;t=-pi/2+.10+i*(tau-.20)/56
 crown=sin(t); side=cos(t); pin=.94+.15*crown-.08*cos(t*3)
 fold=(.006*cos(t*4+.7)+.003*cos(t*9-dep*7))*(1-abs(dep-.5)*.8)
 return xc+(.018+.040*dep)*crown+.005*sin(t*3)+.008*side,side*(ry+fold)*pin+.004*crown,zc+(rz+fold)*crown-.019*max(0.,crown)**2
h=[
(0,-.116,1.556,.025,.023),(.1,-.114,1.564,.081,.063),(.24,-.100,1.567,.134,.100),
(.42,-.057,1.572,.152,.122),(.64,.006,1.576,.164,.130),(.81,.057,1.579,.168,.127),
(.96,.119,1.583,.165,.114),(1,.137,1.585,.160,.108),
(1,.142,1.584,.153,.102),(.98,.133,1.584,.145,.096),(.91,.101,1.583,.141,.094)]
skin("head__open_lined_wet_hood",[[hood(row,i) for i in range(57)] for row in h[2:-3]],"heavy",.0028)
tube("head__hood_contoured_sewn_hem",[hood(h[-3],i) for i in range(57)],.0045,"edge")
tube("head__hood_inner_warm_welt",[hood(h[-1],i) for i in range(57)],.0036,"cuff")
# Original facial anatomical sculpture. A single high-resolution surface: chin,
# jaw angle, jaw muscle, cheekbones, hollow sockets, brow, forehead and nose.
from portrait import emit_face,sockets,front
emit_face(fmt,assign,far,mobile)
# Optional measured projection of the emitted (already carved) *own* Sculta
# mesh. This two-pass bake samples our topology, never a calibration mesh.
actual_face=None
if len(sys.argv)>2:
 import json,struct,numpy as np
 data=Path(sys.argv[2]).read_bytes();sz=struct.unpack_from("<I",data,12)[0];doc=json.loads(data[20:20+sz]);raw=data[28+sz:]
 item=next(n for n in doc["nodes"] if n["name"]=="head__carved_face")
 prim=doc["meshes"][item["mesh"]]["primitives"][0]
 def acc(i):
  a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]];start=v.get("byteOffset",0)+a.get("byteOffset",0)
  t={5126:"f",5123:"H",5125:"I"}[a["componentType"]];count=3 if a["type"]=="VEC3" else 1
  fmt0="<"+t*count
  return np.array([struct.unpack_from(fmt0,raw,start+j*v.get("byteStride",struct.calcsize(fmt0))) for j in range(a["count"])])
 P=acc(prim["attributes"]["POSITION"])[:,[0,2,1]];P[:,1]*=-1
 I=acc(prim["indices"]).reshape(-1,3)
 T=P[I];d1=T[:,1]-T[:,0];d2=T[:,2]-T[:,0];div=d1[:,1]*d2[:,2]-d1[:,2]*d2[:,1]
 def actual_face(y,z):
  a1=y-T[:,0,1];a2=z-T[:,0,2]
  with np.errstate(divide="ignore", invalid="ignore"):
   b=(a1*d2[:,2]-a2*d2[:,1])/div;c=(d1[:,1]*a2-d1[:,2]*a1)/div
   idx=np.nonzero((b>=-1e-5)&(c>=-1e-5)&(b+c<=1.00001))[0]
  return float(np.max(T[idx,0,0]+d1[idx,0]*b[idx]+d2[idx,0]*c[idx])) if len(idx) else front(y,z)

if not far:
 # A true closed tragal concha sculpt carved from an auricular mass; no C seam.
 for s in (-1,1):
  tag="L" if s==1 else "R"
  ed=[
   (1.492,.013,s*.069,.013,.008),(1.503,.013,s*.072,.016,.009),
   (1.511,.012,s*.077,.020,.012),(1.522,.008,s*.079,.023,.013),
   (1.535,.006,s*.080,.023,.014),(1.548,.003,s*.079,.023,.013),
   (1.560,.001,s*.077,.021,.013),(1.570,.000,s*.075,.018,.010),
   (1.577,.002,s*.073,.012,.007),(1.581,.003,s*.070,.006,.003)]
  ear=[]
  for z,x,y,a,b in ed:
   pts=[(x+a*cos(i*2*pi/36)+.004*(1.-abs((z-1.541)/.045))*sin(i*2*pi/36),
         y+b*sin(i*2*pi/36)*(1.+.11*cos(i*2*pi/36))) for i in range(36)]
   ear.append((z,pts))
  e=f"loft({fmt(ear)})"
  e+=f" | cut(rot(scale(sphere(1,segs=24,rings=16),.012,.013,.0225),0,-15,0),at={fmt((.009,s*.0915,1.538))})"
  assign("head__closed_auricle"+tag,e,"skin",78)
  # Small confluent cartilage lobe, intentionally similar pigmentation.
  e=[(1.519,.024,s*.075,.007,.004,.001),(1.527,.027,s*.082,.007,.006,.001),
   (1.538,.026,s*.082,.007,.006,.001),(1.547,.022,s*.076,.005,.004,0.)]
  profile("head__tragus"+tag,e,"skin",18,.11*s)
 for x,y,z,turn,s in sockets():
  tag="L" if s>0 else "R"
  # Scleral globe nests behind aperture. Its curve, not a painted white strip,
  # determines sidewall highlights and iris exposure.
  cx=x-.0107
  eye=f"sphere(1,segs=30,rings=20) | scale(.0136,.0151,.0112) | move{fmt((cx,y,z))}"
  assign("head__actual_eyeglobes"+tag,eye,"sclera",168)
  def surface(yy,zz,d):
   f=max(.002,1.-((yy-y)/.0151)**2-((zz-z)/.0112)**2)
   return cx+.0136*sqrt(f)+d,yy,zz
  def disc(name,r,zc,yc,offset,mat):
   rr=[.22,.44,.67,.85,1.]
   grid=[[surface(yc+r*a*cos(pi*i/15),zc+r*a*sin(pi*i/15),offset) for i in range(30)] for a in rr]
   skin(name,grid,mat,.00055,closed=True)
  disc("head__round_iris"+tag,.0054,z+.00015,y+.0008,.0006,"iris")
  disc("head__round_pupil"+tag,.0025,z+.00015,y+.0008,.0010,"pupil")
  # Substantial sculpted lids blend from the true corneal arc into the
  # supraorbital tissue, not dark threads laid over the center of the face.
  for upper in ([False,True] if actual_face else []):
   sign=1. if upper else -1.
   def lid(j,v):
    u=-1.+j*2./30.
    k=max(0.,1.-u*u)**.5
    yy=y+u*.0168
    hang=(.00240 if s>0 else .00286) if upper else .0049
    zl=z+sign*(hang*k+.0008)+u*.0013*s
    lift=sign*(.0042+(.0105 if upper else .0082)*k)
    zz=zl+v*lift
    crown=surface(yy,zl,.00045)[0]
    # Sample the edge only, where the head is uncut. For interior points
    # a ray would sometimes hit the far wall of the socket and make a fold.
    brow=actual_face(yy,zl+lift)-.00215
    xx=(1.-v)*crown+v*brow+.00045*sin(pi*v)*k-.0009*v*v
    edge=min(1.,.04+1.8*k)
    xx=edge*xx+(1.-edge)*brow
    return xx,yy,zz
   skin("head__volumetric_lid"+tag+("U" if upper else "D"),
    [[lid(i,v) for i in range(31)] for v in [0,.15,.32,.5,.68,.85,1.]],"face",.00048)
# Full-length single sleeve and trouser surfaces with leather hand wraps and
# continuous hoof-shaped soles; renderer does not have to hide floating joints.
for s,L in [(1,"L"),(-1,"R")]:
 sleeve=[
 (.918,.034,s*.477,.045,.048,.004),(.940,.034,s*.467,.053,.054,.006),
 (.968,.027,s*.449,.059,.056,.006),(1.005,.015,s*.426,.059,.063,.006),
 (1.052,-.007,s*.402,.067,.067,.008),(1.088,-.010,s*.382,.072,.077,.013),
 (1.111,-.009,s*.374,.072,.073,.010),(1.137,-.006,s*.354,.077,.074,.009),
 (1.174,-.013,s*.333,.076,.085,.011),(1.221,-.020,s*.302,.088,.091,.012),
 (1.272,-.008,s*.275,.090,.087,.006),(1.319,.008,s*.244,.086,.084,.005),
 (1.357,.008,s*.226,.086,.075,.004),(1.384,.004,s*.211,.067,.067,.006),
 (1.403,.000,s*.199,.047,.057,.003)]
 profile("arm"+L+"__stitched_sleeve",sleeve,"wax",42,phase=.8*s)
 profile("arm"+L+"__turned_cuff",[(z,x,y,a+.003,b+.003,w) for z,x,y,a,b,w in sleeve[:3]],"cuff",30,phase=.8*s)
 knee=[(.103,-.012,s*.110,.061,.061,.004),(.155,-.016,s*.113,.058,.063,.009),(.202,-.020,s*.114,.062,.065,.008),
 (.264,-.027,s*.113,.068,.071,.006),(.333,-.020,s*.109,.073,.072,.009),(.380,-.010,s*.108,.073,.070,.011),
 (.430,.009,s*.107,.078,.073,.007),(.461,.019,s*.109,.084,.076,.010),(.488,.009,s*.109,.081,.079,.013),
 (.521,-.004,s*.111,.08,.079,.010),(.569,-.009,s*.115,.089,.085,.009),(.646,-.008,s*.111,.091,.092,.009),
 (.715,-.015,s*.106,.095,.097,.007),(.786,-.012,s*.106,.107,.099,.007),(.858,-.008,s*.100,.104,.101,.006),
 (.896,-.007,s*.090,.095,.091,.004)]
 profile("leg"+L+"__long_work_trouser",knee,"cord",40,phase=s*.3)
 profile("hand"+L+"__knuckled_palm",[(.853,.057,s*.491,.036,.035,.002),(.879,.031,s*.486,.044,.036,.004),
 (.904,.029,s*.482,.042,.034,.002),(.922,.024,s*.475,.038,.033,.002),(.942,.028,s*.465,.035,.034,.004)],"strap",32)
 for j in range(4):
  x=.007+j*.023;y=.488-.016*(j/3)**1.5
  rows=[(.811+.011*(abs(j-1.6)/1.6)**1.2,x+.016,s*y,.007,.008,.001),(.821+.009*abs(j-1.6),x+.011,s*(y+.002),.010,.011,.002),
        (.845,x+.004,s*(y+.005),.011,.010,.001),(.869,x,s*y,.012,.011,.002)]
  profile("hand"+L+"__finger"+str(j),rows,"strap",12,phase=j)
 profile("hand"+L+"__articulated_thumb",[(.851,.094,s*.466,.008,.009,.001),(.861,.096,s*.462,.011,.012,.002),(.877,.089,s*.454,.013,.012,.002),(.903,.061,s*.451,.015,.013,.002)],"strap",14)
 profile("foot"+L+"__welted_tall_boot",[
  (.014,.044,s*.114,.142,.073,.001),(.033,.048,s*.114,.147,.076,.002),(.054,.051,s*.114,.141,.075,.003),
  (.078,.049,s*.113,.137,.072,.003),(.091,.030,s*.112,.114,.065,.005),(.112,.007,s*.110,.092,.066,.005),
  (.148,-.007,s*.108,.069,.061,.004),(.183,-.011,s*.108,.064,.058,.005),(.216,-.014,s*.107,.065,.055,.003)],"boot",38,s*.13)
 profile("foot"+L+"__boot_sole_tread",[(.007,.044,s*.114,.139,.074,.003),(.017,.048,s*.114,.146,.078,.003),(.038,.048,s*.114,.147,.077,.003)],"sole",38,s*.13)
 for j,(x,z) in enumerate(((.157,.081),(.127,.099),(.102,.121),(.080,.147),(.068,.171))):
  off=s*.11
  tube("foot"+L+"__cross_laces"+str(j),[(x-.001,off-.027,z),(x+.003,off-.015,z+.003),
    (x+.008,off+.004,z+.008),(x-.007,off+.026,z+.011)],.0025,"thread")
 tube("foot"+L+"__heel_backstitch",[(-.086,s*.090,z) for z in [.076,.104,.119,.155]],.0022,"edge")
# Long folded placket and sewn pockets provide broad daylight breakup.
skin("torso__double_button_placket",[[(x,-.035+w,z) for w in [-.027,-.022,.025,.028]]
 for z,x in [(.920,.157),(.970,.164),(1.045,.164),(1.122,.182),(1.179,.205),(1.239,.216),(1.305,.183),(1.361,.134)]],"heavy",.006)
tube("torso__placket_stitch",[(x+.006,-.014,z) for z,x in [(.920,.157),(.970,.164),(1.045,.164),(1.122,.182),(1.179,.205),(1.239,.216),(1.305,.183),(1.361,.134)]],.0020,"edge")
for i in range(5):
 z=.947+i*.083;x=[.166,.164,.178,.206,.206][i]
 tube("torso__oxidised_snap"+str(i),[(x,-.034,z-.006),(x+.010,-.034,z),(x,-.034,z+.006)],.0060,"metal")
for s in [-1,1]:
 skin("torso__cargo_pocket"+str(s+1),[[(.10+.037*sin(i*pi/8)+.004*j,s*(.092+i*.010),.911+.04*j+.003*sin(i*.7))
 for i in range(9)] for j in range(4)],"wet",.009)
 ty=[(1.009,.109),(1.020,.115),(1.039,.110),(1.048,.101)]
 skin("torso__pocket_flaps"+str(s+1),[[(x+.056*sin(i*pi/8),s*(.083+i*.012),z-.007*cos(i*pi/4))
 for i in range(9)] for z,x in ty],"edge",.006)
# Double layer canvas shoulder bag, with a separately modelled wrap and piped lip.
profile("bag__creased_canvas_bag",[(.798,-.089,-.252,.068,.042,.004),(.815,-.119,-.265,.086,.059,.006),
 (.864,-.138,-.264,.098,.064,.011),(.925,-.134,-.257,.101,.065,.006),(.968,-.134,-.246,.092,.056,.010),
 (1.004,-.120,-.241,.083,.045,.007),(1.017,-.118,-.238,.066,.042,.004)],"canvas",48,2.1)
skin("bag__folded_wrapping_flap",[[(-.219+.060*(i/23-.5)**2,-.282+.108*i/23,
 z+.006*sin(i*.36)+.012*abs(i/23-.5)) for i in range(24)] for z in [.923,.940,.961,.997,1.009]],"strap",.008)
tube("bag__bent_flap_piping",[(-.224+.054*(i/23-.5)**2,-.282+.108*i/23,.924+.006*sin(i*.36)+.012*abs(i/23-.5)) for i in range(24)],.0029,"thread")
for side in [-1,1]:
 back=side<0
 pts=[((-.181 if back else .135),-.249,.957),((-.160 if back else .152),-.190,1.044),
 ((-.160 if back else .177),-.115,1.138),((-.171 if back else .214),-.038,1.232),
 ((-.141 if back else .187),.035,1.313),((-.060 if back else .074),.124,1.383),(.012,.139,1.397)]
 skin("torso__diagonal_harness"+str(side+1),[[(x,y+w,z-w*.63) for w in [-.018,-.015,.014,.018]] for x,y,z in pts],"strap",.006)
 tube("torso__edge_stitched_harness"+str(side+1),[(x+.004*side,y+.015,z-.009) for x,y,z in pts],.0023,"thread")
# Sack held by right hand: knot state remains in both versions, but bulk twists
# down separate from the tailored shoulder satchel. Cloth folds are directional.
profile("sack__overfilled_grab_bag",[
 (.540,.073,-.466,.039,.037,.005),(.555,.077,-.470,.077,.066,.009),(.590,.088,-.475,.095,.083,.010),
 (.632,.101,-.477,.099,.095,.011),(.675,.104,-.481,.097,.092,.014),(.707,.101,-.478,.082,.082,.013),
 (.751,.098,-.479,.064,.060,.013),(.794,.081,-.480,.037,.035,.008),(.818,.071,-.479,.023,.023,.005),
 (.838,.067,-.476,.027,.029,.006),(.858,.064,-.472,.033,.030,.006)],"sack",42,1.0)
profile("sack__rough_jute_knot",[(.811,.071,-.478,.025,.025,.004),(.818,.069,-.479,.026,.027,.004),(.829,.068,-.476,.023,.024,.004)],"thread",18,.8)
tube("sack__cut_jute_end",[(.080,-.452,.825),(.089,-.442,.815),(.095,-.437,.804)],.0024,"thread")
Path(sys.argv[1] if len(sys.argv)>1 else "yard_thief.sculta").write_text("\n".join(out)+"\n")
print(len(out),"authored Sculta parts")
