extends SceneTree
const Context=preload("res://tests/guard_context_fixture.gd")
const Game=preload("res://scripts/game.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Weather=preload("res://scripts/jobs/guard_weather.gd")
var checks:=0
var failures:=0
var capture_dir:=""
var frame_capture:=false
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",msg)
func wait_draw(n:=1)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func still(name:String)->void:
 if capture_dir=="" or DisplayServer.get_name()=="headless":return
 await wait_draw()
 check(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"frame "+name)
func click(b:Button)->void:
 if not is_instance_valid(b):check(false,"missing button");return
 for press in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=MOUSE_BUTTON_LEFT;e.position=b.get_global_rect().get_center();e.pressed=press
  root.push_input(e,true);await process_frame
 await process_frame

func aim_at(t:Control,desired:Vector3)->void:
 var forward:Vector3=desired-t.camera.global_position
 var yaw:=atan2(-forward.x,-forward.z)
 var pitch:=asin(forward.normalized().y)
 var head=t.head_look
 var motion:=Vector2(-wrapf(yaw-head.yaw,-PI,PI),head.pitch-pitch)/float(head.look_sensitivity())
 var center:Vector2=t.table_hit.get_global_rect().get_center()
 var down:=InputEventScreenTouch.new()
 down.index=2;down.position=center;down.pressed=true;root.push_input(down,true)
 var last:=center
 for i in range(1,9):
  var at:=center+motion*float(i)/8.
  var drag:=InputEventScreenDrag.new()
  drag.index=2;drag.position=at;drag.relative=at-last;root.push_input(drag,true)
  last=at
  head.step(.05)
  await wait_draw()
 var up:=InputEventScreenTouch.new();up.index=2;up.position=last;root.push_input(up,true)
 for _i in 8:
  head.step(.05);await wait_draw()

func _test()->void:
 for a in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture_dir=a.trim_prefix("capture=")
 root.size=Vector2i(960,540)
 Input.emulate_mouse_from_touch=false
 var g:=Game.new();root.add_child(g);await process_frame
 g.sound.muted=false
 await click(g.view.panel.get_node("FrontMenu").actions.Districts)
 await click(g.view.panel.get_node("OpenTestJobs"))
 await click(g.view.panel.get_node("GuardShiftLab"))
 var board=g.view.guard_lab
 var seed_value:=1
 while Watch.build_plan(seed_value).size()<2 or Weather.forecast(seed_value).kind!="storm":seed_value+=1
 board.contract.shift.night=Watch.create(seed_value);board.screen.shift()
 var t=board.screen.content
 check(Context.window(t),"actual lookout gesture");await create_timer(.8).timeout
 check(t.salt.toggle.visible and t.salt.toggle.text=="Ружьё" and not t.salt.aimed and not t.salt.model.visible and not t.salt.fire.visible,"window alone keeps weapon and fire action hidden")
 await still("00a-window-rest")
 await click(t.salt.toggle)
 for k in 22:
  if capture_dir!="" and DisplayServer.get_name()!="headless":
   root.get_texture().get_image().save_jpg(capture_dir.path_join("raise-%03d.jpg"%k),.91)
  await wait_draw()
 await create_timer(.52).timeout
 await still("00b-ads-centered")
 check(t.salt.aimed and t.salt.blend>.9,"live mobile controls enter salt sight")
 var arm:Skeleton3D=t.salt.model.get_node("Armature")
 check(arm.get_bone_count()==7 and t.salt.animator.has_animation("lower") and t.salt.animator.get_animation("raise").get_track_count()==6,"authored six limb tracks and rigid prop bone")
 var rota:=arm.get_bone_pose_rotation(2)
 await wait_draw(4)
 check(not rota.is_equal_approx(arm.get_bone_pose_rotation(2)),"wrist actually animates in the live skin")
 check(absf(t.camera.fov-44.)<.1 and t.salt.bead.distance_to(t.salt.size*.5)<4.,"ADS in optical center, narrow game lens")
 var deal=t.state.cols.duplicate(true)
 for i in 2:
  var row:Array=t.night.raids[i]
  var at:float=float(row[0])+float(row[1])+1.6
  while t.night.seconds<at:
   t.attention.state.energy=1.0 # aim fixture can fast-forward to both visitors
   t._process(minf(.25,at-float(t.night.seconds)))
  await wait_draw(2)
  # Freeze only the visit clock while laying the test shot. Body geometry,
  # authentic view sway, obstacle checks, UI and resolution remain live.
  # The raider resumes their real movement as soon as the shot is resolved.
  t.set_process(false)
  # Aim the production free-look controller by actual input. The first
  # round is centered; the second passes outside the real actor proxy.
  for k in 3:
   var target:Vector3=t.yard.thief.global_position+Vector3.UP*.94
   if i==1:target+=t.camera.global_basis.x*maxf(.42,t.camera.global_position.distance_to(target)*.087)
   await aim_at(t,target)
   if capture_dir!="" and DisplayServer.get_name()!="headless":
    root.get_texture().get_image().save_jpg(capture_dir.path_join("aim-%d-%03d.jpg"%[i,k]),.9)
  var p:Vector2=t.salt.target()
  print("AIM ",i," ",p," ",t.salt.mark," ",t.salt.bead," ",t.salt.target()," raid ",t.night.index)
  await still("00-sight" if i==0 else "02-miss-aim")
  print("FRAME PRE ",i," ",Engine.get_frames_drawn())
  var r:Vector3=t.camera.project_ray_normal(t.salt.bead*Vector2(t.viewport.size)/t.salt.size)
  var cover:Dictionary=t.salt._cast_sight(t.camera.global_position,r)
  print("COVER ",i," ",cover.get("position")," ",cover.get("collider"))
  await click(t.salt.fire)
  t.set_process(true)
  check(t.night.last=="salt_hit" if i==0 else t.night.stage=="carry" and t.night.has("sprint_at"),"actual UI hits or starts a sprint "+str(i))
  check(t.supply_stock.ammo==5-i and not Watch.salt(t.night,true) and Watch.valid(t.night),"only one ammo consumed; reload gate or completed raid")
  var restored:Dictionary=bytes_to_var(var_to_bytes(t.night))
  check(not Watch.salt(restored,true) and restored.salt_used==i and Watch.valid(restored),"reload gate survives a roundtrip")
  check(t.salt.report.stream!=null and (i==1 or t.salt.last_take>=0),"actual shot schedules the recorded sources")
  await still("01-dropped" if i==0 else "03-escape")
  var max_roll:=0.;var min_up:=1.;var shoulder_air:=0.;var max_step:=0.;var prev:Vector3=t.yard.thief.position
  for j in 90:
   max_roll=maxf(max_roll,absf(t.yard.thief.get_child(0).basis.y.x))
   shoulder_air=maxf(shoulder_air,t.yard.thief.position.y)
   min_up=minf(min_up,t.yard.thief.get_child(0).basis.y.y)
   max_step=maxf(max_step,t.yard.thief.position.distance_to(prev));prev=t.yard.thief.position
   if capture_dir!="" and DisplayServer.get_name()!="headless":
    root.get_texture().get_image().save_jpg(capture_dir.path_join("run-%d-%03d.jpg"%[i,j]),.89)
   await wait_draw()
  print("MOTION ",i," roll ",max_roll," min up ",min_up," max root height ",shoulder_air," max step ",max_step," frame ",Engine.get_frames_drawn()," voice ",t.salt.last_take)
  if i==0:check(max_roll>.85 and min_up<.45 and shoulder_air>.26,"impact throws actor sideways, lands on side");check(t.yard.thief.get_child(0).basis.y.y>.95,"visitor stands again before leaving")
  while int(t.night.index)==i:t._process(.05)
  check(t.night.lost==i,"lost only on miss")
 check(t.salt.report.stream.get_length()>1. and t.salt.voice.stream.get_length()>2.,"field and performer clips loaded")
 await click(t.salt.toggle)
 for k in 45:
  if capture_dir!="" and DisplayServer.get_name()!="headless":
   root.get_texture().get_image().save_jpg(capture_dir.path_join("lower-%03d.jpg"%k),.91)
  await wait_draw()
 await create_timer(.62).timeout
 check(absf(t.camera.fov-56.)<.1 and t.salt.animator.current_animation=="rest","lower returns to shoulder and restores lens")
 check(t.state.cols==deal and t.night.dogs<=0.,"card table and dog cooldown untouched")
 check(not t.salt.model.visible and t.salt.toggle.text=="Ружьё","lowering returns to a clear window")
 check(Context.focus(t,"desk"),"real desk context");await click(t.head_look.primary);await create_timer(.8).timeout
 check(Context.window(t),"actual lookout gesture again");await create_timer(.8).timeout
 check(not t.salt.aimed and not t.salt.model.visible and not t.salt.fire.visible,"window re-entry never redraws the prop")
 g.queue_free();await wait_draw(2);print("SALT: ",checks-failures,"/",checks);quit(1 if failures>0 else 0)
