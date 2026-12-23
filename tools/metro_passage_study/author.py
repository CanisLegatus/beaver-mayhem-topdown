"""Model five fitted transit passage families in Sculta 0.4.7. All visible surfaces are authored meshes.
Whole routes are swept through fixed mitres. No Godot primitive geometry, stretched GLB room or tiled prefab stack.
Coordinates in metres: lateral, distance down walking route, height above its local walk surface.
"""
from pathlib import Path
import math, sys, random, re, subprocess, os
from itertools import accumulate
from math import sin,cos,pi
P=Path(__file__).parent
OUTPUT=Path(os.environ.get("METRO_MODELS", P/"preview"/"models"))
WORK=Path(os.environ.get("METRO_STAGING","/tmp/bm-metro-render-2212/staging"))
WORK.mkdir(parents=True,exist_ok=True);OUTPUT.mkdir(parents=True,exist_ok=True)
CLI=os.environ.get("SCULTA","sculta")
STYLE=sys.argv[1]
ROUTE=sys.argv[2] if len(sys.argv)>2 else "bridge"
# x, Godot z; local floor y is evaluated along route
path=[(7,23.38),(12.09,23.38),(13.12,23.38),(13.12,45.62),(12.09,45.62),(7,45.62)] if ROUTE=="bridge" else [(20,16.18),(20,10),(40,10),(40,16.18)]
if ROUTE=="city":path=[(0,-7.65),(0,-9.6),(4.5,-9.6)]
# For SPX use straight-flight coordinate sections; a widened landing absorbs the 90-degree
# mitre beyond the last riser, rather than dragging each tread corner toward the bridge.
if ROUTE=="bridge" and STYLE=="spacex":
 path=[(7,23.38),(12.09,23.38),(13.50,23.38),(13.50,45.62),(12.09,45.62),(7,45.62)]
lens=[math.dist(a,b) for a,b in zip(path,path[1:])];starts=[0,*accumulate(lens)]
total=starts[-1]; half=1.27 if ROUTE=="bridge" else 1.36
if ROUTE=="city":half=1.0
def floor(s):
 return max(0,min(s,5.09,total-s))*4.18/5.09 if ROUTE=="bridge" else 0
crafts=os.environ.get('CRAFT_BAYS')=='1' and STYLE in ('redneck','beaver')
# Route-normalized one-off locations; no medallion / icon copied into every bay.
landmark_types=('fishmarket','sluice','keeper') if STYLE=='beaver' else ('cloak','clock','lunch')
sites=[(.27*total,-1,landmark_types[0]),(.52*total,1,landmark_types[1]),(.76*total,-1,landmark_types[2])] if ROUTE!='city' else [(.70*total,1,landmark_types[2])]
if crafts:
 import importlib.util
 spec=importlib.util.spec_from_file_location('craft',P/'craft_bays'/'landmarks.py');craft=importlib.util.module_from_spec(spec);spec.loader.exec_module(craft)
def coord(s,u,h):
 if crafts:
  # Push the actual whole shell OUTWARD and keep the original through lane. Furniture occupies this widened return.
  for centre,side,_ in sites:
   if side*u>.68:
    q=max(0.,min(1.,(1.82-abs(s-centre))/.68))*max(0.,min(1.,(abs(u)-.68)/.34))
    u+=side*.55*q
 i=next((k for k in range(len(lens)) if s<starts[k+1]-1e-8),len(lens)-1)
 t=(s-starts[i])/lens[i]
 def normal(j):
  dx=(path[j+1][0]-path[j][0])/lens[j];dz=(path[j+1][1]-path[j][1])/lens[j]
  return (-dz,dx)
 def mitre(j):
  if j==0:return normal(0)
  if j==len(path)-1:return normal(j-1)
  if ROUTE=="bridge" and j in (1,len(path)-2):
   if STYLE=="spacex":return normal(0 if j==1 else len(lens)-1)
   end=0 if j==1 else len(path)-1; elbow=2 if j==1 else len(path)-3
   a,b=mitre(end),mitre(elbow)
   return tuple(a[k]+(b[k]-a[k])*5.09/6.12 for k in (0,1))
  a,b=normal(j-1),normal(j);d=1+a[0]*b[0]+a[1]*b[1]
  return ((a[0]+b[0])/d,(a[1]+b[1])/d)
 a,b=mitre(i),mitre(i+1)
 # Long straight runs stay orthogonal; local mitres extend only 1.8 m from the real corner.
 if lens[i]>=5.8 and not (ROUTE=='bridge' and i!=2):
  direct=normal(i);l=lens[i]*t;r=lens[i]-l;reach=1.8
  blend=tuple(direct[k]+max(0.,1-l/reach)*(a[k]-direct[k])+max(0.,1-r/reach)*(b[k]-direct[k]) for k in (0,1))
  a=b=blend
 x=(1-t)*path[i][0]+t*path[i+1][0]+u*((1-t)*a[0]+t*b[0])
 z=(1-t)*path[i][1]+t*path[i+1][1]+u*((1-t)*a[1]+t*b[1])
 # A bevelled miter between collinear sections does not change direction.
 base=floor(s)
 if ROUTE=='bridge':
  # Match metro_double_track.gd: the player's height depends on physical X, NOT warped distance.
  terrain=4.18*max(0.,min(1.,(x-7.)/5.09))
  if i in (0,len(lens)-1):base=terrain
  elif i==1:base=terrain*(1-t)+4.18*t
  elif i==len(lens)-2:base=terrain*t+4.18*(1-t)
  else:base=4.18
 return (x,-z,base+h*(.86 if ROUTE=='city' else 1.))
