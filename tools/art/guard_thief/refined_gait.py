"""Offline-only phase compiler for the flat-sibling BoneDry Raincoat skeleton.

+X travel, +Y up, +Z right; metres, glTF quaternion xyzw. No raw CMU files used
by this module. Exports actor-native translation/rotation/scale dictionaries.
"""
from functools import lru_cache
import json
from pathlib import Path
import math
import struct
import numpy as np
from scipy.spatial.transform import Rotation

HERE=Path(__file__).parent
GATE_PHASE=.56
STRIDE={"sneak_walk":.88,"carry_walk":.80}
DURATION={"sneak_walk":1.10,"carry_walk":1.19}
DUTY={"sneak_walk":.635,"carry_walk":.655}
PIN={"sack_cloth":np.array([.069,.826,.478])}
DEFAULT_GLTF="/tmp/bm-thief-v3/watch/yard-raincoat.glb"
FIXTURE_CURVES=HERE/"gait_curves.json"
def norm(v):return v/max(float(np.linalg.norm(v)),1e-10)
def ease(x):
    x=float(np.clip(x,0.,1.))
    return x*x*(3.-2.*x)
def quat_align(old,new):
    a=norm(old);b=norm(new); k=float(np.dot(a,b))
    if k<-.999999:
        return Rotation.from_quat(np.r_[norm(np.cross(a,np.eye(3)[np.argmin(np.abs(a))])),0.])
    return Rotation.from_quat(np.r_[np.cross(a,b),1.+k])
def gltf(path):
    b=Path(path).read_bytes();j=struct.unpack_from("<I",b,12)[0]
    return json.loads(b[20:20+j]),b[28+j:]
