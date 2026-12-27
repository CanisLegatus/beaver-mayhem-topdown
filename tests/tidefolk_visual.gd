extends SceneTree
const Actor=preload("res://scripts/jobs/port_hub/tidefolk.gd")
var out:=""
var actors:Array[Node3D]=[]
var person_space:Node3D
var cam:Camera3D
var score:=0
func _initialize()->void:_test.call_deferred()
func _lamp(pos:Vector3,c:Color,power:float)->void:
 var l:=OmniLight3D.new();person_space.add_child(l);l.position=pos;l.light_color=c;l.light_energy=power;l.omni_range=10.0
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):out=a.trim_prefix("capture=")
 person_space=Node3D.new();root.add_child(person_space)
 var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color("#162426")
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color("#b9cec9");world.environment.ambient_light_energy=.55;person_space.add_child(world)
 _lamp(Vector3(-2,3.8,3),Color("#e2b696"),1.45)
 _lamp(Vector3(2,1.8,2.7),Color("#87cfc0"),1.41)
 _lamp(Vector3(0,3,-2.0),Color("#8fe3a0"),1.90)
 cam=Camera3D.new();person_space.add_child(cam);cam.position=Vector3(0,1.13,3.46);cam.look_at(Vector3(0,.91,0));cam.current=true;cam.fov=52.
 for i in 3:
  var a=Actor.new();person_space.add_child(a);actors.append(a)
  a.position.x=float(i-1)*1.12;a.equip([i]);a.pose(float(i)*.78)
  if a.joints.size()==14:score+=1
 var before:Vector3=actors[1].joints.FootL.bone.position
 actors[1].style_walk(.67,.52)
 if before.distance_to(actors[1].joints.FootL.bone.position)>.025:score+=1
 actors[1].pose(.78)
 print("TIDEFOLK_RIG ",score,"/4")
 if DisplayServer.get_name()!="headless" and not out.is_empty():
  for i in 5:await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(out.path_join("tidefolk-r4-lineup.jpg"),.95)
  cam.position=Vector3(-1.09,1.58,1.10);cam.look_at(Vector3(-1.14,1.47,0));cam.fov=43.
  for i in 3:await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_jpg(out.path_join("tidefolk-r4-keeper.jpg"),.95)
 quit(int(score!=4))
