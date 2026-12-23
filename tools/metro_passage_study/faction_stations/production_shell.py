"""Preserve every original reviewed modeled object; re-author only terminal wall, deck and aperture ranges that differ in production."""
from pathlib import Path
import math,re,sys,os,importlib.util
P=Path(__file__).parent;R=P.parent/'neutral_ruins';STYLE=sys.argv[1];ORIG=Path(sys.argv[2]);spec=importlib.util.spec_from_file_location('kernel',R/'author_ruins.py');k=importlib.util.module_from_spec(spec);spec.loader.exec_module(k)
ns={'beaver':['725038','bb8e58','3f3930','648352','ffc16c','9e7644','392f24','8f6c3e','607e55','b79e75','a3b8a2','dbc8a7'],'redneck':['8c4d39','d1af82','424749','52746a','ffd593','ad9060','38322c','855634','69594c','a34b42','95b7b2','e9dcb7'],'spacex':['a5b3bb','d9e3df','454e54','657b86','a4e7e1','b89a6b','282f35','78756a','658976','57727a','678995','c9dfdd'],'outcast':['49464a','898282','382c31','84383e','f7aa6c','a08b61','282529','5b463c','6f6b51','693843','6c4854','a79a79']}
if STYLE!='neutral':
 names=['body','face','iron','accent','glow','brass','dark','wood','moss','cloth','glass','sign'];k.styles.update({a:(c, .73,.04 if a not in ('iron','brass') else .47) for a,c in zip(names,ns[STYLE])}); fallback={'tile':'face','concrete':'body','floor':'wood' if STYLE=='beaver' else 'dark','metal':'brass','paint':'accent','light':'glow','debris':'wood','sick':'moss','wet':'glass','booth':'sign','amber':'glow'};emit=k.emit;k.emit=lambda n,e,m:emit(n,e,fallback.get(m,m))
B='concrete';F='floor';M='metal';G='light';A='paint';Y=-6.4;k.Y=Y
# Use exact authored source, rather than transformed/reversed packed model. Explicit Sculta mesh names preserved.
def lines(key,base):
 return [ln for p in (base/(key+'_batches.txt')).read_text().splitlines() for ln in Path(p).with_suffix('.sculta').read_text().splitlines()[1:] if ln.strip()]
def add(ln):
 k.seq.append(ln)
 if len(k.seq)>=48:k.flush()
pts=re.compile(r'\((-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)\)')
def points(ln):return [tuple(map(float,m.groups())) for m in pts.finditer(ln.split(' | mat(')[0])]
def clamp_x(ln,left,right):
 expr,mat=ln.split(' | mat(',1);return pts.sub(lambda m:'('+k.fmt(min(right,max(left,float(m[1]))))+','+m[2]+','+m[3]+')',expr)+' | mat('+mat
# Open the actual Direct entry portal x=4 +/-1.06, keep the art elsewhere unchanged.
k.begin('entry');entry='concourse' if STYLE=='neutral' else 'entry';modified=0
for ln in lines(entry,ORIG):
 name=ln.split(' =',1)[0];p=points(ln)
 if name.startswith(('hewn_log_wall_','brick_and_plaster_','milled_wainscot_','curved_pressure_skin_','ossuary_masonry_','concrete_substrate_','municipal_dado_','enameled_belt_')) and p and min(q[0] for q in p)>1.9 and max(q[0] for q in p)>4.95 and max(abs(q[1]+4) for q in p)<.44:
  ln=clamp_x(ln,2.14,2.88);modified+=1
 add(ln)
# Detailed jamb and actual lintel leave no seam at either side of shaft mouth.
k.along('structural_deck_direct_lintel',2.88,5.08,[(2.42,3.98),(2.62,4.04),(3.84,4.04)],B,.09)
k.rod('direct_mouth_trim',[(2.89,0,3.96),(2.89,2.42,3.96),(5.07,2.42,3.96),(5.07,0,3.96)],M,.045)
print('production entry clipped walls',modified,flush=True)
k.begin('platform');base=ORIG/'v6' if STYLE=='neutral' else ORIG
# Neutral original platform includes stock envelope at a different location in order, but same sentinel names.
original=lines('platform',base);start=next(i for i,l in enumerate(original) if l.startswith('vault_crown_'));end=max(i for i,l in enumerate(original) if l.startswith('bridge_return_arch_'));assert start<end
for i,ln in enumerate(original):
 if start<=i<=end:continue
 # Existing platform ceiling has no Direct shaft cutout; retain each original section outside opening.
 if ln.startswith('coffered_ceiling_') and (p:=points(ln)) and min(q[0] for q in p)<2.8 and max(q[0] for q in p)>5.2:
  add(clamp_x(ln,-50,2.80));add(clamp_x(ln.replace('coffered_ceiling_','coffered_ceiling_express_return_',1),5.20,50));continue
 add(ln)