def fmt(x):
 if isinstance(x,(tuple,list)):return ('[' if isinstance(x,list) else '(')+','.join(fmt(i) for i in x)+(']' if isinstance(x,list) else ')')
 return f'{x:.5f}'.rstrip('0').rstrip('.') if abs(x)>.000005 else '0'
FAMILIES={
 'beaver':('6b4028','af7850','382a22','718554','f4b65f','bbaa7f','3c6158'),
 'redneck':('8a4d39','c29d70','3c413f','507067','f2bd6d','b58e56','233f47'),
 'spacex':('617783','b2c7ca','26343e','426e77','a4f6e8','e9b882','12343e'),
 'outcast':('474044','88818a','31242b','794149','ff9464','ba9760','382637'),
 'neutral':('66685e','a5a18b','373d3e','55796f','c4e7c1','a58c64','584548')}
pal=FAMILIES[STYLE];mats=['body','face','iron','accent','glow','brass','dark']
def col(hex):return tuple(int(hex[i:i+2],16)/255 for i in (0,2,4))
seq=[];batches=[];MAX=56;n=0
def flush():
 global seq
 if not seq:return
 i=len(batches);dst=WORK/f'{STYLE}_{ROUTE}_{i:03}.sculta'; glb=dst.with_suffix('.glb')
 # At solid inside mitres, the motif's local longitudinal radius compresses.
 # Tune only the implicated fillet by kernel feedback; never discard an invalid surface or part.
 for attempt in range(120):
  dst.write_text('units("m")\n'+'\n'.join(seq)+'\n')
  res=subprocess.run([CLI,'eval','--strict','--scene','--pivot','origin','--out',str(glb),str(dst)],capture_output=True,text=True)
  if not res.returncode:break
  diag=res.stderr+res.stdout
  ln=re.search(r'line (\d+): tube\(\)',diag)
  if not ln:raise RuntimeError(diag)
  ii=int(ln.group(1))-2
  mm=re.search(r',r=([0-9.]+)\)',seq[ii])
  if not mm or float(mm.group(1))<.002:raise RuntimeError(diag)
  seq[ii]=seq[ii][:mm.start(1)]+fmt(float(mm.group(1))*.57)+seq[ii][mm.end(1):]
 else:raise RuntimeError("Unable to meet Sculta solid continuity")
 batches.append(glb);seq=[]
def emit(name,expr,mat):
 global n
 n+=1; rgb=col(pal[mats.index(mat)])
 metal=(.61 if mat in ('iron','brass') else (.36 if STYLE=='spacex' else .04))
 e=', emissive='+fmt(tuple(.74*c for c in rgb)) if mat=='glow' else ''
 seq.append(f'{name}_{n} = {expr} | mat("{STYLE}_{mat}",color={fmt(rgb)},metallic={metal},roughness={.38 if mat in ("iron","brass","glow") else .83}{e},double_sided=true)')
 if len(seq)>=MAX:flush()
def sheet(name,rows,mat,th=.032):
 emit(name,'sheet('+fmt([[coord(*p) for p in row] for row in rows])+',t='+fmt(th)+')',mat)
