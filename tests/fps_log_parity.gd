extends "res://tests/fps_fire_drag.gd"
## Runs via the real house/lift and public-station entries. Both use touch
## events, not direct callbacks. Inspect the flight that production created.
func burst(room:Control,label:String,metro:bool)->void:
 refresh();await settle()
 var cam:Camera3D=room.camera if metro else room.cam
 var baseline:Vector2=Vector2(room.yaw,room.pitch)
 for spec in [Vector2(-.45,-.58),Vector2(.5,.35)]:
  room.pitch=spec.y;room.yaw=baseline.x+spec.x
  await physics_frame;await physics_frame
  refresh()
  var eye:=cam.global_position;var dir:=-cam.global_basis.z.normalized()
  var press:=pt("primary")
  finger(press,true,FIRE)
  finger(press,false,FIRE)
  var end:Vector3
  if metro:
   var bridge=game.station_pursuit
   if bridge==null or bridge.bolts.is_empty():ck(false,"metro weapon emitted a log");return
   end=bridge.bolts.back().to
  else:end=room.log_end
  var actual:=end-eye
  ck(actual.length()>.12 and actual.normalized().dot(dir)>.995,label+" projectile follows camera including yaw & pitch "+str(spec)+" perpendicular error="+str(actual.cross(dir).length()))
  ck(signf(actual.y)==signf(dir.y) and absf(actual.y)>.10,label+" distinct vertical endpoint "+str(end))
  if metro and spec.y<0:
   var shot:Dictionary=game.station_pursuit.bolts.back()
   ck(Vector3(shot.normal).y>.7,"downward shot terminates at actual metro floor")
  await physics_frame
  await snap(label+("-floor" if spec.y<0 else "-high"))
  for i in 42:await physics_frame
 room.yaw=baseline.x;room.pitch=baseline.y
 await super.burst(room,label,metro)
