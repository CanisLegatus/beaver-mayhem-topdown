"""Sculta 0.4.7: emit four assemblies of the neutral municipal EMU, metres/Z-up.
The Godot conversion only batches and assigns shader vertex attributes."""
import argparse, math, random, pathlib, subprocess
P=argparse.ArgumentParser();P.add_argument('out',type=pathlib.Path);P.add_argument('--sculta',default="sculta");opt=P.parse_args()
out=opt.out;out.mkdir(parents=True,exist_ok=True)
pal=['5faaa1','dec992','603725','584439','36505a','a4633f','626056','843e35','c8c0a3','486066','b29873','9a964d','cab782','e1b478','b69465','45372d']
def v(*a):return '('+','.join(f'{x:.5f}' for x in a)+')'
def add(k,expr):
 global i
 i+=1
 if k=='glass':material='mat("glass", color=(0.44,0.64,0.62,0.62), alpha=0.62)'
 elif k=='screen':material='mat("screen",color=(0.05,0.07,0.07))'
 else:
  tint=pal[k%16];rgb=[int(tint[j:j+2],16)/255 for j in (0,2,4)]
  material=f'mat("m{k:02d}",color={v(*rgb)},roughness=.82)'
 parts.append(f'p{i} = {expr} | {material}')
def box(k,x,y,z,w,d,h,rz=0):
 add(k,f'box({w:.5f},{d:.5f},{h:.5f})'+(f' | rot(0,0,{rz})' if rz else '')+f' | move{v(x,y,z)}')
def cyl(k,x,y,z,r,h,seg=10,rot=(0,0,0)):
 add(k,f'cyl({r:.4f},{h:.4f},segs={seg}) | rot{v(*rot)} | move{v(x,y,z)}')
def poly(k,points,y,t=.09):
 # extruded cross section in X/Z, rotated to vertical, thin wall depth on Y.
 add(k,'extrude2d(['+','.join(v(*p) for p in points)+f'],{-.5*t:.4f},{.5*t:.4f}) | rot(90,0,0) | move(0,{y:.4f},0)')
def bar(k,a,b,r=.028,seg=7):
 dx,dy,dz=[b[j]-a[j] for j in range(3)];length=math.sqrt(dx*dx+dy*dy+dz*dz)
 cyl(k,*[(a[j]+b[j])/2 for j in range(3)],r,length,seg,(0,math.degrees(math.acos(dz/length)), math.degrees(math.atan2(dy,dx))))
def roof(x0,x1):
 # True hollow arched roof with rolled shoulders, not a closed solid obstructing the cabin.
 arc=[(-2.28,2.52),(-2.22,2.67),(-1.96,2.85),(-1.35,2.97),(0,3.015),(1.35,2.97),(1.96,2.85),(2.22,2.67),(2.28,2.52)]
 path=arc+[(y,z-.11)for y,z in reversed(arc)]
 add(6,'extrude2d(['+','.join(v(-z,y) for y,z in path)+f'],{x0},{x1}) | rot(0,90,0)')
