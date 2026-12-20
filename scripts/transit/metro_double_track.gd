extends RefCounted
## Station-space ground plan. Keep all door, aisle and rider coordinates
## canonical: the reverse consist and its deck are a rigid reflection.
const NEAR_Z:=29.32
const FAR_Z:=39.68
const MIRROR:=NEAR_Z+FAR_Z
const DECK_Y:=-6.4
const BRIDGE_X:=13.12
const RAMP_START:=7.0
const BRIDGE_LIFT:=4.18
const LANDING:=23.38
const HALF_WALK:=1.03
const PLATFORM_END:=26.18

static func rail(direction:int)->int:return 0 if direction>0 else 1
static func sign_of(side:int)->float:return 1. if side==0 else -1.
static func z(side:int)->float:return NEAR_Z if side==0 else FAR_Z
static func heading(side:int)->float:return 0. if side==0 else PI

static func canonical(p:Vector2,side:int)->Vector2:
 return p if side==0 else Vector2(-p.x,MIRROR-p.y)

static func surface(p:Vector2,side:int)->Vector2:
 return canonical(p,side)

static func side_at(p:Vector2)->int:return int(p.y>(NEAR_Z+FAR_Z)*.5)
static func passage(p:Vector2)->bool:
 return absf(p.x-BRIDGE_X)<=HALF_WALK and p.y>=LANDING-HALF_WALK and p.y<=MIRROR-LANDING+HALF_WALK

static func floor_at(p:Vector2)->float:
 var near:=absf(p.y-LANDING)<=HALF_WALK
 var far:=absf(p.y-(MIRROR-LANDING))<=HALF_WALK
 if (near or far) and p.x<=BRIDGE_X+HALF_WALK:return DECK_Y+BRIDGE_LIFT*clampf((p.x-RAMP_START)/(BRIDGE_X-HALF_WALK-RAMP_START),0.,1.)
 if passage(p):return DECK_Y+BRIDGE_LIFT
 return lerpf(0.,DECK_Y,clampf((p.y-4.)/12.,0.,1.))

static func gap(p:Vector2,side:int)->bool:
 if passage(p):return false
 var q:=canonical(p,side)
 return absf(q.x)<24.7 and q.y>PLATFORM_END and q.y<27.50 and side_at(p)==side

static func platform_area(p:Vector2,side:int)->bool:
 var q:=canonical(p,side)
 return absf(q.x)<14.25 and q.y>=16.18 and q.y<=PLATFORM_END and side_at(p)==side

static func booth(p:Vector2)->bool:return p.y> -4.5 and p.y<2.19

static func bridge_plan_blocked(centre:Vector3,extent:Vector3)->bool:
 var box:=Rect2(Vector2(centre.x,centre.z)-Vector2(extent.x,extent.z)*.5,Vector2(extent.x,extent.z))
 var r:=HALF_WALK+.22
 var span:=BRIDGE_X+r-RAMP_START
 for z:float in [LANDING,MIRROR-LANDING]:
  if box.intersects(Rect2(RAMP_START,z-r,span,2.*r)):return true
 return box.intersects(Rect2(BRIDGE_X-r,LANDING,2.*r,MIRROR-2.*LANDING))
