extends SceneTree
# Original exhaustive corner check is the oracle; compare all mixed camera/portal
# orientations. Do not waive a single classification on a visibility boundary.
const Budget=preload("res://scripts/jobs/guard_render_budget.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var vp:=SubViewport.new();vp.own_world_3d=true;vp.size=Vector2i(1280,720);root.add_child(vp)
 var cam:=Camera3D.new();vp.add_child(cam);cam.make_current()
 var rng:=RandomNumberGenerator.new();rng.seed=248654
 var fail:=0
 for i in 2000:
  cam.position=Vector3(rng.randf_range(-2.58,2.58),rng.randf_range(.1,2.38),rng.randf_range(-4.28,-1.02))
  cam.rotation=Vector3(rng.randf_range(-1.5,1.5),rng.randf_range(-PI,PI),0)
  cam.fov=rng.randf_range(45,115);cam.force_update_transform()
  if reference(cam)!=Budget.sky_could_be_visible(cam):fail+=1
 print("R24 sky portal equivalence ",2000-fail,"/2000")
 vp.queue_free();quit(int(fail>0))
static func reference(camera:Camera3D)->bool:
 if not is_instance_valid(camera) or camera.projection!=Camera3D.PROJECTION_PERSPECTIVE:return true
 var eye:=camera.global_position
 if absf(eye.x)>2.58 or eye.y<.10 or eye.y>2.38 or eye.z< -4.28 or eye.z> -1.02:return true
 # Test all potential openings even if a leaf is currently closed. Opening
 # a door or looking toward it must never trigger a stale full-atlas refresh.
 var planes:=camera.get_frustum()
 var inside:=eye-camera.global_basis.z*(camera.near+(camera.far-camera.near)*.5)
 for portal:Array in [[-2.46,-1.54,.02,2.13,-4.40],[-.92,.92,1.10,1.94,-4.40],[-.48,.48,.02,1.99,-.94]]:
  var corners:Array[Vector3]=[]
  for x:float in [portal[0],portal[1]]:
   for y:float in [portal[2],portal[3]]:
    for z:float in [portal[4]-.11,portal[4]+.11]:corners.append(Vector3(x,y,z))
  var rejected:=false
  for plane:Plane in planes:
   var side:=1. if plane.distance_to(inside)>=0. else -1.
   var outside:=true
   for corner:Vector3 in corners:
    if side*plane.distance_to(corner)>=-.025:outside=false;break
   if outside:rejected=true;break
  if not rejected:return true
 return false
