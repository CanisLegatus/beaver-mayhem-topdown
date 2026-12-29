"""Compensate Godot GL compatibility's direct vertex pigment sampling.
Input source GLBs are standard linear glTF art; retain both source versions.
Only coat COLOR_0 floats are adjusted, preserving binary layout/skin/UVs.
"""
import json,struct,pathlib,sys
def fix(source,dest):
 d=bytearray(pathlib.Path(source).read_bytes())
 size,typ=struct.unpack_from('<II',d,12)
 assert typ==0x4e4f534a
 j=json.loads(d[20:20+size]);offset=20+size+8
 coat=next(p for p in j['meshes'][0]['primitives'] if j['materials'][p['material']]['name'].startswith('Coat'))
 a=j['accessors'][coat['attributes']['COLOR_0']];b=j['bufferViews'][a['bufferView']]
 assert a['componentType']==5126 and a['type']=='VEC3'
 start=offset+b.get('byteOffset',0)+a.get('byteOffset',0)
 stride=b.get('byteStride',12)
 mins=[1.,1.,1.];maxs=[0.,0.,0.]
 for v in range(a['count']):
  p=start+stride*v
  rgb=struct.unpack_from('<3f',d,p)
  rgb=tuple(12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055 for c in rgb)
  struct.pack_into('<3f',d,p,*rgb)
  mins=[min(x,y) for x,y in zip(mins,rgb)];maxs=[max(x,y) for x,y in zip(maxs,rgb)]
 pathlib.Path(dest).write_bytes(d)
 print(dest,a['count'],'coat pigments',mins,maxs)
if __name__=='__main__':fix(sys.argv[1],sys.argv[2])
