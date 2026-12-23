"""Original Sculta source generator. Inputs in the real station's Godot coordinates (world X,height,world Z)."""
from pathlib import Path
import math,random,subprocess,re,sys,os
from math import sin,cos,pi
P=Path(__file__).parent;WORK=Path(os.environ['RUIN_STAGE']);WORK.mkdir(parents=True,exist_ok=True)
styles={'tile':('9faca0',.83,.03),'concrete':('837e71',.94,.04),'floor':('867e72',.85,.02),'metal':('92785c',.68,.37),'iron':('554f48',.75,.44),'wet':('5f6149',.23,.04),'sick':('8a7b49',.48,.02),'debris':('b3a68a',.91,.02),'paint':('588175',.74,.12),'light':('c3d6b3',.44,.0),'amber':('dd8756',.4,.02),'glass':('57877e',.27,.28),'sign':('d9cfb5',.75,.12),'booth':('adb5ab',.82,.05)}
styles.update({'sludge':('746644',.43,.05),'notice':('a4a287',.88,.01),'tag':('b8baaa',.74,.01)})
rnd=random.Random(8220);seq=[];batches=[];n=0;kit='';cli=os.getenv('SCULTA','sculta')
def fmt(a):
 if isinstance(a,(list,tuple)):return ('[' if type(a)==list else '(')+','.join(map(fmt,a))+(']' if type(a)==list else ')')
 return f'{a:.4f}'.rstrip('0').rstrip('.') if abs(a)>.00005 else '0'
def pos(p):return (p[0],-p[2],p[1])
def flush():
 global seq
 if not seq:return
 i=len(batches);src=WORK/f'{kit}_{i:03}.sculta';dst=src.with_suffix('.glb')
 for attempt in range(6):
  src.write_text('units("m")\n'+'\n'.join(seq));r=subprocess.run([cli,'eval','--strict','--scene','--pivot','origin','--out',str(dst),str(src)],capture_output=True,text=True)
  if r.returncode==0:break
  diag=r.stderr+r.stdout;k=re.search(r'line (\d+): tube\(\)',diag)
  if not k:raise RuntimeError(f'{src}: '+diag)
  j=int(k.group(1))-2;seq[j]=re.sub(r',r=([0-9.]+)\)',lambda m:',r='+fmt(float(m.group(1))*.6)+')',seq[j],count=1)
 else:raise RuntimeError(diag)
 batches.append(str(dst));seq=[]
def begin(s):
 global kit,n,batches,seq
 if kit:finish()
 kit=s;n=0;batches=[];seq=[]
def finish():
 flush();(WORK/f'{kit}_batches.txt').write_text('\n'.join(batches));print(kit,n,flush=True)
def emit(name,expr,mat):
 global n
 n+=1;c,rough,metal=styles[mat];v=tuple(int(c[i:i+2],16)/255 for i in (0,2,4));e=',emissive='+fmt(tuple(q*.65 for q in v)) if mat in ('amber','light') else ''
 seq.append(f'{name}_{n} = {expr} | mat("{mat}",color={fmt(v)},roughness={rough},metallic={metal}{e})')
 if len(seq)>=48:flush()
