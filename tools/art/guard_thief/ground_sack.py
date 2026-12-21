"""Export the unchanged Sculta prop mesh as a no-skin ground drawable."""
import copy,json,struct
def export_ground_sack(path,pos,norm,uv,indices,set_verts,scale,knot,grip,proto,proto_bytes):
    bufs=[];acc=[];data=bytearray()
    def view(frame):
        data.extend(b'\0'*(-len(data)%4))
        bufs.append(dict(buffer=0,byteOffset=len(data),byteLength=len(frame)))
        data.extend(frame)
        return len(bufs)-1
    def a_put(vals,fmt,typ,extreme=False):
        vals=list(vals)
        acc.append(dict(bufferView=view(b''.join(struct.pack(fmt,*x) for x in vals)),componentType=5123 if fmt=='<H' else 5126,type=typ,count=len(vals)))
        if extreme:acc[-1].update(min=list(map(min,zip(*vals))),max=list(map(max,zip(*vals))))
        return len(acc)-1
    r={j:i for i,j in enumerate(set_verts)}
    xyz=[];normal=[];uv2=[]
    for j in set_verts:
        x,y,z=pos[j];nx,ny,nz=norm[j]
        xyz.append(((z-knot[2])*scale,(y-knot[1])*scale+grip[1],(knot[0]-x)*scale))
        normal.append((nz,ny,-nx));uv2.append(uv[j])
    inds=[]
    for i in range(0,len(indices),3):
        q=[indices[i+j][0] for j in range(3)]
        if all(j in r for j in q):inds.extend((r[j],) for j in q)
        else:assert not any(j in r for j in q)
    attrs=dict(POSITION=a_put(xyz,'<3f','VEC3',True),NORMAL=a_put(normal,'<3f','VEC3'),TEXCOORD_0=a_put(uv2,'<2f','VEC2'))
    idx=a_put(inds,'<H','SCALAR')
    images=copy.deepcopy(proto["images"])
    for im in images:
        v=proto["bufferViews"][im["bufferView"]];o=v["byteOffset"]
        im["bufferView"]=view(proto_bytes[o:o+v["byteLength"]])
    data.extend(b'\0'*(-len(data)%4))
    rig=dict(asset=dict(version="2.0"),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name="RaincoatKnotSack")],meshes=[dict(primitives=[dict(attributes=attrs,indices=idx,material=0)])],materials=copy.deepcopy(proto["materials"]),images=images,textures=proto["textures"],samplers=proto["samplers"],bufferViews=bufs,accessors=acc,buffers=[dict(byteLength=len(data))])
    j=json.dumps(rig,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    with open(path,'wb') as f:
        f.write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(data))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(data),b'BIN\0')+data)
    print("static matched sack",len(xyz),"verts",len(inds)//3,"tris no skin; bottom",min(v[1] for v in xyz),"grip",grip[1])
