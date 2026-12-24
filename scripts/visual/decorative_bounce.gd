extends RefCounted
## Purely cosmetic, bounded motion; does not drive damage or trigger combat.
var position:=Vector3.ZERO
var velocity:=Vector3.ZERO
var normal:=Vector3.ZERO
var bounces:=0
var ttl:=0.

func kick(at:Vector3,speed:Vector3)->void:
 position=at;velocity=speed;normal=Vector3.ZERO;bounces=0;ttl=1.15

func step(space:PhysicsDirectSpaceState3D,dt:float,mask:int=1,geometry:=Callable())->bool:
 ttl-=dt
 if ttl<=0.:return false
 if bounces>=3:return true
 velocity.y-=19.*dt
 var next:=position+velocity*dt
 var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(position,next,mask))
 if hit.is_empty() and geometry.is_valid():
  var n:Vector3=geometry.call(position,next)
  if n.length_squared()>.01:hit={"position":position,"normal":n.normalized()}
 if hit.is_empty():position=next
 else:
  normal=hit.normal;position=hit.position+normal*.085
  velocity=velocity.bounce(normal)*.52
  if normal.y>.65:velocity.y=maxf(.42,velocity.y)
  bounces+=1
  if bounces==3:ttl=minf(ttl,.16)
 return true
