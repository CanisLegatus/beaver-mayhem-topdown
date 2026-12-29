"""Append an inset timber sheathing core to existing hand-authored cabin.
No source vertices, UV, textures, materials, existing indices or portal leaves
are rewritten. Real joints remain at both visible faces, closed by the dark
timber already used in the authored shell. Dimensions derive from source mesh.
"""
import json,struct,hashlib,numpy as np
from pathlib import Path
src=Path('shell.glb').read_bytes()
assert hashlib.sha256(src).hexdigest()=='d32fa416590a9b4d4da72e0cf26c18fceecdc52d7c7ce8d29f4249cda23b50c9', 'unexpected input asset'
jlen=struct.unpack_from('<I',src,12)[0]
g=json.loads(src[20:20+jlen])
b=bytearray(src[28+jlen:])
assert len(b)==g['buffers'][0]['byteLength']
# Inset at least 22 mm from both original siding faces; 40 mm core thickness.
# Walls join at actual solid corners and maintain the original three openings.
panels=[
 # front: left of door, door header, between door/window, under/over window, right
 ((-2.716,.018,-4.466),(-2.39,2.45,-4.426)),
 ((-2.39,2.06,-4.466),(-1.61,2.45,-4.426)),
 ((-1.61,.018,-4.466),(-.825,2.45,-4.426)),
 ((-.825,.018,-4.466),(.825,1.2,-4.426)),
 ((-.825,1.84,-4.466),(.825,2.45,-4.426)),
 ((.825,.018,-4.466),(2.716,2.45,-4.426)),
 # rear door cutout; no sill at the walking threshold
 ((-2.716,.018,-.914),(-.379,2.45,-.874)),
 ((-.379,1.90,-.914),(.379,2.45,-.874)),
 ((.379,.018,-.914),(2.716,2.45,-.874)),
 # side cores join both front/rear faces without an open diagonal
 ((-2.716,.018,-4.466),(-2.676,2.45,-.874)),
 ((2.676,.018,-4.466),(2.716,2.45,-.874)),
]
pos=[];norm=[];uv=[];indices=[]
def box(lo,hi):
 for axis in range(3):
  u=(axis+1)%3;v=(axis+2)%3
  for sign in (-1,1):
   points=[]
   for a,c in [(0,0),(1,0),(1,1),(0,1)]:
    p=list(lo);p[axis]=hi[axis] if sign>0 else lo[axis];p[u]=hi[u] if a else lo[u];p[v]=hi[v] if c else lo[v];points.append(p)
   start=len(pos)
   pos.extend(points)
   n=[0,0,0];n[axis]=sign;norm.extend([n]*4)
   # Existing wood grain oriented along horizontal length; metric texture scale.
   horizontal=2 if axis==0 else 0
   uv.extend([(p[horizontal]*.5,p[1]*.5 if axis!=1 else p[2]*.5) for p in points])
   order=[0,1,2,0,2,3] if sign>0 else [0,2,1,0,3,2]
   indices.extend([start+i for i in order])
for lo,hi in panels:box(lo,hi)
def accessor(arr,typ,component,target):
 arr=np.asarray(arr,dtype='<u2' if component==5123 else '<f4')
 while len(b)%4:b.append(0)
 view=len(g['bufferViews']);offset=len(b);b.extend(arr.tobytes())
 g['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':arr.nbytes,'target':target})
 a={'bufferView':view,'componentType':component,'count':len(arr),'type':typ}
 if typ=='VEC3' and len(g['accessors'])==0:pass
 if typ=='VEC3' and target==34962:
  a.update(min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist())
 g['accessors'].append(a);return len(g['accessors'])-1
p=accessor(pos,'VEC3',5126,34962);n=accessor(norm,'VEC3',5126,34962);t=accessor(uv,'VEC2',5126,34962);i=accessor(indices,'SCALAR',5123,34963)
material=next(i for i,m in enumerate(g['materials']) if m['name']=='Dark old wood')
mesh=len(g['meshes']);g['meshes'].append({'name':'GuardTimberCore','primitives':[{'attributes':{'POSITION':p,'NORMAL':n,'TEXCOORD_0':t},'indices':i,'material':material}]})
node=len(g['nodes']);g['nodes'].append({'mesh':mesh,'name':'GuardTimberCore'});g['scenes'][g.get('scene',0)]['nodes'].append(node)
while len(b)%4:b.append(0)
g['buffers'][0]['byteLength']=len(b)
j=json.dumps(g,separators=(',',':'),ensure_ascii=False).encode()
j+=b' '*((-len(j))%4)
out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(b))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(b),b'BIN\0')+b
assert hashlib.sha256(out).hexdigest()=='ffeffa375974bac7fa65ffd1c8cda7061cb38d25f59ca86519fb10f8c3182023', 'unexpected output asset'
Path('keeper-shell-r11.glb').write_bytes(out)
print(len(panels),'closed timber panels',len(indices)//3,'triangles',len(out)-len(src),'added bytes')