def attr(doc,buf,k):
    c=doc["accessors"][k];v=doc["bufferViews"][c["bufferView"]]
    tp=np.dtype({5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[c["componentType"]])
    d={"VEC3":3,"VEC4":4,"SCALAR":1}[c["type"]]
    return np.ndarray((c["count"],d),tp,buf,offset=v.get("byteOffset",0)+c.get("byteOffset",0),
        strides=(v.get("byteStride",tp.itemsize*d),tp.itemsize)).copy()
def solve(hip,foot,pole,l1,l2):
    delta=foot-hip; d=float(np.linalg.norm(delta)); e=delta/d
    x=(l1*l1-l2*l2+d*d)/(2.*d)
    side=norm(pole-e*np.dot(e,pole))
    return hip+e*x+side*math.sqrt(max(0.,l1*l1-x*x))
def Hermite(a,b,da,db,u):
    return (2*u**3-3*u*u+1)*a+(u**3-2*u*u+u)*da+(-2*u**3+3*u*u)*b+(u**3-u*u)*db

class Gait:
    def __init__(self, path=DEFAULT_GLTF, curves=FIXTURE_CURVES):
        d,b=gltf(path)
        nod={d["nodes"][i]["name"]:d["nodes"][i] for i in d["skins"][0]["joints"]}
        mesh=d["meshes"][0]["primitives"][0]["attributes"]
        p,j,w=(attr(d,b,mesh[k]) for k in ("POSITION","JOINTS_0","WEIGHTS_0"))
        self._init({k:v["translation"] for k,v in nod.items()},
                   {k:v.get("rotation",[0.,0.,0.,1.]) for k,v in nod.items()},p,j,w,curves)
    @classmethod
    def from_mesh(cls,orig,quaternions,positions,joints,weights,curves=FIXTURE_CURVES):
        """Use an artist's existing mesh arrays, without a GLB on disk."""
        result=cls.__new__(cls)
        result._init(orig,quaternions,positions,joints,weights,curves)
        return result
    def _init(self,orig,quaternions,positions,joints,weights,curves):
        self.orig={k:np.array(v,dtype=float) for k,v in orig.items()}
        self.rest={k:Rotation.from_quat(quaternions[k]) for k in self.orig}
        self.curves={}
        for m,c in json.loads(Path(curves).read_text()).items():
            self.curves[m]={k:np.array(c[k]) for k in ("pelvis","pelvis_o","upper_o")}
            self.curves[m].update({k+s:np.array(c[k][s]) for s in ("L","R") for k in ("arms","feet")})
        p,j,w=np.asarray(positions),np.asarray(joints),np.asarray(weights)
        self.sole={}
        for side in ("L","R"):
            k="foot_"+side
            index=list(self.orig).index(k)
            bound=p[((j==index)&(w>.999)).any(axis=1)]
            assert len(bound)>20
            low=bound[:,1]<bound[:,1].min()+.055
            self.sole[side]=bound[low]-self.orig[k]
    def _sample(self,mode,k,p):
        c=self.curves[mode][k]; n=len(c);t=(p%1.)*n;i=int(t)
        return c[i]+(c[(i+1)%n]-c[i])*(t-i)
    def _foot(self,p,side,mode):
        u=(p+(.5 if side=="R" else 0.))%1.
        gate_u=(GATE_PHASE+(.5 if side=="R" else 0.))%1.
        duty=DUTY[mode];stride=STRIDE[mode]
        # Both gait modes have precisely the same *two* planted footprints at the
        # shared pickup pose. They may use different stride elsewhere.
        gate_x= -.204 if side=="L" else .181
        lead=gate_x+stride*gate_u
        free=not (u<duty);h=0.
        f=self._sample(mode,"feet"+side,p)
        pitch_heel=.195 if mode=="carry_walk" else .220
        pitch_toe=-.360 if mode=="carry_walk" else -.415
        if not free:
            x=lead-stride*u
            pitch=pitch_heel*(1.-ease(u/.052))+pitch_toe*ease((u-.575)/(duty-.575))
            side_lift=0.
        else:
            t=(u-duty)/(1.-duty);window=math.sin(math.pi*t)
            slope=-stride*(1.-duty)
            x=Hermite(lead-stride*duty,lead,slope,slope,t)
            # Modest clip-derived swing correction with zero slope at contacts.
            x+=.014*window**2*float(np.clip(f[4]/.23,-1.,1.))
            clearance=(.081 if mode=="carry_walk" else .093)
            h=window**2*(1.-.19*(2.*t-1.))*(.60*clearance+.40*float(np.clip(f[0],.035,.13)))
            pitch=(1.-ease(t))*pitch_toe+ease(t)*pitch_heel
            pitch+=window**2*float(np.clip(.64*(f[1]+.52),-.19,.20))
            side_lift=.012*window**2*float(np.clip(f[3]/.12,-1.,1.))
        # One fixed splayed yaw per foot. Heel and toe roll about their selected
        # point from the actual boot geometry, not an imaginary ground plane.
        sign=1. if side=="R" else -1.
        yaw=Rotation.from_rotvec([0.,-sign*.065,0.])
        rot=yaw*Rotation.from_rotvec([0.,0.,pitch])
        bound=self.sole[side]; moved=rot.apply(bound)
        pivot=np.argmin(moved[:,1])
        diff=yaw.apply(bound[pivot])-moved[pivot]
        at=np.array([x+diff[0],h-moved[pivot,1],sign*.101+side_lift+diff[2]])
        return at,rot,free,float(h),u
    def pose(self,phase,mode):
        if mode not in STRIDE:raise ValueError("use the existing authored scramble/escape clips")
        p=float(phase)%1.;carry=mode=="carry_walk"
        orig=self.orig;rest=self.rest
        tr={k:v.copy() for k,v in orig.items()}; rr=dict(rest)
        bob,lateral=self._sample(mode,"pelvis",p)
        base=np.array([.017 if carry else .006,-(.048 if carry else .039)+.73*bob,
            (.013 if carry else .000)+.76*lateral])
        lower=self._sample(mode,"pelvis_o",p)
        upper=self._sample(mode,"upper_o",p)
        # Stabilize chest/head yaw around the observer's route, preserve real
        # counter-rotation and lateral drift, suppress extreme retarget offsets.
        lr=Rotation.from_euler("ZYX",[-.026 if carry else -.014,
            float(np.clip(.65*lower[1],-.105,.105)),float(np.clip(.58*lower[2],-.069,.069))])
        up=Rotation.from_euler("ZYX",[( -.044 if carry else -.026)+float(np.clip(.59*upper[0],-.05,.05)),
             float(np.clip(.63*upper[1],-.15,.15)),float(np.clip(.73*upper[2],-.10,.10))-(.038 if carry else 0.)])
        # Solve the exact two-link targets. If the clip is beyond the target
        # rig's slightly shorter reach, lower the pelvis, never drag a planted toe.
        feet={s:self._foot(p,s,mode) for s in ("L","R")}
        for side,(at,rot,free,h,u) in feet.items():
            th,sh,fo=("thigh_"+side,"shin_"+side,"foot_"+side)
            l1=float(np.linalg.norm(orig[sh]-orig[th]));l2=float(np.linalg.norm(orig[fo]-orig[sh]))
            off=lr.apply(orig[th]-orig["pelvis"])
            hip=orig["pelvis"]+base+off
            xz=np.linalg.norm((at-hip)[[0,2]])
            y=at[1]+math.sqrt(max(0,(l1+l2-.0140)**2-xz*xz))
            excess=float(hip[1]-y)
            # Smooth soft limit and leave knee slightly bent to avoid an IK
            # velocity spike when passing through a straight, singular limb.
            base[1]-=.5*(excess+math.sqrt(excess*excess+.008**2))
        O=orig["pelvis"]
        for k,r,w in [("pelvis",lr,0.),("spine",up,.20),("chest",up,.68),("head",up,.91),("bag_cloth",up,.32),
                      ("tail_1",lr,0.),("tail_2",lr,0.)]:
            rot=r
            if k=="head":
                rot=Rotation.from_euler("ZYX",[up.as_euler("ZYX")[0]*.37,up.as_euler("ZYX")[1]*.46,up.as_euler("ZYX")[2]*.45])
            tr[k]=O+base+Rotation.from_rotvec(w*up.as_rotvec()+(1.-w)*lr.as_rotvec()).apply(orig[k]-O)
            rr[k]=rot*rest[k]
        for side,(at,foot,free,h,u) in feet.items():
            th,sh,fo=("thigh_"+side,"shin_"+side,"foot_"+side);sign=1. if side=="R" else -1.
            hip=O+base+lr.apply(orig[th]-O)
            l1=np.linalg.norm(orig[sh]-orig[th]);l2=np.linalg.norm(orig[fo]-orig[sh])
            vote=self._sample(mode,"feet"+side,p)[2]
            knee=solve(hip,at,[1.,0.,.07*sign+float(np.clip(vote,-.18,.18))],l1,l2)
            tr.update({th:hip,sh:knee,fo:at})
            rr[th]=quat_align(orig[sh]-orig[th],knee-hip)*rest[th]
            rr[sh]=quat_align(orig[fo]-orig[sh],at-knee)*rest[sh]
            rr[fo]=foot*rest[fo]
            ua,fa="upper_arm_"+side,"forearm_"+side
            elbow0=orig[fa]-orig[ua]
            grip0=PIN["sack_cloth"]-orig["forearm_R"]
            if side=="L":grip0*=np.array([1.,1.,-1.])
            sample=self._sample(mode,"arms"+side,p)
            # Preserve sampled motion, then bias left/right poses for raincoat
            # clearance against the torso and fixed grip at the sack knot.
            up_arm=np.array([.78*sample[0],min(-.56,sample[1]),.60*sample[2]+sign*.24])
            low_arm=np.array([.88*sample[3]+.025,min(-.61,sample[4]),.62*sample[5]+sign*.16])
            if carry and side=="R":
                up_arm=.43*up_arm+.57*np.array([.015,-.916,.43])
                low_arm=.38*low_arm+.62*np.array([.17,-.923,.36])
            shoulder=tr["chest"]+up.apply(orig[ua]-orig["chest"])
            elbow=shoulder+np.linalg.norm(elbow0)*norm(up_arm)
            wrist=elbow+np.linalg.norm(grip0)*norm(low_arm)
            tr[ua]=shoulder;tr[fa]=elbow
            rr[ua]=quat_align(elbow0,elbow-shoulder)*rest[ua]
            rr[fa]=quat_align(grip0,wrist-elbow)*rest[fa]
            if side=="R":
                tr["sack_cloth"]=elbow+(rr[fa]*rest[fa].inv()).apply(grip0)
                lag=self._sample(mode,"armsR",p-.055)
                # Raise the sack's inner edge away from the long coat with a
                # 9.2-degree outward roll around the exact, stationary knot.
                # This is actor-local prop clearance, not a wrist displacement.
                clearance_roll=-.16 if carry else 0.
                rr["sack_cloth"]=Rotation.from_euler("ZYX",[float(np.clip(.25*lag[3],-.14,.14)),
                    float(np.clip(.75*upper[1],-.14,.14)),float(np.clip(.18*lag[5],-.065,.065))+clearance_roll])
        q={k:v.as_quat() for k,v in rr.items()}
        s={"sack_cloth":[1.,1.,1.] if carry else [.001,.001,.001]}
        return tr,q,s

@lru_cache(maxsize=1)
def _instance():return Gait()
def pose(phase,mode):return _instance().pose(phase,mode)