def sheet(name,rows,mat,th=.032):emit(name,'sheet('+fmt([[pos(p) for p in row] for row in rows])+',t='+fmt(th)+')',mat)
def rod(name,pts,mat,r):emit(name,'tube('+fmt([pos(p) for p in pts])+',r='+fmt(r)+')',mat)
def along(n,x0,x1,profile,m,t):sheet(n,[[(x,y,z) for y,z in profile] for x in (x0,x1)],m,t)
def across(n,z0,z1,profile,m,t):sheet(n,[[(x,y,z) for x,y in profile] for z in (z0,z1)],m,t)
def patch(n,center,a,b,material,rx,ry,seed,t=.012):
 # Watertight lofted foil, lid, grate or debris silhouette, asymmetric not rectangular.
 x,y,z=center;r=random.Random(seed);circ=[(.86+r.random()*.17,i*2*pi/12) for i in range(12)]
 def ring(scale,off):return [pos((x+a[0]*rx*rr*cos(q)*scale+b[0]*ry*rr*sin(q)*scale+off[0],y+a[1]*rx*rr*cos(q)*scale+b[1]*ry*rr*sin(q)*scale+off[1],z+a[2]*rx*rr*cos(q)*scale+b[2]*ry*rr*sin(q)*scale+off[2])) for rr,q in circ]
 xy=[(rx*rr*cos(q),ry*rr*sin(q)) for rr,q in circ]
 sec=[(-t,[(u*.93,v*.93) for u,v in xy]),(0,xy)]
 emit(n,'loft('+fmt(sec)+')'+(' | rot(90,0,0)' if b[1] else '')+' | move'+fmt(pos(center)),material)
def vessel(n,x,y,z,prof,m,lean=.0,sides=10):
 sec=[]
 for h,r in prof:sec.append([pos((x+lean*h+r*cos(2*pi*q/sides),y+h,z+r*sin(2*pi*q/sides))) for q in range(sides)])
 emit(n,'loft('+fmt([(row[0][2],[(p[0],p[1]) for p in row]) for row in sec])+')',m)
def junk(x,y,z,amount,seed,spread=(1,.35)):
 r=random.Random(seed)
 for i in range(amount):
  xx=x+r.uniform(-spread[0],spread[0]);zz=z+r.uniform(-spread[1],spread[1]);s=r.uniform(.65,1.15)
  if i%7==0:
   vessel('dark_bottle',xx,y,zz,[(0,.045*s),(.035*s,.054*s),(.17*s,.05*s),(.213*s,.023*s),(.263*s,.02*s),(.27*s,.026*s)],'glass',r.uniform(-.35,.35),9)
  elif i%7==1:
   vessel('crushed_tin',xx,y,zz,[(0,.051),(.028,.057),(.079,.042),(.11,.05)],'metal',.28,7)
  elif i%7==2:
   sheet('wet_folded_carton',[[(xx-.16,y+.006,zz-.095),(xx-.14,y+.05,zz+.093)],[(xx+.04,y+.026,zz-.105),(xx+.03,y+.073,zz+.121)],[(xx+.17,y+.01,zz-.103),(xx+.18,y+.017,zz+.10)]],'debris',.006)
  elif i%7==3:
   patch('broken_tile',(xx,y+.019,zz),(1,0,0),(0,0,-1),'tile',.084*s,.06*s,i,.022)
  else:
   sheet('paper_scrap',[[(xx-.096*s,y+.012,zz-.062*s),(xx-.085*s,y+.035*s,zz+.047*s)],[(xx+.086*s,y+.035*s,zz-.049*s),(xx+.067*s,y+.016,zz+.052*s)]],'debris',.004)
def stains(x,y,z,seed,extent=1):
 r=random.Random(seed)
 for i in range(4):patch('dried_sick' if i==0 else 'runoff_pool',(x+r.uniform(-.38,.38)*extent,y+.01+i*.003,z+r.uniform(-.24,.24)*extent),(1,0,0),(0,0,-1),'sick' if i==0 else 'wet',r.uniform(.27,.53)*extent,r.uniform(.11,.30)*extent,seed+i,.005)
 for i in range(14):patch('speckled_runoff',(x+r.uniform(-.92,.92)*extent,y+.011,z+r.uniform(-.45,.45)*extent),(1,0,0),(0,0,-1),'sick' if i%3==0 else 'wet',r.uniform(.012,.06),r.uniform(.012,.05),seed+i,.003)
