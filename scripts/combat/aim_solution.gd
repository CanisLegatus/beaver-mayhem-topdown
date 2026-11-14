extends RefCounted
const B=preload("res://scripts/balance.gd")
# Solve |relative + target_velocity*t| = projectile_speed*t; only past observations enter.
static func intercept_time(relative:Vector2,target_velocity:Vector2,speed:float)->float:
 var a=target_velocity.length_squared()-speed*speed;var b=2*relative.dot(target_velocity);var c=relative.length_squared()
 if c<.001:return 0.0
 if absf(a)<.001:return -c/b if b<-.001 else -1.0
 var discriminant=b*b-4*a*c
 if discriminant<0:return -1.0
 var t1=(-b-sqrt(discriminant))/(2*a);var t2=(-b+sqrt(discriminant))/(2*a)
 if t1<0:return t2 if t2>=0 else -1.0
 return minf(t1,t2) if t2>=0 else t1
static func observe(a,target,dt):
 var id=target.get_instance_id();var measured=target.get("velocity")
 if not measured is Vector2:measured=(target.position-a.observed_position)/maxf(.01,dt) if a.observed_id==id else Vector2.ZERO
 if a.observed_id!=id:a.observed_velocity=measured
 else:a.observed_velocity=a.observed_velocity.lerp(measured,clampf(dt/.15,0,1))
 a.observed_id=id;a.observed_position=target.position
static func plan(a,target,windup:float)->Dictionary:
 var kind={"beaver":"log","lumberjack":"axe","engineer":"blueprint","musk":"rocket"}.get(a.kind,"axe")
 var speed=B.ROCKET_SPEED if kind=="rocket" else B.SPEEDS[kind]
 var origin=a.position;var predicted=target.position+a.observed_velocity*windup
 var t=intercept_time(predicted-origin,a.observed_velocity,speed)
 if t>=0:predicted+=a.observed_velocity*minf(t,1.2)
 var delta=predicted-origin;var range_value=B.ENEMIES[a.kind].range
 var distance=clampf(delta.length(),45,range_value)
 var roll=a.tactics.rng.randf();var variant="aimed"
 if roll>.8:distance+=a.tactics.rng.randf_range(18,40);variant="long"
 elif roll>.6:distance-=a.tactics.rng.randf_range(18,40);variant="short"
 var direction=delta.normalized().rotated(a.tactics.rng.randf_range(-.025,.025))
 if direction==Vector2.ZERO:direction=a.aim
 distance=clampf(distance,35,range_value+40)
 return {"direction":direction,"distance":distance,"point":origin+direction*distance,"variant":variant,"kind":kind}
