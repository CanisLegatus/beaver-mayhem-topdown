import json,struct,sys,hashlib
from pathlib import Path
src,dst=map(Path,sys.argv[1:]);data=src.read_bytes(); magic,version,tot,n,kind=struct.unpack_from('<4sIIII',data);assert magic==b'glTF' and version==2 and tot==len(data) and kind==0x4e4f534a
j=json.loads(data[20:20+n]);hi=j['meshes'][next(x['mesh'] for x in j['nodes'] if x['name']=='QHead')]['primitives'][0];lo=j['meshes'][next(x['mesh'] for x in j['nodes'] if x['name']=='QHeadLow')]['primitives'][0];
assert hi['material']==lo['material']==0 and hi['attributes']==lo['attributes'] and hi['targets']==lo['targets']
assert j['accessors'][hi['indices']]['count']==37324*3 and j['accessors'][lo['indices']]['count']==22212*3
before=lo['indices'];lo['indices']=hi['indices'];j['accessors'][before] # original bad accessor remains unreferenced to preserve all indices and byte buffers
# All binary data unchanged; replace only JSON accessors reference.
b=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();b+=b' '*((-len(b))%4);tail=data[20+n:];out=struct.pack('<4sIIII',magic,version,len(b)+20+len(tail),len(b),kind)+b+tail;dst.write_bytes(out)
print('old accessor',before,'restored',lo['indices'],'bytes',len(data),'->',len(out),'sha256',hashlib.sha256(out).hexdigest());assert out[20+len(b):]==tail