def bag(x,y,z,size,k):
 r=random.Random(k);sec=[]
 for h,rad in [(0,.36),(.11,.48),(.34,.42),(.55,.15),(.59,.04),(.66,.09)]:
  sec.append([pos((x+size*(.15*h+rad*(1+.11*sin(q*2.7+k))*cos(q*pi/5)),y+size*h,z+size*rad*.72*(1+.09*sin(q+k))*sin(q*pi/5))) for q in range(10)])
 emit('knotted_refuse_sack','loft('+fmt([(row[0][2],[(p[0],p[1]) for p in row]) for row in sec])+')','iron')
def wallpanel(x0,x1,y,z,h,sign=1,mark=False):
 # Dado and chipped dirty plaster above. Unique glaze/damage baked on actual scale.
 along('concrete_substrate',x0,x1,[(y,z),(y+.12,z+.03*sign),(y+h-.14,z+.035*sign),(y+h,z)],'concrete',.10)
 along('municipal_dado',x0+.025,x1-.025,[(y+.12,z+.045*sign),(y+.17,z+.067*sign),(y+1.50,z+.067*sign),(y+1.54,z+.052*sign)],'tile',.025)
 along('enameled_belt',x0+.02,x1-.02,[(y+1.50,z+.070*sign),(y+1.54,z+.087*sign),(y+1.585,z+.087*sign),(y+1.602,z+.073*sign)],'paint',.019)
def cove(x0,x1,z,y,h,sign=1):
 along('concrete_haunch',x0,x1,[(y+h-.60,z),(y+h-.37,z+.10*sign),(y+h-.18,z+.29*sign),(y+h-.05,z+.62*sign),(y+h,z+.90*sign)],'concrete',.13)
def fluo(x,y,z,on,d=.85):
 along('broken_luminaire',x-d,x+d,[(y+.02,z-.10),(y+.09,z-.14),(y+.125,z-.111),(y+.125,z+.11),(y+.08,z+.13),(y+.02,z+.1)],'iron',.016)
 for zz in [-.056,.056]:
  rod('fluorescent_tube',[(x-d+.08,y+.02,z+zz),(x+d*(1 if on else .54)-.08,y+.02-(0 if on else .045),z+zz)],'light' if on else 'debris',.022)
def breach(x,y,z,w,h,sign,seed):
 # Large irregular spall with lifted, thick ceramic fragments, exposed mortar and bent reinforcement.
 a=(1,0,0);b=(0,1,0);r=random.Random(seed)
 patch('missing_plaster',(x,y,z+.082*sign),a,b,'iron',w,h,seed,.018)
 patch('raw_concrete',(x+.03,y+.03,z+.11*sign),a,b,'concrete',w*.87,h*.86,seed+1,.022)
 for k in range(6):
  xx=x+(k/5-.5)*w*1.35
  rod('exposed_rebar',[(xx,y-h*.51,z+.147*sign),(xx+.027,y-.07,z+.21*sign),(xx-.024,y+h*.38,z+.182*sign),(xx-.058,y+h*.57,z+.148*sign)],'metal',.017)
 for k in range(5):
  ang=r.uniform(0,2*pi);xx=x+w*.93*cos(ang);yy=y+h*.9*sin(ang)
  patch('detached_tile',(xx,yy,z+.12*sign),a,b,'tile',.15,.077,seed+k,.044)