def tube(name,pts,mat,r=.025):
 if len(pts)<2:return
 emit(name,'tube('+fmt([coord(*p) for p in pts])+',r='+fmt(r)+')',mat)
breaks=set(starts)
for i,L in enumerate(lens):
 if L>=5.8 and not (ROUTE=='bridge' and i!=2):breaks.update((starts[i]+1.8,starts[i+1]-1.8))
if crafts:
 for c,_,_ in sites:
  breaks.update(x for x in (c-1.82,c-1.14,c+1.14,c+1.82) if 0<x<total)
def ss(a,b):
 eps=.037 if crafts and b-a<1.6 else .0001
 return [a,*sorted(s for s in breaks if a+eps<s<b-eps),b]
def run(name,a,b,profile,mat,th=.03):
 sheet(name,[[(s,u,h) for u,h in profile] for s in ss(a,b)],mat,th)
def line(name,a,b,u,h,mat,r=.017):tube(name,[(s,u,h) for s in ss(a,b)],mat,r)
# Fitted curved cross-sections, including shaped plinth & cove; no freestanding primitives.
# The opening stays outside the game's +/-1.03 walking envelope and above a standing traveller.
def section():
 H=half
 if STYLE=='outcast':return [(-H,0),(-H,.28),(-H,1.98),(-H+.055,2.24),(-H+.21,2.54),(-H+.49,2.86),(-H+.84,3.10),(0,3.48),(H-.84,3.10),(H-.49,2.86),(H-.21,2.54),(H-.055,2.24),(H,1.98),(H,.28),(H,0)]
 if STYLE=='spacex':return [(-H,0),(-H+.025,.20),(-H,1.60),(-H+.014,1.98),(-H+.18,2.43),(-H+.43,2.75),(-H+.63,2.87),(H-.63,2.87),(H-.43,2.75),(H-.18,2.43),(H-.014,1.98),(H,1.60),(H-.025,.20),(H,0)]
 if STYLE=='beaver':return [(-H,0),(-H-.035,.5),(-H,1.67),(-H+.055,1.98),(-H+.14,2.27),(-H+.35,2.58),(-H+.71,2.85),(0,3.02),(H-.71,2.85),(H-.35,2.58),(H-.14,2.27),(H-.055,1.98),(H,1.67),(H+.035,.5),(H,0)]
 return [(-H,0),(-H,.36),(-H,1.91)]+[(half*sin(a),1.91+1.01*cos(a)) for a in [-1.40,-1.16,-.90,-.62,-.30,0,.30,.62,.90,1.16,1.40]]+[(H,1.91),(H,.36),(H,0)]
pr=section()
run('continuous_inner_vault',0,total,pr,'body',.11)
run('stone_bed',0,total,[(-half,-.125),(-half+.08,-.083),(half-.08,-.083),(half,-.125)],'dark',.09)
for side in [-1,1]:
 run('moulded_skirting',0,total,[(side*(half-.065),.02),(side*(half-.064),.17),(side*(half-.034),.22),(side*(half-.034),.28),(side*(half-.012),.31)],'iron',.05)
 run('drain_welt',0,total,[(side*(half-.13),.008),(side*(half-.18),.006)],'brass',.009)
 # Handrail inset into wall profile to retain full walkable width.
 line('continuous_handrail',0,total,side*(half-.135),.91,'brass',.030)
def ribs(s,wide):
 profile=[(u*.967,h-.042 if h>2 else h) for u,h in pr]
 run('cast_transverse_rib',s-wide*.5,s+wide*.5,profile,'iron' if STYLE!='beaver' else 'dark',.055)
 for k in [-1,1]:
  run('rib_binding',s+k*wide*.32-.012,s+k*wide*.32+.012,[(u*.966,h-.051 if h>2 else h) for u,h in pr], 'brass',.016)
