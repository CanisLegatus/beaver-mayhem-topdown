"""Avoid aliasing where approved face and approved torso have coincident skin.
Only the hidden technical overlap is offset, maximum 1.15mm; no body reshaping.
"""
from pathlib import Path
import numpy as np
from bind_zhuchka import glb_read,glb_write
def fields(g,b,a):
 pos=g['accessors'][a];view=g['bufferViews'][pos['bufferView']]
 return np.frombuffer(b,dtype='<f4',count=pos['count']*3,offset=view.get('byteOffset',0)+pos.get('byteOffset',0)).reshape(-1,3)
def smooth(a,b,x):
 q=np.clip((x-a)/(b-a),0,1);return q*q*(3-2*q)
for k in ['detail','mobile']:
 p=Path('out')/(k+'-game.glb');out=Path('out')/(k+'-sealed.glb');g,b=glb_read(p)
 a=g['meshes'][0]['primitives'][0]['attributes']
 v=fields(g,b,a['POSITION']);n=fields(g,b,a['NORMAL'])
 seam=v[:,0]+v[:,1]-.772349
 weight=smooth(-.087,-.078,seam)*smooth(.446,.464,v[:,1])
 v-=.00115*weight[:,None]*n
 g['accessors'][a['POSITION']]['min']=v.min(0).tolist();g['accessors'][a['POSITION']]['max']=v.max(0).tolist()
 print(k,'affected',int((weight>0).sum()),'of',len(v),'outside overlap identical')
 glb_write(out,g,b)
