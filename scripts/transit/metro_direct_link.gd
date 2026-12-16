extends RefCounted
## Express-terminal pedestrian shaft. The overview bridge is still open.
## Track-two fast walk has its own floor layer: passing over a carriage must
## neither board it nor register as a body in its doors.
const TOP:=3.84
const BOTTOM:=51.10
const FALL:=41.78
const X:=4.
const WALK_HALF:=.84
const DECK:=-6.4
const BELT:=2.20 # m/s, straight high-speed walkway, tapered at both mouths

static func in_x(x:float)->bool:return absf(x-X)<=WALK_HALF

static func enters(p:Vector2,q:Vector2)->bool:
 return in_x(p.x) and (q.y<=TOP and p.y>TOP or q.y>=BOTTOM and p.y<BOTTOM)

static func off(p:Vector2)->bool:return p.y<=TOP or p.y>=BOTTOM

static func elevation(z:float)->float:
 return lerpf(0.,DECK,clampf((z-FALL)/(BOTTOM-.50-FALL),0.,1.))

static func assistance(z:float)->float:
 return BELT*minf(smoothstep(TOP+.24,TOP+2.10,z),1.-smoothstep(BOTTOM-1.6,BOTTOM-.2,z))