# Plank/slab/pavement solids with joints and eased edges. Steep ramps use separate authored step nosings.
rng=random.Random(377)
for k,(a,b) in enumerate(zip(starts,starts[1:])):
 length=b-a;ramp=ROUTE=='bridge' and (k==0 or k==len(starts)-2)
 N=round(length/(.255 if ramp else (.42 if STYLE=='beaver' else 1.05)))
 for j in range(max(1,N)):
  s0=a+(j+.016)*length/N;s1=a+(j+.984)*length/N;h=.001
  if ramp and STYLE=='spacex':
   rise=length/N*4.18/5.09
   low=a+j*length/N;high=a+(j+1)*length/N;mid=(low+high)*.5
   level=floor(mid)+.045
   lo,hi=(low,high) if floor(low)<floor(high) else (high,low)
   # One closed bent-metal cassette. Opposing risers are vertical and all treads level.
   profile=[(lo,level-rise+.004),(lo,level-.013),(lo+(hi-lo)*.034,level),
            (hi,level),(hi,level-.025)]
   sheet('spx_flight_tread',[[(q,u,yy-floor(q)) for q,yy in profile] for u in (-half+.060,half-.060)],'face',.020)
   for u,v in [(-half+.08,-half+.39),(half-.39,half-.08)]:
    w0=lo+(hi-lo)*.085;w1=lo+(hi-lo)*.22
    sheet('spx_flight_nosing', [[(q,x,level+.009-floor(q)) for x in (u,v)] for q in (w0,w1)],'glow',.007)
  elif ramp:
   # Cross-sections are level in WORLD y between risers.
   f0=floor(s0);f1=floor(s1);level=min(f0,f1)
   hh0=level-f0+.065;hh1=level-f1+.065
   sheet('hewn_tread',[[(s0,u,hh0) for u in (-half+.06,half-.06)],[(s1,u,hh1) for u in (-half+.06,half-.06)]],'face' if j%5==0 else 'body',.08)
   low=s0 if f0<f1 else s1
   sheet('bent_step_nose',[[(low,u,.068) for u in (-half+.07,half-.07)],[(low,u,-.008) for u in (-half+.07,half-.07)]], 'brass' if j%5==0 else 'dark',.022)
  else:
   cut=0.
   for l,r in [(-half+.04,cut-.008),(cut+.008,half-.04)]:
    run('inlaid_paver',s0,s1,[(l,h+.004),(l+.043,h+.013),(r-.043,h+.013),(r,h+.004)],'face' if STYLE!='outcast' else 'body',.038)
