extends RefCounted
## Dimensionless single-track geometry (rear axle convention).
## See docs/vehicle-handling.md. No rigid bodies, random drift or virtual wheels.
const PARK_STEER:=.73 # ~42°, 12.9 m outside-front turning circle on the pickup
const LAT_ACCEL:=215. # Approx. 1.0 g on this pickup's visual scale. Arcade tune.
const PARK_WHEEL_IN:=4.60
const PARK_WHEEL_OUT:=5.80
const HIGH_WHEEL_IN:=3.10
const HIGH_WHEEL_OUT:=6.40
const RESTITUTION:=.11

# Calibrated game-feel, not a physical tire model. At parking speeds
# retain the original geometry; speed adds bounded arcade cornering.
static func arcade_grip(v:float)->float:
 return lerpf(LAT_ACCEL,600.,smoothstep(145.,415.,absf(v)))

# Extra yaw authority under a deliberately engaged slide, never at rest.
static func steer_limit(v:float,length:float,slide:float=0.)->float:
 var k0:=tan(PARK_STEER)/maxf(1.,length)
 var demand:=v*v*k0/(arcade_grip(v)*(1.+.42*slide))
 # Smooth minimum of parking curvature and a_lat/v². Full parking lock is
 # retained at walking speed, long sweep instead of a snap at motorway speed.
 return atan(length*k0/pow(1.+demand*demand*demand*demand,.25))

static func steer_rate(v:float,current:float,target:float)->float:
 # Countersteer crosses centre promptly in a parking manoeuvre. At high speed
 # the same left/right tap has a gentler onset, even though its lock is tiny.
 var return_to_center:=absf(target)<absf(current) or current*target<0.
 var speed_weight:=smoothstep(105.,430.,absf(v))
 if return_to_center:return lerpf(PARK_WHEEL_OUT,HIGH_WHEEL_OUT,speed_weight)
 return lerpf(PARK_WHEEL_IN,HIGH_WHEEL_IN,speed_weight)

static func center_step(yaw:float,yaw_step:float,distance:float,rear_offset:float)->Vector2:
 var half_step:=yaw_step*.5
 var sinc:=1.-half_step*half_step/6. if absf(half_step)<.001 else sin(half_step)/half_step
 return Vector2.from_angle(yaw+half_step)*(distance*sinc)+(Vector2.from_angle(yaw+yaw_step)-Vector2.from_angle(yaw))*rear_offset

static func relative_mass(dims:Vector2)->float:
 # Arcade relative classes only: larger hulls resist pushes; no real kg claim.
 return clampf(dims.x*dims.y/(56.*124.),.55,1.9)

static func contact_delta(relative_normal:float,ours:float,theirs:float)->Vector2:
 # Positive closing speed = overlap approaching, not merely touching.
 var j:=maxf(0.,relative_normal)*(1.+RESTITUTION)/(1./ours+1./theirs)
 return Vector2(j/ours,j/theirs)

# Minimum translation to separate oriented 2D silhouettes. Rotation parameters
# point along each vehicle's length; dimensions are (width, length).
static func hull_contact(a:Vector2,ah:float,asize:Vector2,b:Vector2,bh:float,bsize:Vector2)->Vector2:
 var af:=Vector2.from_angle(ah); var ar:=af.orthogonal()
 var bf:=Vector2.from_angle(bh); var br:=bf.orthogonal()
 var depth:=INF;var normal:=Vector2.ZERO;var offset:=a-b
 for axis:Vector2 in [af,ar,bf,br]:
  var ra:=.5*(asize.y*absf(af.dot(axis))+asize.x*absf(ar.dot(axis)))
  var rb:=.5*(bsize.y*absf(bf.dot(axis))+bsize.x*absf(br.dot(axis)))
  var d:=offset.dot(axis);var overlap:=ra+rb-absf(d)
  if overlap<=0.:return Vector2.ZERO
  if overlap<depth:
   depth=overlap;normal=axis if d>=0. else -axis
 return normal*depth