def boundshell(xmin,xmax,zmin,zmax,y,h,door=0):
 along('pavement_bed',xmin,xmax,[(y-.075,zmin),(y-.018,zmin+.08),(y-.018,zmax-.08),(y-.075,zmax)],'floor',.13)
 along('soffit',xmin,xmax,[(y+h,zmin),(y+h+.055,zmin+.18),(y+h+.055,zmax-.18),(y+h,zmax)],'concrete',.12)
 for x,sign in [(xmin,1),(xmax,-1)]:
  if x==xmax and os.getenv('RUIN_ANNEX')=='1':
   holes=[(-4.94,-3.76),(.36,1.54)];c=zmin
   for a,b in holes+[(zmax,zmax)]:
    if a-c>.005:
     across('side_dado',c,a,[(x,y),(x-.018,y+.15),(x-.018,y+1.53),(x,y+1.58)],'tile',.08)
     across('side_plaster',c,a,[(x,y+1.53),(x,y+h-.36),(x-.17,y+h)],'concrete',.09)
    if b>a:
     across('door_lintel',a,b,[(x,y+2.20),(x-.038,y+2.33),(x,y+h-.36),(x-.17,y+h)],'concrete',.08)
     for edge in (a-.012,b+.012):along('welded_door_frame',x-.065,x+.097,[(.008,edge),(1.62,edge+.003),(2.212,edge+.006)],'metal',.019)
    c=b
   continue
  across('side_dado',zmin,zmax,[(x,y),(x+.018*sign,y+.15),(x+.018*sign,y+1.53),(x,y+1.58)],'tile',.08)
  across('side_plaster',zmin,zmax,[(x,y+1.53),(x,y+h-.36),(x+.17*sign,y+h)],'concrete',.09)
def shutter(x,y,z,w,h,sign=1,broken=False):
 # An actual recessed booth shell with folded sill, picked slats, twisted grille and weathered signboard.
 along('kiosk_chest',x-w,x+w,[(y,z-.72*sign),(y+.05,z+.19*sign),(y+.80,z+.20*sign),(y+.91,z+.24*sign),(y+.96,z+.19*sign),(y+.95,z-.72*sign)],'paint',.055)
 along('sill',x-w-.04,x+w+.04,[(y+.91,z+.19*sign),(y+.97,z+.35*sign),(y+1.00,z+.36*sign),(y+1.045,z+.28*sign),(y+1.045,z-.45*sign)],'metal',.019)
 for signx in (-1,1):
  xx=x+signx*w
  along('folded_jamb',xx-.051,xx+.051,[(y+.98,z+.07*sign),(y+h-.27,z+.07*sign),(y+h-.27,z-.73*sign),(y+.98,z-.73*sign)],'iron',.026)
 along('kiosk_hood',x-w-.11,x+w+.11,[(y+h+.10,z-.82*sign),(y+h+.21,z-.14*sign),(y+h+.14,z+.28*sign),(y+h-.23,z+.34*sign),(y+h-.265,z+.27*sign),(y+h-.23,z-.8*sign)],'paint',.047)
 for j in range(13):
  xx=x+(j/12-.5)*w*1.82;l=y+(1.75 if broken and 4<=j<=8 else 1.05);sag=-.17 if broken and j in (3,4,8) else 0
  rod('burglar_grille',[(xx+sag,l,z+.01*sign),(xx+sag*.20,l+.16,z+.035*sign),(xx,y+h-.29,z+.01*sign)],'metal',.012)
 for yy in (1.21,1.58,1.92):
  for xx0,xx1 in ([(-.88,-.38),(.39,.88)] if broken and yy<1.8 else [(-.88,.88)]):
   rod('grille_stay',[(x+xx0*w,y+yy,z+.022*sign),(x+xx1*w,y+yy,z+.022*sign)],'metal',.011)
 # Greasy transparent panes are chipped opaque dark-glass sidelight shards, clear opening in centre.
 for j in (-1,1):
  xx=x+j*w*.84
  sheet('fissured_pane',[[(xx-.095,y+1.01,z-.06*sign),(xx-.095,y+1.29,z-.06*sign)],[(xx+.046,y+1.01,z-.06*sign),(xx+.046,y+1.52,z-.06*sign)],[(xx+.11,y+1.01,z-.06*sign),(xx+.11,y+1.18,z-.06*sign)]],'glass',.009)
 along('lettering',x-w*.88,x+w*.88,[(y+h-.18,z+.355*sign),(y+h+.06,z+.345*sign)],'booth' if not broken else 'sign',.01)
