extends SceneTree
const Game=preload("res://scripts/game.gd")
const C=preload("res://scripts/jobs/fashion/contest.gd")
var lab
var folder=""
var total=0
var bad=0
func _initialize()->void:_test.call_deferred()
func check(ok:bool,what:String)->void:
 total+=1
 if not ok:bad+=1;printerr("FAIL ",what)
func take(name:String)->void:
 await process_frame;await process_frame
 if folder!="" and DisplayServer.get_name()!="headless":
  root.get_texture().get_image().save_png(folder+"/"+name+".png")
  print("FRAME ",name," DRAWS ",lab.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)," TRI ",lab.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
func press(b:Button)->void:
 b.pressed.emit();await process_frame
func wait(s:float)->void:
 var frames=ceili(s*Engine.physics_ticks_per_second)
 for i in frames:await physics_frame
func tap(at:Vector2,id:int,down:bool)->void:
 var ev=InputEventScreenTouch.new()
 ev.position=at;ev.index=id;ev.pressed=down
 root.push_input(ev,true);await process_frame
func drag(at:Vector2,d:Vector2,id:int)->void:
 var ev=InputEventScreenDrag.new();ev.position=at;ev.relative=d;ev.index=id
 root.push_input(ev,true);await process_frame
func walk(target:Vector3,s:=4.)->bool:
 var origin:=Vector2(83.,451.)
 await tap(origin,5,true)
 var time=lab.elapsed
 while Vector2(target.x-lab.body.position.x,target.z-lab.body.position.z).length()>.16 and lab.elapsed-time<s and lab.logic.state=="prep":
  var b=Basis(Vector3.UP,lab.yaw)
  var v:Vector3=target-lab.body.position
  var offset=Vector2(v.dot(b.x),v.dot(b.z))
  var goal=offset.normalized()*clampf(offset.length()*2.6,.33,1.)*55.
  await drag(origin+goal,goal,5)
  await physics_frame
 await tap(origin,5,false);await wait(.12)
 return Vector2(target.x-lab.body.position.x,target.z-lab.body.position.z).length()<.22 or lab.logic.state!="prep"
func look(target:Vector3)->void:
 var n:Vector3=(target-lab.camera.position).normalized()
 var new_yaw=atan2(-n.x,-n.z);var new_pitch=asin(n.y)
 var dv=Vector2(-wrapf(new_yaw-lab.yaw,-PI,PI),lab.pitch-new_pitch)/.005
 var o=Vector2(534,299)
 await tap(o,6,true)
 for i in 12:await drag(o+dv*float(i+1)/12.,dv/12.,6)
 await tap(o+dv,6,false)