for k,(a,b) in enumerate(zip(starts,starts[1:])):
 if ROUTE!='bridge' or k not in (0,len(lens)-1):
  for u0 in (-.041,.041):
   run('inlaid_route_thread',a,b,[(u0-.012,.020),(u0-.007,.023),(u0+.007,.023),(u0+.012,.020)],'brass',.006)
 number=max(1,round((b-a)/3.2))
 for j in range(number):
  a0=a+(b-a)*j/number;b0=a+(b-a)*(j+1)/number;mid=(a0+b0)*.5
  if b0-a0<1.6:continue
  if j>0:ribs(a0,.145 if STYLE=='outcast' else .12)
  for sign in (-1,1):
   w=sign*half;u=sign*(half-.061);t=sign*(half-.08)
   span=b0-a0
   # recess silhouette is a bevelled full side panel, not a featureless wall.
   def plaque(name,outline,mat,depth=.03):
    # Convex outline translated inward as two layers, using closed loft defined in wall plane + placement.
    # Sheet rows below form a radial gusset triangulated contour; Sculta sheet thickness owns the back.
    # Use clipped trapezoidal bands for consistent normal and bevel at tips.
    rows=[[(mid+off,u,hlo),(mid+off,u,hhi)] for off,hlo,hhi in outline]
    sheet(name,rows,mat,depth)
   def motif(name,coords,mat,r=.021):tube(name,[(mid+ds,t,h+floor(mid)-floor(mid+ds)) for ds,h in coords],mat,r)
   def ring(name,ds,h,rs,rh,mat='brass',r=.024,steps=17):
    motif(name,[(ds+rs*cos(2*pi*q/steps),h+rh*sin(2*pi*q/steps)) for q in range(steps+1)],mat,r)
   W=min(1.34,span*.42)
   bay=(j+k+(1 if sign<0 else 0))%3
   def indicator(ds,y,variant=0):
    # Embossed curved direction chevrons, not floating text.
    for xx in range(2 if variant else 1):
     h0=ds+.14*xx
     motif('direction_inlay',[(h0-.074,y-.099),(h0+.021,y),(h0-.074,y+.098)],'brass',.013)
   if STYLE=='beaver':
    # Overlapping hewn plank courses with irregular edges, willow ligatures and carved fish relief.
    for q in range(4):
     bottom=.34+q*.35; lo=a0+.055; hi=b0-.055
     run('waney_slab',lo,hi,[(sign*(half-.015),bottom),(sign*(half-.080),bottom+.045),(sign*(half-.086-rng.uniform(0,.012)),bottom+.17),(sign*(half-.060),bottom+.317),(sign*(half-.020),bottom+.33)],'face' if (q+j)%4==0 else 'body',.034)
    u=sign*(half-.115);t=sign*(half-.147)
    # Bent saplings, root forks and knots. No raw cylinders for form.
    motif('root_arch',[(-W,.31),(-W+.06,.84),(-W+.10,1.24),(-W+.04,1.62),(-W+.16,2.04),(-W+.38,2.24),(-W+.64,2.40)],'dark',.052)
    motif('tapered_willow',[(-W+.09,1.27),(-W+.34,1.50),(-W+.40,1.84),(-W+.63,2.02)],'brass',.023)
    for yy in (.55,.60,1.00,1.055):motif('flax_lash',[(-W-.065,yy+.046),(-W+.12,yy-.026)],'accent',.022)
    y=1.44
    if crafts:
     hit=next(((c,m) for c,side,m in sites if side==sign and a0<=c<b0),None)
     if hit:
      state=dict(globals());state['mid']=hit[0];craft.dress(state,hit[1])
    elif bay==0:
     plaque('river_fish',[(-.62,y-.01,y+.01),(-.39,y-.12,y+.14),(-.27,y-.18,y+.19),(.03,y-.23,y+.23),(.29,y-.16,y+.14),(.48,y-.04,y+.012)],'accent',.054)
     motif('tail_fan',[(-.40,y+.04),(-.72,y+.19),(-.64,y),(-.73,y-.18),(-.42,y-.055)],'brass')
     ring('fish_eye',.27,y+.056,.041,.046,'dark',.008,9)
     for off in (-.18,-.075,.03):motif('fish_scales',[(off-.037,y+.11),(off+.045,y),(off-.018,y-.105)],'brass',.013)
    elif bay==1:
     # The keeper's sluice wheel, six dowelled spokes, keyed shaft and repair tally.
     ring('sluice_wheel',0,1.46,.28,.28,'dark',.040,18)
     ring('wheel_binding',0,1.46,.259,.259,'brass',.014,18)
     for a1 in range(6):
      v=a1*pi/3;motif('pegged_spoke',[(.053*cos(v),1.46+.053*sin(v)),(.256*cos(v),1.46+.256*sin(v))],'face',.023)
     ring('axle_collar',0,1.46,.062,.062,'brass',.012,10)
     for ddd in [-.54,-.48,-.42]:motif('waterline_tally',[(ddd,1.30),(ddd+.046,1.43)],'accent',.010)
     indicator(.45,1.48)
    else:
     # Interlaced reed carrier and three long fluted leaf carvings.
     for kk in range(5):motif('braided_reed',[(-.53,1.16+kk*.063),(-.28,1.21+kk*.063),(0.,1.16+kk*.063),(.28,1.21+kk*.063),(.53,1.16+kk*.063)],'brass' if kk%2 else 'accent',.014)
     for kk in range(7):
      xx=-.48+kk*.15;motif('reed_upright',[(xx,1.15),(xx+.03,1.30),(xx,1.48)],'face',.012)
     for xx in [-.35,0,.35]:
      plaque('hewn_waterleaf',[(xx-.125,1.54,1.56),(xx-.047,1.53,1.65),(xx+.024,1.58,1.74),(xx+.135,1.76,1.77)],'accent',.031)
    # Amber oil-lantern with shaped bowl, wick globe and protective cage.
    def lamp_ring(h,r):
     return [(mid+W*.74+r*cos(2*pi*i/12),t+.063*sin(2*pi*i/12),h) for i in range(13)]
    for name,pairs,mat in [('copper_hood',[(1.94,.04),(1.90,.12),(1.86,.16),(1.84,.13)],'dark'),('flame_glass',[(1.61,.043),(1.66,.100),(1.76,.115),(1.86,.074)],'glow'),('lamp_bowl',[(1.57,.055),(1.60,.114),(1.64,.11)],'iron')]:
     center=coord(mid+W*.74,t,0)
     loft_rows=[(center[2]+h,[(center[0]+r*cos(2*pi*q/12),center[1]+r*sin(2*pi*q/12)) for q in range(12)]) for h,r in sorted(pairs)]
     emit(name,'loft('+fmt(loft_rows)+')',mat)
   elif STYLE=='redneck':
    # Glazed lower herringbone and exposed brick above a carved millwork rail.
    for row in range(3):
     count=max(1,round(span/.48)); ss0=a0+.03; step=(span-.06)/count
     for tile in range(count):
      r0=ss0+tile*step
      shift=.105 if row%2 and tile>0 else 0
      r1=ss0+(tile+1)*step+(.105 if row%2 and tile<count-1 else 0)
      run('clinker_course',r0+shift+.01,r1-.01,[(sign*(half-.021),.36+row*.16),(sign*(half-.039),.38+row*.16),(sign*(half-.038),.493+row*.16),(sign*(half-.020),.512+row*.16)],'accent' if row==1 and tile%4==0 else 'body',.006 if crafts else .023)
    if crafts:
     # Wainscot with profiled frieze, deeper reveals + intermittent warm functional lamps.
     run('millwork_chair_rail',a0+.025,b0-.025,[(sign*(half-.02),.88),(sign*(half-.055),.90),(sign*(half-.064),.94),(sign*(half-.02),.972)],'face',.024)
     if (j+k+(1 if sign<0 else 0))%2==0:
      at=W*.61;ring('enameled_light_cage',at,2.00,.091,.156,'iron',.020);motif('edison_filament',[(at-.027,1.94),(at,2.05),(at+.022,1.96)],'glow',.014)
     hit=next(((c,m) for c,side,m in sites if side==sign and a0<=c<b0),None)
     if hit:
      state=dict(globals());state['mid']=hit[0];craft.dress(state,hit[1])
     continue
    plaque('enamel_cartouche',[(-W,1.17,1.84),(-W+.085,1.095,1.92),(W-.085,1.095,1.92),(W,1.17,1.84)],'dark')
    motif('brass_rule',[(-W+.12,1.17),(W-.12,1.17)],'brass');motif('brass_rule',[(-W+.12,1.85),(W-.12,1.85)],'brass')
    # Stamped saw medallion and crossed felling axes.
    saw=[(.278*cos(i*pi/18)*(1 if i%2 else 1.19),1.52+.278*sin(i*pi/18)*(1 if i%2 else 1.19)) for i in range(37)]
    motif('sawmill_badge',saw,'brass',.023)
    for mirror in (-1,1):
     motif('hickory_handle',[(mirror*-.245,1.29),(mirror*.18,1.69)],'face',.028)
     motif('axe_head',[(mirror*.10,1.68),(mirror*.18,1.72),(mirror*.33,1.70),(mirror*.26,1.59),(mirror*.12,1.63)],'brass',.014)
    for off in (-W*.74,W*.74):
     ring('lamp_guard',off,1.53,.145,.20,'iron',.025)
     motif('filament',[(off-.048,1.45),(off,1.63),(off+.044,1.45)],'glow',.011)
   elif STYLE=='spacex':
    # Recessed pressure door skins: folded return faces, signal strips and actual removable latch ears.
    for i in (-1,0,1):
     center=i*W*.63; ww=W*.277
     plaque('pressure_skin',[(center-ww,.49,1.71),(center-ww+.09,.405,1.87),(center+ww-.11,.405,1.87),(center+ww,.53,1.73)],'face' if i else 'dark',.041)
     motif('status_blade',[(center-ww+.07,.66),(center-ww+.07,1.53),(center-ww+.15,1.65)],'glow',.016)
     for y in (.60,1.58):motif('cam_latch',[(center+ww-.16,y),(center+ww-.07,y+.042),(center+ww-.08,y+.12)],'iron',.018)
    if bay==0:
     ring('orbital',.06,1.23,.29,.12,'brass',.013)
     ring('orbital',.06,1.23,.11,.265,'glow',.014)
     motif('capsule_silhouette',[(-.035,1.04),(-.055,1.31),(-.018,1.44),(.027,1.50),(.075,1.42),(.093,1.31),(.090,1.06)],'face',.022)
    elif bay==1:
     # Recessed service cassette: accordion grille/quick-release catches, asymmetric hose path.
     for nn in range(6):
      hh=1.09+nn*.065;motif('fan_louvre',[(-.27,hh-.01),(-.19,hh+.028),(.24,hh+.028),(.28,hh+.012)],'face',.016)
     motif('service_conduit',[(-.32,.81),(-.32,.97),(-.25,1.017),(.24,1.017),(.33,1.09),(.33,1.48)],'brass',.020)
     indicator(-.18,1.61,1)
    else:
     # Glazed evacuation diagram: separate radial line diagrams, physical stanchions and power indicators.
     for dz,mat in [(0,'glow'),(.135,'brass')]:
      motif('egress_diagram',[(-.29,1.15+dz),(-.09,1.15+dz),(.12,1.36+dz),(.31,1.36+dz)],mat,.016)
      for xo,yy in [(-.20,1.15),(.022,1.26),(.24,1.36)]:ring('relay_dot',xo,yy+dz,.032,.032,'face',.006,9)
    line('ceiling_ribbon',a0+.24,b0-.24,sign*(half-.263),2.52,'glow',.027)
   elif STYLE=='outcast':
    # Pointed blind arcade, triple archivolt, trefoil oculus, iron grilles, guttering candle sconces.
    for off in ((-W*.63,0,W*.63) if bay==0 else (-W*.53,W*.53)):
     ww=W*.26
     plaque('recess',[(off-ww,.49,1.60),(off-ww*.75,.47,1.85),(off-.03,.47,2.12),(off+.03,.47,2.12),(off+ww*.75,.47,1.85),(off+ww,.49,1.60)],'dark')
     for ff in (.9,1.07):
      motif('gothic_lancet',[(off-ww*ff,.49),(off-ww*ff,1.47),(off-ww*.95*ff,1.66),(off-ww*.72*ff,1.84),(off,2.09+.06*(ff-1)),(off+ww*.72*ff,1.84),(off+ww*.95*ff,1.66),(off+ww*ff,1.47),(off+ww*ff,.49)],'face' if ff>1 else 'brass',.025 if ff>1 else .018)
     for a1 in ((pi/2,pi*7/6,pi*11/6) if bay==0 else (pi/2,)):ring('trefoil',off+.065*cos(a1),1.71+.065*sin(a1),.072,.072,'brass',.011,10)
     for z in (-.06,.06):motif('spire',[(off+z,.64),(off+z,1.24),(off,1.43)],'accent',.017)
     motif('wax_taper',[(off-.08,.77),(off-.074,.89)],'face',.026);motif('flame',[(off-.075,.897),(off-.07,.947),(off-.087,.987)],'glow',.021)
   else:
    # Former glazed municipal tile, rain streaks, torn grille and sagging live service looms.
    for row in range(4):
     count=max(1,round(span/.54))
     for i in range(count):
      lo=a0+.035+i*(span-.07)/count;hi=a0+.035+(i+1)*(span-.07)/count
      if (i+row*2+j)%11==3:continue
      y=.31+row*.32
      run('cracked_ceramic',lo+.012,hi-.012,[(sign*(half-.019),y),(sign*(half-.041),y+.025),(sign*(half-.040),y+.264),(sign*(half-.021),y+.293)],'accent' if row==3 else 'face',.016)
    u=sign*(half-.075);t=sign*(half-.096)
    motif('broken_glaze',[(-.82,1.24),(-.58,1.11),(-.52,1.15),(-.38,.98),(-.22,.95),(-.12,.76)],'iron',.009)
    for i in range(3):motif('hanging_cable',[(-W,2.22+i*.035),(-W*.58,2.07+i*.04),(0,2.02+i*.042),(W*.55,2.06+i*.043),(W,2.28+i*.035)],'iron',.014+i*.002)
    plaque('rust_backplate',[(-.32,1.49,1.80),(-.265,1.44,1.86),(.265,1.44,1.86),(.32,1.49,1.80)],'dark')
    for i in range(7):motif('vent_louver',[(-.23,1.50+.041*i),(.212,1.52+.041*i)],'brass',.011)
    if j%3!=1:line('working_fluorescent',mid-.41,mid+.41,sign*(half-.046),1.96,'glow',.029)
if ROUTE=='city':
 sheet('service_terminal_wall',[[(total,-half,h),(total,half,h)] for h in (0.,3.55)],'dark',.10)
flush()
(WORK/f'{STYLE}_{ROUTE}_batches.txt').write_text('\n'.join(map(str,batches)))
print(STYLE,ROUTE,n,'authored parts;',len(batches),'chunks')