def collector(x,y,z,sgn):
 # Room-scale burst valve, actually curved elbow split at the coupling, wheel + hanging piece, runoff below.
 side=sgn
 def t(p):return [(x+a,y+b,z+side*c) for a,b,c in p]
 rod('split_pressure_pipe_A',t([(-2.2,2.41,.11),(-1.6,2.41,.11),(-1.32,2.39,.17),(-1.13,2.23,.24),(-1.04,2.02,.29),(-1.04,1.61,.29),(-.96,1.45,.29),(-.76,1.38,.29),(-.07,1.38,.29)]),'metal',.125)
 rod('split_pressure_pipe_B',t([(.12,1.30,.31),(.49,1.25,.31),(.72,1.29,.31),(.91,1.44,.28),(1.05,1.66,.25),(1.46,1.70,.20)]),'metal',.123)
 for dx,cy in [(-.16,1.39),(.19,1.29),(-.64,1.38)]:
  rod('flange',t([(dx-.03,cy,.295),(dx+.03,cy,.295)]),'iron',.172)
 for j in range(8):
  ang=j*2*pi/8
  rod('coupling_bolt',t([(-.22,1.39+.142*cos(ang),.295+.142*sin(ang)),(-.12,1.39+.142*cos(ang),.295+.142*sin(ang))]),'debris',.017)
 rod('spindle',t([(-.62,1.38,.31),(-.62,1.38,.56)]),'iron',.036)
 pts=[(-.62+.23*cos(i*2*pi/17),1.38+.23*sin(i*2*pi/17),.54) for i in range(18)]
 rod('red_valve_wheel',t(pts),'metal',.029)
 for j in range(3):q=j*pi*2/3;rod('valve_spoke',t([(-.62,1.38,.54),(-.62+.212*cos(q),1.38+.212*sin(q),.54)]),'iron',.018)
 stains(x,y,z+side*.63,26,1.5)
 for dx in (.26,.68):
  vessel('forgotten_pail',x+dx,y,z+side*.52,[(0,.11),(.025,.12),(.25,.148),(.29,.146),(.30,.158)],'metal',.11,12)
  rod('pail_bail',t([(dx-.142,.27,.54),(dx-.08,.40,.56),(dx+.07,.42,.55),(dx+.145,.28,.54)]),'iron',.008)
def satchel(x,y,z):
 for j in range(2):
  patch('soaked_suitcase',(x,y+.16+j*.05,z),(1,0,0),(0,0,-1),'metal' if j==0 else 'debris',.45,.238,47,.16 if j==0 else .03)
 for dx in [-.18,.18]:rod('case_retaining_strap',[(x+dx,y+.14,z-.19),(x+dx,y+.212,z-.17),(x+dx,y+.215,z+.17),(x+dx,y+.135,z+.19)],'iron',.018)
 rod('case_handle',[(x-.065,y+.15,z+.21),(x-.065,y+.18,z+.26),(x+.07,y+.18,z+.26),(x+.07,y+.15,z+.21)],'iron',.017)