func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):folder=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 var g=Game.new();root.add_child(g);await process_frame
 await press(g.view.panel.get_node("FrontMenu").actions.Districts)
 if g.view.panel.has_node("OpenTestJobs"):await press(g.view.panel.get_node("OpenTestJobs"))
 await press(g.view.panel.get_node("JobTest_fashion"))
 lab=g.view.guard_lab
 while not lab.ready_play:await process_frame
 print("FASHION_MOVIE_START ",Engine.get_process_frames())
 await take("01-grimerka")
 check(await walk(Vector3(-2.01,0,2.50)),"touch walks to wardrobe")
 await look(lab.CONTACTS[0]);check(lab.ctx==0 and lab.action.visible,"visible wardrobe action")
 await press(lab.action);await wait(.40)
 check(lab.selected==0 and lab.wardrobe[0].rotation.y<-.9,"physical cabinet swings")
 await take("02-wardrobe")
 var options=lab.selection.get_children().filter(func(n):return n is Button)
 await press(options[3]);check(lab.logic.outfit[0]==2,"selected tuxedo shows real garment")
 check(await walk(Vector3(-.10,0,5.55)),"walked to mirror")
 await look(lab.CONTACTS[5]);check(lab.ctx==5 and lab.action.visible,"physical mirror proximity")
 await press(lab.action);await wait(.25);await take("03-mirror")
 check(lab.inspecting and lab.models[0].visible,"actual live equipped model")
 var b:float=lab.orbit
 await tap(Vector2(449,212),6,true)
 for i in 18:await drag(Vector2(449+i*4,212),Vector2(4,0),6)
 await tap(Vector2(521,212),6,false)
 check(absf(lab.orbit-b)>.4,"mirror orbit with touch")
 var zoom:float=lab.zoom
 await press(lab.selection.get_children().filter(func(n):return n is Button)[2])
 check(lab.zoom<zoom,"mirror optical zoom")
 await press(lab.selection.get_children().filter(func(n):return n is Button)[0])
 check(await walk(Vector3(0,0,1.35)),"actual runway route")
 check(await walk(Vector3(0,0,-.8)),"crossed actual stage threshold")
 check(lab.logic.state=="rivals","qualifying stage threshold")
 var capture_rival=false
 var replay=false
 var was_steps=false
 var was_pose=false
 var used_dodge=false
 var missed_dodge=false
 var p_seen=0
 var time0=lab.elapsed
 var camera_clear=true
 var qte_readable=false
 var pose_readable=false
 while lab.logic.state!="results" and lab.elapsed-time0<70.:
  await process_frame
  if lab.logic.state=="rivals":
   p_seen=maxi(lab.logic.rival,p_seen)
   if not capture_rival and lab.logic.clock>.55:
    capture_rival=true;await take("04-rival")
   if not replay and lab.logic.clock>1.02 and lab.logic.clock<1.17:
    replay=true;await press(lab.throw_button)
  elif lab.logic.state=="walk":
   var s=lab.logic
   var center:Vector3=lab.models[0].position+Vector3.UP*.93
   var ray=PhysicsRayQueryParameters3D.create(lab.camera.position,center)
   ray.exclude=[lab.body.get_rid()]
   if lab.models[0].visible:
    var obstruction=lab.world.get_world_3d().direct_space_state.intersect_ray(ray)
    camera_clear=camera_clear and lab.camera.position.z<-.4 and obstruction.is_empty()
    if not obstruction.is_empty():print("CAMERA OBSTRUCTION ",lab.camera.position," ",center," ",obstruction.position)
   if lab.progress.visible and lab.timing_marker.visible and lab.timing_zone.size.x>=70. and lab.progress.size.x<=320. and lab.progress.position.y>=470. and lab.timing_heading.text.begins_with("ШАГ"):
    qte_readable=true
   if s.dodge_at>=0. and not used_dodge and absf(s.clock-s.dodge_at)<.13:
    used_dodge=true;await press(lab.dodge_button)
   if absf(s.clock-s.step_at)<.073:
    if not was_steps:was_steps=true;await take("05-step")
    await press(lab.step_button)
  elif lab.logic.state=="pose":
   var s=lab.logic
   if lab.progress.visible and lab.timing_marker.visible and lab.timing_heading.text.begins_with("ПОЗА"):
    pose_readable=true
   if s.pose_index<3 and absf(s.clock-s.pose_target())<.069:
    if not was_pose:was_pose=true;await take("06-pose")
    if s.pose_index<3:await press(lab.pose_buttons[s.pose_keys[s.pose_index]])
 check(camera_clear,"player camera never intersects dressing-room wall")
 check(qte_readable,"visible readable step timing lane and target")
 check(pose_readable,"visible readable pose timing lane")
 check(p_seen==5,"five rivals physically walked")
 check(replay and lab.logic.throws==3,"player used actual throw control")
 check(lab.logic.hits.slice(1).reduce(func(a,b):return a+b,0)>0,"contact stained one or more rivals")
 check(used_dodge,"independent dodge button used")
 check(lab.logic.appeals>3,"rhythm/pose input registered")
 check(lab.logic.state=="results" and is_instance_valid(lab.score),"actual jury panel")
 await take("07-jury");await wait(.85)
 print("FASHION_MOVIE_END ",Engine.get_process_frames()," hits ",lab.logic.hits," technical ",lab.logic.appeals,"/",lab.logic.misses)
 print("FASHION_WALK ",total-bad,"/",total)
 quit(bad)
