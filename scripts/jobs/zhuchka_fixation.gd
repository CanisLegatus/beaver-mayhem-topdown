extends RefCounted
# Driver before the per-eye rotation. Do not separately clip eyes at wide lateral looks.
# If target is outside shared range, gently approach one attainable common fixation.
# The same original target is still available to the head/body behavior.
const LIMIT_SOFT:=31.
const LIMIT_HARD:=37.5
static func angle_between(origin:Vector3, optic:Vector3, aim:Vector3)->float:
 return rad_to_deg(optic.angle_to((aim-origin).normalized()))
static func safe_target(centers:Array[Vector3], axes:Array[Vector3], desired:Vector3)->Vector3:
 if centers.size()!=2 or axes.size()!=2 or not desired.is_finite():return desired
 var center:Vector3=(centers[0]+centers[1])*.5
 var forward:Vector3=(axes[0]+axes[1]).normalized()
 var delta:Vector3=desired-center
 if delta.length_squared()<1e-6:return desired
 var span:float=delta.length()
 var aim:Vector3=delta/span
 var deep:float=maxf(angle_between(centers[0],axes[0],desired),angle_between(centers[1],axes[1],desired))
 if deep<=LIMIT_SOFT:return desired
 var span_soft:=LIMIT_HARD-LIMIT_SOFT
 var permitted:=LIMIT_SOFT+span_soft*(1.-exp(-(deep-LIMIT_SOFT)/span_soft))
 var low:=0.;var high:=1.
 for _i in range(16):
  var t:float=(low+high)*.5
  var test:Vector3=center+forward.slerp(aim,t)*span
  var a:float=maxf(angle_between(centers[0],axes[0],test),angle_between(centers[1],axes[1],test))
  if a<=permitted:low=t
  else:high=t
 return center+forward.slerp(aim,low)*span