def make(part):
 global i,parts
 i=0;parts=['# Neutral emergency-stock EMU, Sculta-Pipe Z-up.']
 r=random.Random(9217+len(part))
 if part in ('Pioneer','Service'):
  lead=part=='Pioneer';x0=-8.0;x1=8.0
  roof(x0,x1);box(3,0,0,-.116,16.,4.57,.23)
  for s in [-1,1]:
   # Horizontal rub rail; separate from actual large openings.
   box(2,0,s*2.26,.105,15.95,.15,.13)
   box(0,0,s*2.25,2.4,15.97,.115,.22)
   for j,(lo,hi) in enumerate([(-7.97,-5.91),(-4.09,-.91),(.91,4.09),(5.91,7.97)]):
    c=(lo+hi)/2; w=hi-lo
    hurt=(j==(1 if lead else 2) and s==(1 if lead else -1)) or (j==3 and s==-1)
    if hurt:
     # Two disconnected torn sheets surround a completely EMPTY jagged aperture.
     poly(0,[(lo,.15),(c-.31,.15),(c-.43,.32),(c-.18,.49),(c-.37,.62),(c-.15,.86),(c-.51,1.08),(lo,1.08)],s*2.25)
     poly(0,[(c+.22,.15),(hi,.15),(hi,1.08),(c+.32,1.08),(c+.51,.92),(c+.13,.78),(c+.38,.58),(c+.14,.37)],s*2.25)
     for dx in [-.20,.16]:bar(2,(c+dx-.1,s*2.23,.20),(c+dx+.02,s*2.32,.81),.022)
    else:
     box(0,c,s*2.25,.62,w,.105,.95)
     # contrasting number plate / vent louvers beneath windows.
     box(1,c,s*2.309,.824,w-.07,.023,.125)
     if j%2==0:
      box(2,c,s*2.315,.46,.74,.03,.35)
      for z in [.35,.414,.478,.54]:box(6,c,s*2.344,z,.65,.045,.02)
    box(1,c,s*2.25,2.10,w,.125,.36)
    # recessed enamel window gaskets and a true shattered or missing pane.
    for x in [lo+.07,hi-.07,c]:
     box(2,x,s*2.25,1.47,.085,.13,.96)
    for z in [1.035,1.913]:box(15,c,s*2.25,z,w,.16,.07)
    for n,xc in enumerate([(lo+c)/2,(c+hi)/2]):
     # Center car's west wall: an intentionally unobstructed double bay.
     if not lead and j==2 and s==-1:
      l,rim=(lo+.12,c-.055) if n==0 else (c+.055,hi-.12)
      poly('glass',[(l,1.08),(rim,1.08),(rim-.58,1.20),(rim-.43,1.37),(l+.37,1.17),(l+.21,1.43),(l,1.57)],s*2.235,.032)
      poly('glass',[(l,1.60),(l,1.88),(rim,1.88),(rim,1.49),(rim-.21,1.68),(rim-.43,1.66),(rim-.47,1.82),(l+.20,1.78)],s*2.235,.032)
      for pts in [[(l+.21,1.43),(l+.37,1.17),(rim-.43,1.37)],[(rim,1.49),(rim-.21,1.68),(rim-.43,1.66)]]:
       for ii in range(len(pts)-1):
        a,b=pts[ii:ii+2];bar(8,(a[0],s*2.235,a[1]),(b[0],s*2.235,b[1]),.011,5)
     elif hurt and n==0:
      poly('glass',[(lo+.10,1.86),(c-.07,1.86),(c-.21,1.71),(lo+.27,1.83),(lo+.11,1.49)],s*2.265,.028)
     elif (j+n+s)%4!=0:box('glass',xc,s*2.24,1.47,w*.5-.115,.026,.81)
     else: # boarded diagonal, with broken ends; visible silhouette.
      bar(5,(xc-w*.20,s*2.32,1.12),(xc+w*.20,s*2.32,1.80),.058)
    # Interior seats ride outside the host clearance envelope.
    for n in range(3 if w>3 else 2):
     count=3 if w>3 else 2; xx=lo+(n+.5)*w/count
     box(7 if (n+j)%3 else 5,xx,s*1.83,.47,w/count-.08,.59,.19)
     box(7,xx,s*2.075,.73,w/count-.10,.12,.43)
     if (n+j)%2==0:box(10,xx+.15,s*1.82,.572,.21,.23,.012,13)
    for x in [lo+.15,hi-.15]:
     cyl(8,x,s*1.50,1.41,.039,2.66,8)
    # Distinct blind-riveted exterior patch and torn station notices inside.
    if j in [0,2]:
     box(5,c+.13,s*2.327,.53,.49,.032,.29,0)
     for dx in [-.205,.205]:
      for z in [.425,.635]:cyl(2,c+dx+.13,s*2.352,z,.027,.025,7,(90,0,0))
    if j in [1,3]:
     box(12,c,s*2.17,2.09,1.04,.022,.29)
    elif j==0:
     box(14,c,s*2.320,2.08,1.10,.026,.29)
     # Narrow red emergency cabinet and cream handle inside the saloon.
     box(7,hi-.22,s*2.14,1.56,.29,.12,.43)
     box(1,hi-.16,s*2.067,1.57,.026,.027,.12)
   for x in [-5.,0.,5.]:
    # Jambs on sides; 1.77 m clear entrance. No crossing props in doorways.
    for sx in [-.90,.90]:box(2,x+sx,s*2.28,1.15,.048,.12,2.22)
    box(4,x,s*2.257,2.26,1.86,.13,.092)
   bar(8,(-7.87,s*1.45,2.32),(7.87,s*1.45,2.32),.036)
   for x in [-6.65,-4.0,-2.62,.92,3.69,6.52]:
    bar(9,(x,s*1.45,2.28),(x-.075,s*1.45,2.01),.022)
    bar(9,(x-.075,s*1.45,2.01),(x+.11,s*1.45,2.01),.025)
    bar(9,(x+.11,s*1.45,2.01),(x,s*1.45,2.28),.022)
   for x in [-7.3,-4.8,-1.7,1.2,4.1,7.45]:
    box(2,x,s*2.12,2.68,.105,.51,.08)
  # Roof exhaust housings, rain channels, wheels, two independent underframe bogies.
  for x in [-5.7,4.6]:
   box(15,x,0,-.49,2.38,2.42,.51)
   for dx in [-.76,.76]:
    for s in [-1,1]:cyl(3,x+dx,s*1.33,-.53,.39,.2,14,(90,0,0))
   box(6,x,0,3.06,1.49,.99,.19)
   for dx in [-.51,-.34,-.17,0,.17,.34,.51]:box(15,x+dx,0,3.162,.071,.86,.025)
  for x in [-6.45,-3.22,.68,4.23,7.0]:
   box(15,x,0,2.855,1.15,.27,.11);box(29 if x not in [-3.22,7.] else 8,x,0,2.788,.98,.18,.038)
  # Creased patches and spills sit below sole, away from thresholds. No raised trip colliders.
  for x,y,k,R in [(-3.1,-.38,9,.46),(2.2,1.09,11,.35),(5.75,-.79,3,.5),(-1.23,.57,9,.27)]:
   points=[]
   for n in range(17):
    th=2*math.pi*n/17;rr=R*r.uniform(.65,1.);points.append((x+1.6*rr*math.cos(th),y+rr*math.sin(th)))
   add(k,'extrude2d(['+','.join(v(*p)for p in points)+'],.002,.005)')
  # Source is asymmetrical: repair/electrical incidents are found in the Service
  # car, not blindly tiled on the end cars. Fixtures outside door/camera sweep.
  if not lead:
   # Smashed protective channel, exposed conduit, zip ties and scorched ceiling.
   box(15,2.77,-.76,2.789,1.94,.37,.045,-3)
   box(13,2.45,-.76,2.760,.71,.285,.097,3)
   box(2,2.94,-.77,2.661,.32,.115,.086,-17)
   box(1,3.39,-.75,2.703,.17,.37,.045,-11)
   bar(15,(1.86,-.76,2.79),(3.62,-.76,2.79),.041,6)
   wires=[
    (11, [(1.98,-.84,2.79),(2.14,-.91,2.68),(2.32,-.80,2.48),(2.42,-.75,2.34)]),
    (7, [(2.95,-.72,2.77),(2.78,-.60,2.60),(2.61,-.67,2.39),(2.49,-.71,2.43)]),
    (4, [(2.91,-.68,2.76),(2.78,-.73,2.56),(2.82,-.86,2.43),(2.96,-.95,2.48)]),
    (10, [(2.95,-.89,2.766),(3.28,-.85,2.69),(3.72,-.78,2.76)])]
   for k,line in wires:
    for aa,bb in zip(line,line[1:]):bar(k,aa,bb,.018,6)
   # Arc anchor matches both bare copper tips in the runtime effect.
   bar(5,(2.42,-.75,2.34),(2.465,-.73,2.365),.010,5)
   bar(5,(2.49,-.71,2.43),(2.489,-.72,2.398),.010,5)
   for xx in [3.04,3.29]:
    box(15,xx,-.807,2.739,.065,.09,.085,14)
   # Open equipment cabinet at the upper west flank; dark void and cable runs.
   box(15,6.70,-2.16,2.20,.95,.083,.32)
   for dx,z,ww,hh in [(-.47,2.20,.075,.36),(.47,2.20,.06,.36),(0,2.37,1.0,.07),(0,2.03,1.0,.085)]:
    box(8,6.70+dx,-2.092,z,ww,.093,hh,-6 if dx<0 else 0)
   for k,z in [(7,2.124),(4,2.196),(11,2.277)]:
    bar(k,(6.36,-2.094,z),(6.90,-2.076,z+.035),.019,5)
   # Torn interior lining bent down, matte insulation visible behind the gap.
   poly(13,[(5.99,2.36),(6.53,2.38),(6.46,2.27),(6.24,2.20),(6.05,2.28)],-2.067,.056)
   poly(6,[(5.92,2.36),(6.26,2.33),(6.14,2.21),(6.00,2.22)],-2.003,.049)
   # Low-contrast grime and a single big stale yellow puddle clear of all thresholds.
   for k,xx,yy,sx,sy in [(9,7.30,1.45,.49,.35),(11,7.26,1.46,.43,.31),(11,6.81,1.31,.10,.079),(9,6.91,1.53,.08,.08),(13,7.52,1.35,.17,.08)]:
    pts=[]
    for n in range(13):
     th=math.tau*n/13;t=r.uniform(.76,1.)
     pts.append((xx+sx*t*math.cos(th),yy+sy*t*math.sin(th)))
    add(k,'extrude2d(['+','.join(v(*point) for point in pts)+f'],{.005+k*.00035:.5f},{.006+k*.00035:.5f})')
   # True bottle neck, jagged shoulder and a handful of glass slivers.
   for yy,xx,zz,rz in [(1.17,6.89,.062,20),(1.29,6.58,.075,-43)]:
    bar(4,(xx,yy,zz),(xx+.19*math.cos(math.radians(rz)),yy+.19*math.sin(math.radians(rz)),zz+.028),.039,8)
    bar(8,(xx,yy,zz),(xx+.021*math.cos(math.radians(rz)),yy+.021*math.sin(math.radians(rz)),zz+.002),.048,8)
    for t in range(3):
     a=t*.043;box(4,xx+.15+a,yy-.026+t*.034,zz-.025,.082,.026,.067,rz+20*t)
   for n in range(13):
    xx=6.6+r.uniform(-.26,.68);yy=1.27+r.uniform(-.16,.19);t=r.uniform(.019,.046)
    pts=[(xx-t,yy+.018),(xx+.008,yy-t),(xx+1.24*t,yy+.83*t)]
    add([4,8,6][n%3],'extrude2d(['+','.join(v(*point) for point in pts)+'],.008,.017)')
   # Scattered transfers, folds and ripped filler use unequal positions and poses.
   for k,x,y,rx in [(10,-6.92,-1.30,31),(1,-4.02,1.15,-47),(12,4.14,1.12,-29)]:
    box(k,x,y,.013,.21,.115,.024,rx)
    box(13,x+.077,y+.022,.025,.044,.08,.007,rx+31)
  else:
   # Alternate age in end cars: fallen paper, exposed patched bracket and bench padding.
   for x,y,z,k,a in [(-6.48,1.16,.017,10,-32),(4.13,-1.37,.020,1,25),(2.10,1.84,.566,13,16)]:
    box(k,x,y,z,.17,.105,.017,a)
   bar(2,(6.49,-1.41,2.298),(6.55,-1.43,2.03),.029,6)
   bar(2,(6.55,-1.43,2.03),(6.71,-1.643,1.993),.031,6)
   box(13,2.14,1.92,.563,.285,.171,.025,9)
   box(15,3.62,2.132,2.244,.3,.103,.08,-13)
  for s in [-1,1]:
   end=8.0*s
   if lead and s==-1:continue
   for sy in [-1,1]:box(0,end,sy*1.61,1.17,.102,1.30,2.36)
   box(1,end,0,2.49,.10,4.4,.28)
  if lead:
   # blunt chevron municipal cab: raked front glazings, protective grille, paired lamp pods.
   box(3,-8.66,0,-.12,1.46,4.20,.24);roof(-9.38,-7.98)
   for s in [-1,1]:
    box(0,-8.63,s*2.22,.65,1.35,.13,1.28)
    box('glass',-8.67,s*2.22,1.73,1.22,.052,.83)
    box(0,-8.64,s*2.22,2.37,1.45,.14,.42)
    box(1,-9.36,s*1.12,.85,.19,2.23,1.6)
    box('glass',-9.36,s*1.12,1.91,.068,1.98,.72)
    box(0,-9.36,s*1.12,2.49,.20,2.24,.39)
    box(2,-9.39,s*2.10,1.91,.17,.18,1.13)
    box(2,-9.40,s*1.22,.94,.18,.70,.38)
    for yy in [.18,-.18]:cyl(45,-9.504,s*1.22+yy,.95,.117,.072,14,(0,90,0))
    for j in range(5):box(2,-9.468,s*.60,.35+j*.094,.071,.81,.032)
   box(4,-8.88,0,.83,.62,3.24,.23)
   box('screen',-9.10,0,1.24,.055,1.17,.39)
   box(2,-9.48,0,.14,.34,4.11,.20)
   box(2,-9.72,0,-.26,.62,.34,.31)
 elif part=='Door':
  # Base leaf starts at center seam and runs +X, no shift in closed pose.
  box(0,.433,0,.585,.866,.106,1.17);box(1,.433,0,2.073,.866,.106,.258)
  for x in [.032,.817]:box(2,x,0,1.54,.063,.099,.89)
  for z in [1.14,1.932]:box(2,.433,0,z,.82,.1,.047)
  box('glass',.43,0,1.54,.722,.047,.73)
  box(2,.054,.072,.895,.047,.022,.33)
  box(1,.43,.060,.77,.81,.014,.082)
 elif part=='Gangway':
  box(3,0,0,-.044,.57,1.89,.087)
  for x in [-.203,-.106,0,.107,.203]:
   for s in [-1,1]:box(15,x,s*1.00,1.19,.072,.14,2.44)
   box(15,x,0,2.44,.072,2.06,.091)
 file=out/(part+'.sculta');file.write_text('\n'.join(parts)+'\n')
 print(part,i,flush=True)
 subprocess.run(opt.sculta.split()+['eval','--scene','--out',str(out/(part+'.glb')),str(file)],check=True,stdout=subprocess.DEVNULL)
for part in ['Pioneer','Service','Door','Gangway']:make(part)
