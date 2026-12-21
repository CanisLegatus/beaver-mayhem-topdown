"""Re-anchor the existing named BoneDry motion skeleton to the unchanged G3 source."""
from pathlib import Path
import math,json,sys,re
from bind_zhuchka import glb_read,glb_write
w=Path(__file__).parent
doc=json.loads((w/'src/rig-landmarks.json').read_text())
source=doc['joints_blender_world_m']
ox,oy=.250,.026
shift=(.0382,.02385,-.038651) # literal move of existing expressive head joint anatomy (Blender axes)
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def po(v):return add(v,(ox,oy,0))
def vs(a):return "("+",".join(f"{x:.8f}" for x in a)+")"
def interp(a,b,t):return tuple(x*(1-t)+y*t for x,y in zip(a,b))
t=source['trunk'];c=source['tail'];geom={'origin':((0,0,0),(0,0,.12))}
geom['pelvis']=(po(t['pelvis']),po(t['lumbar']))
geom['lumbar']=(po(t['lumbar']),po(t['thorax']))
geom['thorax']=(po(t['thorax']),po(t['neck_base']))
geom['neck']=(po(t['neck_base']),po(t['head_pivot']))
geom['head']=(po(t['head_pivot']),(.376,.026,.572))
for side in ('L','R'):
 f=source['fore'+side];r=source['hind'+side]
 for j,bone,nxt in [
    ('scapula_','scapula','shoulder'),
    ('upper_fore_','shoulder','elbow'),
    ('lower_fore_','elbow','wrist')]:
  geom[j+side]=(po(f[bone]),po(f[nxt]))
 foot=po(f['toe_base']);foot_end=po(add(f['ground_contact_center'],(.030,0,.012)))
 geom['wrist_fore_'+side]=(po(f['wrist']),foot)
 geom['paw_fore_'+side]=(foot,foot_end)
 for j,bone,nxt in [('upper_hind_','hip','stifle'),('lower_hind_','stifle','hock'),('hock_hind_','hock','toe_base')]:
  geom[j+side]=(po(r[bone]),po(r[nxt]))
 geom['paw_hind_'+side]=(po(r['toe_base']),po(add(r['ground_contact_center'],(.027,0,.012))))
geom['tail_01']=(po(c['root']),po(c['section1']))
geom['tail_02']=(po(c['section1']),po(c['section2']))
geom['tail_03']=(po(c['section2']),po(c['tip']))
def change(line):
 m=re.search(r'bone\("([^"]+)"',line)
 if not m:return line
 name=m[1]
 a,b=[tuple(float(f) for f in p.split(',')) for p in re.findall(r'(?:head|tail)=\(([^)]+)\)',line)]
 a,b=geom.get(name,(add(a,shift),add(b,shift)))
 line=re.sub(r'head=\([^)]+\)', 'head='+vs(a),line)
 return re.sub(r'tail=\([^)]+\)','tail='+vs(b),line)
rig='\n'.join(change(line) for line in (w/'src/legacy-rig.bd').read_text().splitlines())+'\n'
rig=rig.replace('// Original Sculta coat geometry receives BoneDry geodesic voxel weights.','// Original G3 Blender mesh, with separate accepted face overlay.')
(w/'zhuchka.bd').write_text(rig)
for f in ('detail','mobile'):
 p=w/'out'/f'{f}.glb';d,raw=glb_read(p)
 node=next(i for i in d['nodes'] if 'mesh' in i)
 node['name']='hounds_coat';assert len(d['nodes'])==1
 glb_write(p,d,raw)
