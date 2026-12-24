extends RefCounted
## The classic log's camera sightline, muzzle flight and harmless after-impact
## response. Rooms supply collision geometry only; never flatten the camera ray.
static func sight(cam:Camera3D)->Vector3:
 return -cam.global_basis.z.normalized()

static func trace(space:PhysicsDirectSpaceState3D,eye:Vector3,dir:Vector3,distance:float,geometry:=Callable())->Dictionary:
 var end:=eye+dir*distance
 var solid:=space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,end,1))
 if not solid.is_empty():end=solid.position
 if geometry.is_valid():
  var last:=eye
  var steps:=maxi(1,ceili(eye.distance_to(end)/.15))
  for i in range(1,steps+1):
   var at:=eye.lerp(end,float(i)/steps)
   var n:Vector3=geometry.call(last,at)
   if n.length_squared()>.01:return {"end":last,"normal":n.normalized()}
   last=at
 return {"end":end,"normal":solid.get("normal",Vector3.ZERO)}

static func duration(a:Vector3,b:Vector3)->float:
 return clampf(a.distance_to(b)/38.,.07,.23)

static func position_at(a:Vector3,b:Vector3,t:float)->Vector3:
 return a.lerp(b,clampf(t,0.,1.))

static func rebound(incoming:Vector3,normal:Vector3,body:=false)->Vector3:
 if body:return Vector3(incoming.x,0.,incoming.z).normalized()*1.8+Vector3.UP*2.7
 if normal.length_squared()<.01:return incoming*2.6+Vector3.UP*.85
 return incoming.bounce(normal.normalized())*5.2+Vector3.UP*(2.9 if normal.y>.55 else 1.35)
