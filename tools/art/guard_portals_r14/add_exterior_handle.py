#!/usr/bin/env python3
"""Mirror the original authored brass knob to the weather side of its door.
No regenerated shell, no approximation of the handle, no shader reflection.
The existing GLB buffers remain byte-identical; append reflected positions,
normals and correctly reversed triangle winding, sharing UVs and brass material.
"""
import copy,json,struct
from pathlib import Path
CENTER_Z=-4.427
def add_handle(target:Path):
 blob=target.read_bytes()
 n,typ=struct.unpack_from('<II',blob,12)
 assert typ==0x4e4f534a
 doc=json.loads(blob[20:20+n])
 if any(node.get('name')=='FrontDoorLeaf · Exterior brass' for node in doc['nodes']):
  print('Exterior knob already present');return
 offset=20+n
 bn,bt=struct.unpack_from('<II',blob,offset)
 assert bt==0x004e4942
 old=blob[offset+8:offset+8+bn]
 data=bytearray(old)
 interior=next(node for node in doc['nodes'] if node.get('name')=='FrontDoorLeaf · Old brass')
 mesh=doc['meshes'][interior['mesh']]
 new=copy.deepcopy(mesh);new['name']='front_door_knob exterior / Old brass'
 def read(idx):
  acc=doc['accessors'][idx];view=doc['bufferViews'][acc['bufferView']]
  assert view.get('byteStride') is None
  start=view.get('byteOffset',0)+acc.get('byteOffset',0)
  return acc,view,old[start:start+view['byteLength']]
 def append(idx,payload,minimum=None,maximum=None):
  acc,view,_=read(idx)
  while len(data)%4:data.append(0)
  v=copy.deepcopy(view);v['byteOffset']=len(data);v['byteLength']=len(payload)
  data.extend(payload)
  a=copy.deepcopy(acc);a['bufferView']=len(doc['bufferViews'])
  if minimum is not None:a.update(min=minimum,max=maximum)
  doc['bufferViews'].append(v);doc['accessors'].append(a)
  return len(doc['accessors'])-1
 for pr in new['primitives']:
  idx=pr['attributes']['POSITION'];a,_,raw=read(idx)
  verts=[(x,y,2*CENTER_Z-z) for x,y,z in struct.iter_unpack('<3f',raw)]
  pr['attributes']['POSITION']=append(idx,b''.join(struct.pack('<3f',*v) for v in verts),[min(v[d] for v in verts) for d in range(3)],[max(v[d] for v in verts) for d in range(3)])
  idx=pr['attributes']['NORMAL'];_,_,raw=read(idx)
  pr['attributes']['NORMAL']=append(idx,b''.join(struct.pack('<3f',x,y,-z) for x,y,z in struct.iter_unpack('<3f',raw)))
  idx=pr['indices'];a,_,raw=read(idx)
  assert a['componentType']==5123
  pr['indices']=append(idx,b''.join(struct.pack('<3H',a,c,b) for a,b,c in struct.iter_unpack('<3H',raw)))
  assert pr['material']==mesh['primitives'][0]['material']
 doc['meshes'].append(new)
 doc['nodes'].append({'mesh':len(doc['meshes'])-1,'name':'FrontDoorLeaf · Exterior brass'})
 scene=doc['scenes'][doc['scene']];scene['nodes'].append(len(doc['nodes'])-1)
 while len(data)%4:data.append(0)
 doc['buffers'][0]['byteLength']=len(data)
 j=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode();j+=b' '*((-len(j))%4)
 result=blob[:8]+struct.pack('<I',12+8+len(j)+8+len(data))+struct.pack('<II',len(j),typ)+j+struct.pack('<II',len(data),bt)+data
 tmp=target.with_suffix('.r15.staged');tmp.write_bytes(result);tmp.replace(target)
 assert bytes(data[:len(old)])==old
 print('Exterior knob',len(result),'original buffer preserved',len(old),'bytes')
if __name__=='__main__':add_handle(Path('assets/jobs/guard/keeper-shell-r11.glb'))
