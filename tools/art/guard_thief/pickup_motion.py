"""Non-cyclic authored reach/recover on the pinned BoneDry source rig."""
from math import *
import numpy as np
CONTACT=.48
TOTAL=1.2
GATE_PHASE=.56
GRIP=np.array([.455,.520,.255])
KNOT_BIND=np.array([.069,.826,.478])
# .418m bind-knot height precisely above the source sack's lower tail.
def norm(x):return x/max(1e-10,np.linalg.norm(x))
def ease(a,b,x):
    u=np.clip((x-a)/(b-a),0,1)
    return u*u*(3-2*u)
def quint(a,b,x):
    u=np.clip((x-a)/(b-a),0,1)
    return u*u*u*(10.+u*(6*u-15.))
def quat_axis_map(a,b):
    a=norm(a);b=norm(b);k=np.dot(a,b)
    if k<-.99999:
        axes=np.eye(3);axis=norm(np.cross(a,axes[np.argmin(np.abs(a))]))
        return np.array([*axis,0.])
    return norm(np.array([*np.cross(a,b),1.+k]))
def tween(a,b,t):
    v=np.dot(a,b);b=(-b if v<0 else b)
    if abs(v)>.9995:return norm(a+t*(b-a))
    w=acos(np.clip(abs(v),-1.,1.))
    return (a*sin((1.-t)*w)+b*sin(t*w))/sin(w)
def conjugate(a):return np.array([-a[0],-a[1],-a[2],a[3]])
def qrot(q,v):return v+2*np.cross(q[:3],np.cross(q[:3],v)+q[3]*np.array(v))
def solve(a,b,base_pole,l1,l2):
    ab=b-a;d=np.linalg.norm(ab);e=norm(ab)
    assert d<l1+l2-.001,f'limb stretched: {d} / {l1+l2}'
    f=(l1*l1-l2*l2+d*d)/(2*d)
    p=norm(base_pole-e*np.dot(e,base_pole))
    return a+e*f+sqrt(max(0,l1*l1-f*f))*p
def trunk_from_bonedry(d,bind,get):
    # Reuse the official BoneDry timing and chest breath; contact itself is
    # not a breathing cycle but the measured planted solve below.
    native=next(a for a in d.get("animations",[]) if a["name"]=="pickup")
    tracks={((d["nodes"][c["target"]["node"]]["name"],c["target"]["path"])):
        (np.array(get(d,bind,native["samplers"][c["sampler"]]["input"]))[:,0],
         np.array(get(d,bind,native["samplers"][c["sampler"]]["output"]))) for c in native["channels"]}
    times=next(iter(tracks.values()))[0]
    assert len(times)==61 and abs(float(times[-1])-TOTAL)<.00001
    key=min(range(len(times)),key=lambda i:abs(times[i]-CONTACT))
    assert abs(float(times[key])-CONTACT)<.000001
    breath=np.zeros_like(times)
    if ("chest","translation") in tracks:
        interval,xyz=tracks["chest","translation"]
        breath=np.clip(np.interp(times,interval,xyz[:,1]-xyz[0,1]),-.007,.007)
    return times,breath
