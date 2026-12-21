"""Rig-specific carry correction: preserve bone length and the rope weld."""
import numpy as np
from pickup_motion import KNOT_BIND,norm,solve,quat_axis_map
def clear_coat_while_carrying(tr,q,s,orig,quats,mul):
 upper,fore="upper_arm_R","forearm_R"
 upper_bind=orig[fore]-orig[upper]
 lower_bind=KNOT_BIND-orig[fore]
 l1,l2=np.linalg.norm(upper_bind),np.linalg.norm(lower_bind)
 # Weight stays in the same hand. Modest outward room for the coat avoids
 # making the loaded bag look implausibly tilted against gravity.
 goal=tr["sack_cloth"]+np.array([.015,-.002,.050])
 span=goal-tr[upper];normal=norm(span)
 if np.linalg.norm(span)>l1+l2-.003:goal=tr[upper]+normal*(l1+l2-.003)
 elbow_old=tr[fore]-tr[upper]
 pole=elbow_old-normal*np.dot(elbow_old,normal)
 if np.linalg.norm(pole)<1.e-7:pole=np.array([-.3,-.05,1.])
 elbow=solve(tr[upper],goal,pole,l1,l2)
 q[upper]=mul(quat_axis_map(upper_bind,elbow-tr[upper]),quats[upper])
 q[fore]=mul(quat_axis_map(lower_bind,goal-elbow),quats[fore])
 tr[fore]=elbow
 tr["sack_cloth"]=goal
 q["sack_cloth"]=mul(q["sack_cloth"],np.array([np.sin(-.05),0.,0.,np.cos(-.05)]))
 return tr,q,s