if __name__=='__main__':
 exec((P/'landmarks.py').read_text());exec((P/'envelope.py').read_text())
 begin('concourse')
 boundshell(-5.05,5.05,-7.65,4,0,3.8)
 if os.getenv('RUIN_ANNEX')=='1':
  sys.path.insert(0,str(P.parent/'faction_stations'));import facilities
  facilities.collar(sys.modules[__name__],'metal')
 for lo,hi in [(-5.05,-1.03),(1.03,5.05)]:wallpanel(lo,hi,0,-7.65,3.8)
 along('door_lintel',-1.04,1.04,[(2.4,-7.65),(2.47,-7.56),(3.8,-7.65)],'concrete',.075)
 for lo,hi in [(-5.05,-2.16),(2.16,5.05)]:wallpanel(lo,hi,0,4,3.8,-1)
 shutter(-3.55,0,-2.20,1.18,2.28);satchel(-4.42,0,-1.04)
 for zz in (-5.6,-1.2,2.1):fluo(1.0,3.54,zz,zz<0)
 for x,z,items in [(-4.37,-5.70,13),(4.14,.36,20),(3.75,-6.8,11)]:
  junk(x,.006,z,items,items+30,(.51,.45));bag(x-.21,0,z+.19,.70,items)
 stains(-2.90,0,-1.47,72);breach(2.83,1.54,-7.65,1.12,.75,1,39)
 for xsg in (-1,1):
  for j in range(2):
   x=xsg*(1.72+j*1.63)
   across('turnstile_pedestal',1.98,2.61,[(x-.27,.06),(x-.28,.18),(x-.228,1.02),(x-.134,1.16),(x+.09,1.19),(x+.24,1.07),(x+.27,.14),(x+.21,.06)],'paint',.055)
   rod('chipped_gate_arm',[(x, .85,2.10),(x+xsg*.43,.78,2.07),(x+xsg*.49,.70,2.03)],'metal',.029)
 hallmarks()
 if os.getenv('RUIN_ONLY_ENTRY')=='1':finish();sys.exit(0)
 begin('shaft')
 for idx in range(34):
  z=4+idx*12/34;ze=4+(idx+1)*12/34;y=-(idx+.8)*6.4/34
  across('ribbed_step',z,ze,[(-1.68,y-.06),(-1.65,y),(1.65,y),(1.68,y-.06)],'floor',.13)
  along('step_hem',-1.65,1.65,[(y+.006,ze-.062),(y+.01,ze-.016),(y+.004,ze)],'metal',.012)
 for sg in (-1,1):
  for h in (0,1.25,2.8):
   sheet('escalator_sides', [[(sg*(2.14-.03*k),-6.4*t+h+.02*k,4+t*12) for k in (0,1)] +[(sg*2.14,-6.4*t+h+(1.3 if h==0 else 1.60),4+t*12)] for t in (0,1)],'tile' if h==0 else 'concrete',.075)
  rod('escalator_handrail',[(sg*1.80,.84,3.81),(sg*1.80,.90,4.0),(sg*1.80,-5.46,15.95),(sg*1.80,-5.54,16.16)],'iron',.066)
  for i in range(7):
   z=4.5+i*1.72;yy=-(z-4)*6.4/12;rod('rail_elbow',[(sg*1.80,yy+.88,z),(sg*1.89,yy+.78,z),(sg*2.12,yy+.74,z)],'metal',.021)
 sheet('shaft_roof',[[(-2.16,3.78,4),(2.16,3.78,4)],[(-2.16,-2.62,16),(2.16,-2.62,16)]],'concrete',.12)
 for i in range(5):z=4.86+2.35*i;yy=-(z-4)*6.4/12;fluo(0,yy+3.51,z,i in (0,3),.65)
 shaft_sills()
 begin('platform')
 Y=-6.4
 # Far side of original double track mirrors the near platform, at 69-z. Wall behind empty tracks is centre divider.
 for near in (True,False):
  front=15 if near else 54;edge=26.23 if near else 42.77;sg=1 if near else -1
  lo,hi=sorted([front,edge]);along('pavement_bed',-14.4,14.4,[(Y-.10,lo),(Y-.01,lo+.09),(Y-.01,hi-.09),(Y-.10,hi)],'floor',.22)
  for a,b in ([(-14.4,-2.14),(2.14,14.4)] if near else [(-14.4,14.4)]):
   wallpanel(a,b,Y,front,4.05,sg);cove(a,b,front,Y,4.07,sg)
  for a,b in [(-14.4,6.6),(14.6,16)]:
   along('coffered_ceiling',a,b,[(Y+3.92,lo),(Y+4.18,lo+.72),(Y+4.18,hi-.73),(Y+3.92,hi)],'concrete',.14)
  along('warning_nose',-14.4,14.4,[(Y+.022,edge-.28*sg),(Y+.040,edge-.19*sg),(Y+.022,edge),(Y-.20,edge)],'metal',.025)
  for i in range(6):
   xx=-12+i*4.4;z=front+sg*3.2;fluo(xx,Y+3.80,z,i in (0,2,5))
  for j in range(4):
   xx=-11+5.25*j; junk(xx,Y+.005,front+.37*sg,14,430+j+int(near),(.76,.19))
  for xx in (-10.9,-6.2):
   bag(xx,Y,front+.46*sg,.91,int(abs(xx)));bag(xx+.42,Y,front+.38*sg,.65,int(abs(xx))-1)
  if near:
   shutter(-8.33,Y,front+.91,1.68,2.63,1,True);satchel(-8.45,Y,front+1.45);breach(4.66,Y+2.18,front,1.43,.93,1,808)
  else:collector(3.21,Y,front,-1);breach(-5.9,Y+1.48,front,1.0,.62,-1,341)
 # Track bed below platform; recessed central dividing service wall cut out at bridge crossing.
 along('ballast',-29,29,[(Y-1.06,26.35),(Y-1.00,27),(Y-1.00,42),(Y-1.06,42.68)],'concrete',.16)
 for centre in (29.32,39.68):
  for i in range(40):
   x=-19+i;along('sleeper',x-.09,x+.12,[(Y-.94,centre-1.14),(Y-.82,centre-1.05),(Y-.82,centre+1.05),(Y-.94,centre+1.14)],'iron',.09)
  for dz in (-.77,.77):
   along('rolled_rail',-26,26,[(Y-.82,centre+dz-.07),(Y-.80,centre+dz-.024),(Y-.70,centre+dz-.022),(Y-.665,centre+dz-.04),(Y-.655,centre+dz+.04),(Y-.70,centre+dz+.022),(Y-.79,centre+dz+.023),(Y-.82,centre+dz+.07)],'metal',.02)
 for a,b in [(-24,11.67),(14.56,24)]:
  for sg in (-1,1):z=34.5+.18*sg;wallpanel(a,b,Y-.98,z,4.18,sg)
 collector(-3,Y-0.98,34.3,-1);breach(3.7,Y+1.12,34.3,1.63,.93,-1,78)
 for s in (-1,1):
  for j in range(4):
   x=-12+j*4.54;z=34.5+s*.3
   rod('abandoned_trunking',[(x,Y+2.30,z),(x+1.32,Y+2.14,z+s*.18),(x+2.53,Y+1.94,z+s*.21),(x+3.84,Y+2.21,z)],'iron',.031)
 # Props on approved v3 geometry entirely outside the internal free volume; simple planar/wet debris on its floor only.
 platformshell();stoplandmarks()
 begin('passagedress')
 for x,z,y,seed,ax in [(27,10,Y,42,1),(35.5,10,Y,43,1),(20,13.3,Y,55,0),(40,12.4,Y,54,0),(13.12,30,Y+4.18,130,0),(13.12,39,Y+4.18,131,0),(1.7,-9.6,0,45,1)]:
  side=(-1 if seed%2 else 1);off=.84 if z<0 else 1.20
  xx=x+(off*side if not ax else 0);zz=z+(off*side if ax else 0)
  junk(xx,y+.026,zz,9,seed,(.30,.07) if ax else (.07,.32))
  stains(xx,y+.025,zz,seed,.48)
 # Locked supply aperture on the long interchange; without protruding into the aisle.
 for j,(x,z) in enumerate([(30.9,8.67),(34.6,11.33)]):
  s=1 if j==0 else -1
  breach(x,Y+1.26,z,.89,.53,s,95+j)
  for k in range(3):rod('failed_feeder',[(x-.72,Y+2.23+k*.042,z+.13*s),(x-.43,Y+2.12+k*.042,z+.153*s),(x+.14,Y+1.94+k*.041,z+.16*s),(x+.74,Y+2.12+k*.042,z+.13*s)],'iron',.015)
 passmarks()
 finish()