def author_pickup(orig,rest,pose,rot,mul,rotate,sack_scale,t,breathe):
    tr0,q0,_=pose(GATE_PHASE,"sneak_walk")
    tr1,q1,_=pose(GATE_PHASE,"carry_walk")
    # Feet have the exact same support marks in both gait phases.
    fraction=ease(.66,TOTAL,t)
    tr={k:tr0[k]*(1.-fraction)+tr1[k]*fraction for k in tr0}
    q={k:tween(q0[k],q1[k],fraction) for k in q0}
    lower=quint(.014,.42,t)*(1.-quint(.52,1.08,t))
    lean=quint(.025,.39,t)*(1.-quint(.58,1.16,t))
    drive=ease(.15,.43,t)*(1.-ease(.52,1.12,t))
    load_up=ease(.48,.65,t)*(1.-ease(.74,1.15,t))
    hip=np.array([-.105*lower-.012*load_up,-.245*lower-.016*load_up+.004*breathe,.024*drive])
    C=tr["pelvis"].copy()
    old_chest=tr["chest"].copy()
    old_arm={s:tr["upper_arm_"+s].copy() for s in ["L","R"]}
    tr["pelvis"]+=hip
    q["pelvis"]=mul(rot(.28*lower),q["pelvis"])
    for k,i in (("spine",.74),("chest",1.),("head",1.08),("bag_cloth",.91)):
        bend=-.79*lean*i
        tr[k]=C+rotate(bend,tr[k]-C)+hip
        q[k]=mul(rot((-.60 if k=="head" else -.78)*lean*i),q[k])
    for s in ["L","R"]:
        th,sh,fo=("thigh_"+s,"shin_"+s,"foot_"+s)
        l1,l2=.42,.41
        delta=tr[fo]-tr[th]
        foot_at=tr[fo].copy()
        # Knees, not floor pivots, move. Orientation is locked throughout.
        pole=np.array([1.,0.,.04 if s=="R" else -.04])
        th0,sh0=tr[th].copy(),tr[sh].copy()
        tr[th]+=hip
        if lower+lean+load_up>1.e-6:
            # At clip entrance some inherited gait joints are near extension.
            if np.linalg.norm(foot_at-tr[th])>=l1+l2-.002:
                tr[th][1]-=max(0.,np.linalg.norm(foot_at-tr[th])-(l1+l2-.004))
            tr[sh]=solve(tr[th],foot_at,pole,l1,l2)
            q[th]=mul(quat_axis_map(sh0-th0,tr[sh]-tr[th]),q[th])
            q[sh]=mul(quat_axis_map(foot_at-sh0,foot_at-tr[sh]),q[sh])
        # Blend the shoulder socket on soft tissue, preserving clavicle evidence.
        ua,fa="upper_arm_"+s,"forearm_"+s
        elbow_before=tr[fa].copy()
        arm_before=old_arm[s]
        wrist_bind=KNOT_BIND-orig["forearm_R"]
        if s=="L":wrist_bind=wrist_bind*np.array([1.,1.,-1.])
        bone_len1=float(np.linalg.norm(orig[fa]-orig[ua]))
        bone_len2=float(np.linalg.norm(wrist_bind))
        old_reach=elbow_before+qrot(mul(q[fa],conjugate(rest[fa])),wrist_bind)
        tr[ua]=tr["chest"]+rotate(-.78*lean,arm_before-old_chest)
        if s=="R":
            if t<=CONTACT:
                into=quint(.065,CONTACT,t)
                reach=(1.-into)*old_reach+into*GRIP
                reach[1]+=.024*sin(pi*into)
            else:
                lift=quint(.512,1.13,t)
                # A shallow, natural lift arc off the kneel, not a snap at contact.
                reach=(1.-lift)*GRIP+lift*old_reach
                reach[0]+=.032*sin(pi*lift)
                # Let the locked knot clear the draping side panel on the lift.
                # This transient shoulder-side arc begins AFTER measured grip
                # and gently yields to the carrying clip's natural hand path.
                clear=quint(.54,.77,t)*(1.-quint(.96,TOTAL,t))
                reach[2]+=.018*sin(pi*lift)+.030*clear
            p=np.array([-.30,-.20,1.0])
        else:
            ease_left=quint(.038,.43,t)*(1.-quint(.60,1.18,t))
            brace=tr[sh]+np.array([.056,.145,-.113])
            reach=(1.-ease_left)*old_reach+ease_left*brace
            p=np.array([-.31,.11,-1.0])
        contact_r = s=="R" and abs(t-CONTACT)<1e-6
        # The right-hand contact cannot be clamped out of the verified location.
        reach_span=np.linalg.norm(reach-tr[ua])
        limit=bone_len1+bone_len2-.003
        if reach_span>limit:
            assert not contact_r,f'palm contact unreachable {reach_span:g}'
            reach=tr[ua]+norm(reach-tr[ua])*limit
        weight=quint(.015,.16,t)*(1.-quint(1.04,TOTAL,t))
        if weight>1.e-8:
            new_elbow=solve(tr[ua],reach,p,bone_len1,bone_len2)
            base_upper=orig[fa]-orig[ua]
            rot_upper=mul(quat_axis_map(base_upper,new_elbow-tr[ua]),rest[ua])
            rot_fore=mul(quat_axis_map(wrist_bind,reach-new_elbow),rest[fa])
            tr[fa]=(1.-weight)*elbow_before+weight*new_elbow
            q[ua]=tween(q[ua],rot_upper,weight)
            q[fa]=tween(q[fa],rot_fore,weight)
        if s=="R":
            wrist=tr[fa]+qrot(mul(q[fa],conjugate(rest[fa])),wrist_bind)
            sack_final=tween(np.array([0.,0.,0.,1.]),q1["sack_cloth"],quint(.52,.85,t))
            # Bag follows the fixed knot and rocks temporarily away from the
            # knee instead of penetrating the clothes on load-up.
            extra_roll=-.13*quint(.55,.78,t)*(1.-quint(.94,TOTAL,t))
            sack_final=mul(sack_final,np.array([sin(extra_roll*.5),0.,0.,cos(extra_roll*.5)]))
            q["sack_cloth"]=sack_final
            tr["sack_cloth"]=wrist
            scale_spread=1.-ease(.49,.88,t)
            # No scale discontinuity in a linear animated sampler. Visibility
            # is decided by the hard pickup contact in Godot after pose sample.
            scl=1.+(sack_scale-1.)*scale_spread
            if contact_r:
                assert np.linalg.norm(wrist-GRIP)<.00002
    return tr,q,{"sack_cloth":[scl]*3}
