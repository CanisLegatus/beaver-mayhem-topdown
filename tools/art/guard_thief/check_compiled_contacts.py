"""Dense actual compiled animated geometry: deliberate grip zone ignored."""
from pathlib import Path
import math,sys
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from refined_gait import gltf,attr,Gait
def edges(X,Y):
    H=[]
    for i,c in enumerate(np.transpose(X,(1,0,2))):
        d=X[:,(i+1)%3]-c; p,q,r=np.transpose(Y,(1,0,2))
        e=q-p;f=r-p;h=np.cross(d,f)
        det=(e*h).sum(axis=1)
        crit=np.abs(det)>1.e-9
        det=np.where(crit,det,1.)
        s=c-p;t=np.cross(s,e)
        u=(s*h).sum(axis=1)/det;v=(d*t).sum(axis=1)/det
        z=(f*t).sum(axis=1)/det
        yes=crit&(u>=0.)&(v>=0.)&(u+v<=1.)&(z>=0.)&(z<=1.)
        if np.any(yes): H.extend(c[yes]+d[yes]*z[yes,None])
    return H


def proof(asset):
 D,B=gltf(asset); A=D["meshes"][0]["primitives"][0]
 P,J,W=(attr(D,B,A["attributes"][k]) for k in ("POSITION","JOINTS_0","WEIGHTS_0"))
 F=attr(D,B,A["indices"]).reshape(-1,3)
 g=Gait(asset)
 keys=list(g.orig)
 j=keys.index("sack_cloth")
 is_sack=(J[F,0]==j).all(axis=1)
 acts={key:(J==k)&(W>0) for k,key in enumerate(keys)}
 results={}
 for mode,p0,p1,count in [("carry_walk",0.,1.19,241),("pickup",.48,1.20,181)]:
  a=next(x for x in D["animations"] if x["name"]==mode); m=[{}, {}, {}]; q=np.linspace(p0,p1,count)
  for c in a["channels"]:
   n=c["target"]["node"]; path=c["target"]["path"];target=D["nodes"][n]["name"]
   sp=a["samplers"][c["sampler"]]
   keys=attr(D,B,sp["input"])[:,0]; vals=attr(D,B,sp["output"])
   if path=="rotation":
    m[1][target]=Slerp(keys.astype(np.float64),Rotation.from_quat(vals))(q.clip(keys[0],keys[-1])).as_quat()
   else:
    jj=0 if path=="translation" else 2
    m[jj][target]=np.stack([np.interp(q,keys,vals[:,i]) for i in range(3)],axis=1)
  failures=[];max_r=0.
  for i,t in enumerate(q):
   at,rr,s=[{key:v[i] for key,v in x.items()} for x in m]; N=np.zeros_like(P)
   for n,jj in acts.items():
    v,ii=np.nonzero(jj)
    if not len(v): continue
    r=Rotation.from_quat(rr[n])*g.rest[n].inv()
    scale=np.array(s[n]) if n in s else np.ones(3)
    N[v]+=(r.apply((P[v]-g.orig[n])*scale)+at[n])*W[v,ii,None]
   S=N[F[is_sack]]; X=N[F[~is_sack]]
   Sa=S.min(axis=1); Sb=S.max(axis=1); Xa=X.min(axis=1); Xb=X.max(axis=1)
   nearby=((Xa<=Sb.max(axis=0))&(Xb>=Sa.min(axis=0))).all(axis=1)
   X=X[nearby]; Xa=Xa[nearby]; Xb=Xb[nearby]
   hits=((Sa[:,None,:]<=Xb)&(Sb[:,None,:]>=Xa)).all(axis=2)
   a,b=np.nonzero(hits)
   H=edges(S[a],X[b])+edges(X[b],S[a])
   radius=float(np.linalg.norm(np.array(H)-at["sack_cloth"],axis=1).max()) if H else 0.
   max_r=max(max_r,radius)
   if radius>.100:failures.append((float(t),radius))
  print(mode, "compiled sampled poses",count,"hits outside grip radius",len(failures),
        "max hit from knot mm",round(max_r*1000,3),
        "worst",max(failures,key=lambda v:v[1]) if failures else "none",flush=True)
  results[mode]=failures
 assert not any(results.values()),results
if __name__=="__main__":proof(sys.argv[1])
