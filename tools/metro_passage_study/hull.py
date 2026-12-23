"""Preserve opaque enclosing / walk surfaces and clearance EXACTLY. Hullyeah conditions only ornament."""
import json,struct,subprocess,re,os
from pathlib import Path
MOBILE=os.environ.get('METRO_LOD','master')
HULL=os.environ.get('HULLYEAH','hullyeah')
PROTECT=('fixture_lathing_','spx_flight_tread','spx_flight_nosing','cast_bore_rib','cast_transverse_rib','rib_binding','continuous_inner_vault','stone_bed','moulded_skirting','drain_welt','continuous_handrail','hewn_tread','bent_step_nose','inlaid_paver','inlaid_route_thread','service_terminal_wall')
def unpack(b):
 n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
def parts(j):
 return sum(j['accessors'][p['indices']]['count']//3 for nd in j['nodes'] for p in j['meshes'][nd['mesh']]['primitives'])
def encode(j,b):
 s=json.dumps(j,separators=(',',':')).encode();s+=b' '*(-len(s)%4);b+=b'\0'*(-len(b)%4);return struct.pack('<4sIIII',b'glTF',2,28+len(s)+len(b),len(s),0x4e4f534a)+s+struct.pack('<II',len(b),0x004e4942)+b
def inputs(path):
 b=path.read_bytes();j,data=unpack(b);mats={m['name']:m for m in j['materials']}
 assert all(n['extras']['sculta']['watertight'] and not n['extras']['sculta']['non_manifold_edges'] for n in j['nodes'])
 if MOBILE=='master':yield j,data,mats;return
 fixed=[n for n in j['nodes'] if n['name'].startswith(PROTECT)]
 orn=[n for n in j['nodes'] if not n['name'].startswith(PROTECT)]
 if fixed:yield dict(j,nodes=fixed),data,mats
 if not orn:return
 p=path.parent/('hull_'+MOBILE);p.mkdir(exist_ok=True)
 orig=p/(path.stem+'.input.glb');out=p/(path.stem+'.glb')
 jo=dict(j,nodes=orn,scenes=[{'nodes':list(range(len(orn)))}])
 orig.write_bytes(encode(jo,data));ratio=.28 if MOBILE=='near' else .095
 budget=max(90,round(parts(jo)*ratio))
 cp=subprocess.run([HULL,'eval','--strict','--load',str(orig),'--out',str(out)],input=f'| weld(eps=0.00005, preserve_parts=true) | decimate(tris={budget})\n',text=True,capture_output=True)
 if cp.returncode:raise RuntimeError(cp.stdout+cp.stderr)
 j2,b2=unpack(out.read_bytes());assert len(j2['nodes'])>0
 yield j2,b2,mats