k.finish();k.kit='platform_replacement';k.n=0;k.batches=[];k.seq=[]
# Original envelope transformed only where the actual station differs: double the side platform length and both mouths.
s=(R/'envelope.py').read_text();s=s.replace("along('vault_crown',-34,34,", "for xa,xb in [(-34,2.80),(5.20,34)]:along('vault_crown',xa,xb,")
s=s.replace('for x,sg in [(-14.35,1),(14.35,-1)]:','for x,sg in [(-28.0,1),(28.0,-1)]:')
a=s.index('  for z0,z1 in [(14.62,18.3)');b=s.index(' # Behind both running tracks',a)
s=s[:a]+'''  # Widen real entire platform wings to service the deployed three-car train. The two interline portals remain separate.
  for z0,z1 in [(14.62,26.23),(42.77,54.38)]:
   x0,x1=sorted((x,14.33 if x>0 else -14.33));front=z0 if z0<30 else z1;sign=1 if z0<30 else -1
   along('side_gallery_landing',x0,x1,[(Y-.08,z0),(Y-.013,z0+.05),(Y-.013,z1-.05),(Y-.08,z1)],'floor',.13)
   along('side_gallery_lid',x0,x1,[(Y+3.72,z0),(Y+3.96,z0+.20),(Y+3.96,z1-.20),(Y+3.72,z1)],'concrete',.12)
   cx=20.0 if x>0 else -20.0
   for a,b in ([(x0,cx-1.42),(cx+1.42,x1)] if z0<30 else [(x0,x1)]):
    wallpanel(a,b,Y,front,3.82,sign);cove(a,b,front,Y,3.93,sign)
   along('warning_nose_ext',x0,x1,[(Y+.022,(z1 if z0<30 else z0)-.26*sign),(Y+.04,(z1 if z0<30 else z0)-.12*sign),(Y-.16,z1 if z0<30 else z0)],'metal',.035)
   for q in range(13):
    xa=x0+q*(x1-x0)/13;xb=x0+(q+1)*(x1-x0)/13-.025
    along('walking_plank_ext',xa,xb,[(Y+.005,z0+.1),(Y+.008,z1-.20)],'floor',.025)
    if q%3==0:fluo((xa+xb)*.5,Y+3.68,(z0+z1)*.5,True,.45)
   across('side_gallery_return',z0,z1,[(x,Y-.08),(x,Y+4.0)],'tile',.11)
''' +s[b:];s=s.replace('for x,sg in [(-14.2,-1),(14.2,1)]:','for x,sg in [(-28.0,-1),(28.0,1)]:')
exec(compile(s,str(R/'envelope.py'),'exec'),k.__dict__);k.platformshell()
# Real center support and extended rail continuations, aligned with the original profile.
for cx in (29.32,39.68):
 for lo,hi in [(-47,-26),(26,47)]:
  for i in range(math.ceil(hi-lo)):
   x=lo+i;k.along('sleeper_ext',x-.09,x+.12,[(Y-.94,cx-1.14),(Y-.82,cx-1.05),(Y-.82,cx+1.05),(Y-.94,cx+1.14)],'iron',.09)
  for dz in (-.77,.77):k.along('rolled_rail_ext',lo,hi,[(Y-.82,cx+dz-.07),(Y-.80,cx+dz-.024),(Y-.70,cx+dz-.022),(Y-.665,cx+dz-.04),(Y-.655,cx+dz+.04),(Y-.70,cx+dz+.022),(Y-.79,cx+dz+.023),(Y-.82,cx+dz+.07)],'metal',.025)
k.finish();print('production platform shell replaced',end-start+1,'structural pieces only; preserved',len(original)-(end-start+1),'objects',flush=True)
