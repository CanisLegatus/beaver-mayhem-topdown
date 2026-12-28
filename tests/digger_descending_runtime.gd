extends SceneTree
const Game=preload("res://scripts/game.gd")
const Terrain=preload("res://scripts/jobs/mining/voxel_quarry.gd")
var g
var lab
var failures:=0
var checks:=0
var capture:=""
var early:=false
var sparse:=false
var keep_rendering:=false
var tail_started:=false
var joy_id:=11
var frame_stats:Array=[]
func _initialize()->void:_test.call_deferred()
func check(ok:bool,msg:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL DIGGER: ",msg)
func wait(s:float)->void:await create_timer(s).timeout
func touch(p:Vector2,pressed:bool,id:=7)->void:
 var ev:=InputEventScreenTouch.new();ev.position=p;ev.pressed=pressed;ev.index=id
 root.push_input(ev,true);await process_frame
func drag(p:Vector2,relative:Vector2,id:int)->void:
 var ev:=InputEventScreenDrag.new();ev.position=p;ev.relative=relative;ev.index=id
 root.push_input(ev,true);await process_frame
func button(b:Button)->void:
 if not is_instance_valid(b) or not b.is_visible_in_tree() or b.disabled:check(false,"button not usable "+str(b));return
 var p:=b.get_global_rect().get_center()
 await touch(p,true);await touch(p,false);await process_frame
func aim(at:Vector3)->void:
 var ray:Vector3=(at-lab.cam.global_position).normalized()
 var y:=atan2(-ray.x,-ray.z);var p:=asin(ray.y)
 var diff:=Vector2(-wrapf(y-lab.yaw,-PI,PI)/.005,(lab.pitch-p)/.0048)
 var start:=Vector2(620,228)
 await touch(start,true,8)
 var steps:=12 if DisplayServer.get_name()=="headless" else 8
 for i in steps:await drag(start+diff*(i+1)/float(steps),diff/float(steps),8)
 await touch(start+diff,false,8);await wait(.12)
func walk_to(at:Vector3,secs:=8.)->bool:
 var deadline:=Time.get_ticks_msec()+int(secs*1000.) # wall fallback only
 var fps:=30. if DisplayServer.get_name()=="headless" else 12.
 var frames:=int(secs*fps*.65)
 var point:=Vector2(75,414)
 await touch(point,true,joy_id)
 var i:=0
 while Vector2(at.x-lab.body.position.x,at.z-lab.body.position.z).length()>.12 and i<frames and Time.get_ticks_msec()<deadline+60000:
  var offset:Vector3=at-lab.body.position;offset.y=0.
  var d:=offset.length()
  var basis:=Basis(Vector3.UP,lab.yaw)
  var axis:=Vector2(offset.dot(basis.x),offset.dot(basis.z)).normalized()*clampf(d*2.7,.34,1.)
  await drag(point+axis*52.,Vector2.ZERO,joy_id)
  await process_frame;i+=1
 await touch(point,false,joy_id);await wait(.16)
 var ok:=Vector2(at.x-lab.body.position.x,at.z-lab.body.position.z).length()<.24
 print("DIGGER_WALK ",at," actual=",lab.body.position," ok=",ok)
 return ok
func shot(name:String)->void:
 if DisplayServer.get_name()=="headless" or capture.is_empty():return
 if sparse:lab.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await process_frame;await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"native "+name)
 var info=[name,lab.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),lab.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)]
 frame_stats.append(info);print("DIGGER_FRAME ",info)
 if sparse and not keep_rendering:lab.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _test()->void:
 OS.set_environment("BEAVER_DIGGER_LEGACY_QA","1") # historical deep-wall calibration fixture, not default lease
 for a:String in OS.get_cmdline_user_args():
  if a.begins_with("capture="):capture=a.trim_prefix("capture=")
  elif a=="early":early=true
  elif a=="sparse":sparse=true
 root.size=Vector2i(960,540);Input.emulate_mouse_from_touch=false
 g=Game.new();root.add_child(g);await process_frame
 await button(g.view.panel.get_node("FrontMenu").actions.Districts)
 await button(g.view.panel.get_node("OpenTestJobs"))
 print("DIGGER_CAPTURE_BEGIN ",Engine.get_process_frames())
 await button(g.view.panel.get_node("JobTest_digger"))
 lab=g.view.guard_lab
 var started:=Time.get_ticks_msec()
 while is_instance_valid(lab) and not lab.ready_play and Time.get_ticks_msec()-started<120000:await process_frame
 if not is_instance_valid(lab) or not lab.ready_play:check(false,"site ready");quit(2);return
 await wait(.35)
 print("DIGGER_READY ",lab.terrain.initial_solid," solid; ",lab.terrain.nodes.size()," mesh chunks; ",lab.terrain.generated_triangles," triangles; build_us=",lab.terrain.initial_build_us," body=",lab.body.position," floor=",lab.body.is_on_floor())
 check(lab.terrain.field.size()==Terrain.DIM.x*Terrain.DIM.y*Terrain.DIM.z,"actual bounded 3d density")
 check(lab.body.is_on_floor(),"actual hut floor supports player")
 await shot("01-hut")
 lab.request_dig();check(lab.terrain.removed_total==0,"cannot dig without shovel")
 await aim(lab.CRT)
 check(lab.action_kind=="terminal","actual CRT context")
 await button(lab.action)
 check(lab.terminal_open,"interactive terminal opens")
 for cmd in ["pwd","ls","cat /site/plan.txt","mkdir work","cd work","touch field.txt","echo 'проверка карьера' > field.txt","cat field.txt","dig status"]:
  lab.terminal_input.text=cmd;lab.terminal_input.text_submitted.emit(cmd);await process_frame
  if DisplayServer.get_name()!="headless":await wait(.18)
 check(lab.terminal.cwd=="/home/bobr/work" and lab.terminal.files.get("/home/bobr/work/field.txt","").contains("проверка карьера"),"real virtual filesystem commands")
 check(lab.terminal.output().contains("Извлечено") or lab.terminal.output().contains("извлечено"),"dynamic site status in terminal")
 await shot("02-terminal")
 for b:Button in lab.terminal_panel.find_children("*","Button",true,false):
  if b.text=="Отойти":await button(b);break
 await wait(.1)
 await aim(lab.ops.check_target)
 check(lab.action_kind=="checkin","physical time clock")
 await button(lab.action)
 check(lab.ops.mode=="lease" and not lab.operations.active(),"rent requires explicit confirmation")
 await button(lab.ops.confirm)
 check(lab.operations.active() and lab.operations.expenses==lab.operations.RENT,"paid entry")
 await aim(lab.RACK+Vector3.UP*.15)
 check(lab.action_kind=="shovel","real modeled shovel rack target")
 await shot("03-rack")
 await button(lab.action)
 check(lab.tool_taken and lab.carried.visible and not lab.rack.visible,"physical shovel picked up")
 await aim(Vector3(0,1.35,-7.0))
 check(await walk_to(Vector3(0,0,.62),5.),"walk around inside furnishings")
 check(await walk_to(Vector3(0,0,-1.8),6.),"exit through actual physical opening")
 await shot("04-quarry-edge")
 check(await walk_to(Vector3(0,-2.4,-12.1),10.),"descend smooth quarry ramp")
 await aim(Vector3(7,-.85,-12.1))
 await shot("05-quarry-floor")
 check(await walk_to(Vector3(3.35,-2.4,-12.1),6.),"approach diggable face")
 await aim(Vector3(5.,-1.10,-12.1))
 await shot("06-wall-before")
 if early:
  print("DIGGER_EARLY ",checks-failures,"/",checks," stats=",frame_stats)
  quit(0 if failures==0 else 1);return
 var old:int=lab.terrain.removed_total
 var before:Dictionary=lab.terrain.revisions.duplicate()
 check(lab.body.is_on_floor(),"grounded at quarry wall")
 check(lab.dig_button.visible and not lab.dig_button.disabled,"visible dig action on actual density ray")
 await button(lab.dig_button);await wait(.92)
 check(lab.terrain.removed_total>old,"real animated stroke removed density")
 check(lab.last_result.get("count",0)<=Terrain.MAX_CELLS and lab.last_result.get("work",0)<=Terrain.MAX_ENERGY,"bounded stroke work and volume")
 check(lab.terrain.last_dirty_count>0 and lab.terrain.last_dirty_count<=8,"local chunk and seam updates only")
 var changed:=0
 for ch in lab.terrain.revisions:
  if lab.terrain.revisions[ch]!=before.get(ch,0):changed+=1
 check(changed<=8,"no global rebuild")
 await shot("07-one-stroke")
 # Deliberately dig a person-sized horizontal opening by ordinary repeated
 # aiming at the exposed face; no direct occupancy editing in this route.
 for depth in 4:
  # Aim at actual near layer, then advance the target through genuine
  # successive cuts. In sparse proof mode film the last two real strokes
  # and entry attempt continuously, not the disabled-render intervals.
  var face_x:=4.04+depth*.31
  for yy in [-2.15,-1.81,-1.45,-1.08,-.74]:
   for zz in [-12.72,-12.1,-11.48]:
    if sparse and yy==-.74 and zz==-12.1:
     keep_rendering=true;lab.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
     await process_frame;await RenderingServer.frame_post_draw
     print("DIGGER_TAIL_BEGIN ",depth," ",Engine.get_process_frames())
     tail_started=true
    await aim(Vector3(face_x,yy,zz))
    if lab.dig_button.visible and not lab.dig_button.disabled:
     await button(lab.dig_button);await wait(.83)
  await shot("08-tunnel-pass-%d"%depth)
  var entered:bool=await walk_to(Vector3(4.65,-2.4,-12.1),2.7)
  if entered:break
  if tail_started:
   print("DIGGER_TAIL_END ",depth," ",Engine.get_process_frames()," entered=false")
   keep_rendering=false;tail_started=false;lab.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
  await walk_to(Vector3(3.55,-2.4,-12.1),2.7)
 print("DIGGER_TUNNEL_SECTION")
 for ix in range(53,61):
  var row:=""
  for iy in range(8+Terrain.EXTRA_LAYERS,15+Terrain.EXTRA_LAYERS):
   var layer:=""
   for iz in range(47,54):
    layer+=str(lab.terrain.get_cell(Vector3i(ix,iy,iz)))
   row+=" "+layer
  print("x-cell ",ix,row)
 await shot("09-inside-tunnel")
 if tail_started:
  # Extra actual visible strike inside the opened passage for the final
  # recorded audio+animation proof, without changing its retained roof.
  var before_tail:int=lab.terrain.removed_total
  for offset in [Vector3(.95,-.10,.35),Vector3(.75,-.10,-.62),Vector3(.10,-.15,1.1)]:
   await aim(lab.cam.global_position+offset)
   if lab.dig_button.visible and not lab.dig_button.disabled:
    await button(lab.dig_button);await wait(.49)
    check(lab.viewport.audio_listener_enable_3d and lab.impact_sound.playing,"recorded spatial shovel cue played on real contact")
    await wait(.42);break
  check(lab.terrain.removed_total>before_tail,"real additional tunnel side strike")
  await aim(lab.cam.global_position+Vector3(.32,1.2,0))
  await shot("09b-real-roof")
  await aim(Vector3(1.0,lab.body.position.y+1.42,-12.1))
  await shot("09c-looking-out")
  print("DIGGER_TAIL_END ",Engine.get_process_frames()," entered=true")
  keep_rendering=false;tail_started=false;lab.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 check(lab.body.position.x>4.44,"player physically entered former solid bank")
 check(lab.body.is_on_floor(),"actual tunnel floor collision")
 var up:=PhysicsRayQueryParameters3D.create(lab.cam.global_position,lab.cam.global_position+Vector3.UP*2.8,1)
 var roof:Dictionary=lab.space.get_world_3d().direct_space_state.intersect_ray(up)
 check(not roof.is_empty() and lab.terrain.is_ancestor_of(roof.collider),"volume of retained rock above actual player")
 if not roof.is_empty():check(roof.position.y-lab.cam.global_position.y>.12,"actual head clearance below voxel roof")
 var count:int=lab.terrain.removed_total
 var gate:Dictionary=lab.terrain.dig(lab.terrain.center(Vector3i(0,3,10)),Vector3.LEFT,lab.body.position,true,true)
 check(gate.get("count",0)==0 and lab.terrain.removed_total==count,"bedrock boundary rejects excavation")
 check(lab.terrain.dig(Vector3.ZERO,Vector3.UP,lab.body.position,true,false).get("count",0)==0,"unsupported stroke rejected")
 print("DIGGER_VOLUME removed=",lab.terrain.removed_total," volume=",lab.terrain.volume()," strokes=",lab.terrain.stroke_count," build_us=",lab.terrain.last_build_us," max_us=",lab.terrain.max_build_us," mean_us=",float(lab.terrain.summed_build_us)/maxi(1,lab.terrain.stroke_count)," triangles=",lab.terrain.generated_triangles," blade_contact_max_error_m=",lab.max_contact_error)
 check(lab.max_contact_error<.08,"animated blade tip reaches true contact within 8cm")
 check(lab.terrain.removed_total>10,"persistent excavated density throughout session")
 # Continue in the actual bank, sculpting a descending passage with
 # the same public controls. No teleport, collision bypass or field edits.
 var entry:Vector3=lab.body.position
 var depth_start:float=entry.y
 var old_strokes:int=lab.terrain.stroke_count
 for stage in range(8):
  var anchor:Vector3=lab.body.position
  var goal:=anchor.x+.50
  var targets:=[anchor.y-.50,anchor.y-.16,anchor.y+.22,anchor.y+.60,anchor.y+.98,anchor.y+1.36,anchor.y+1.74,anchor.y+2.02]
  for sweep in range(3):
   for yy:float in targets:
    for zz:float in [anchor.z-.68,anchor.z-.34,anchor.z,anchor.z+.34,anchor.z+.68]:
     await aim(Vector3(anchor.x+1.65,yy,zz))
     if lab.dig_button.visible and not lab.dig_button.disabled:
      await button(lab.dig_button);await wait(.83)
   await walk_to(Vector3(goal,anchor.y-.24,anchor.z),2.1)
   if lab.body.position.x>=goal-.18:break
  for lip in range(5):
   if lab.body.position.x>=goal-.18:break
   var hit:=KinematicCollision3D.new()
   if not lab.body.test_move(lab.body.global_transform,Vector3(.5,0,0),hit):break
   var obstruction:=hit.get_position();var normal:=hit.get_normal()
   await walk_to(Vector3(lab.body.position.x-.42,lab.body.position.y,anchor.z),1.7)
   for off:Vector3 in [Vector3.ZERO,Vector3(0.,0.,-.25),Vector3(0.,0.,.25),Vector3(.15,0.,0.)]:
    await aim(obstruction-normal*.13+off)
    if lab.dig_button.visible and not lab.dig_button.disabled:
     await button(lab.dig_button);await wait(.83)
   await walk_to(Vector3(goal,anchor.y-.24,anchor.z),2.1)
  print("DESCEND_STAGE ",stage," ",lab.body.position," depth=",depth_start-lab.body.position.y," total=",lab.terrain.volume())
  if lab.body.position.x<anchor.x+.1:break
 var end:Vector3=lab.body.position
 print("DESCEND_TOTAL start=",entry," end=",end," horizontal=",end.x-entry.x," descent=",depth_start-end.y," additional=",lab.terrain.stroke_count-old_strokes," volume=",lab.terrain.volume()," chunks=",lab.terrain.nodes.size()," max_us=",lab.terrain.max_build_us)
 check(end.x-entry.x>2.,"physical deeper horizontal progression")
 check(depth_start-end.y>.45,"actual lowering into ground volume")
 check(lab.body.is_on_floor(),"grounded deep tunnel")
 # Return to main test job list via the game's actual back button.
 await button(lab.back_button);await wait(.2)
 check(g.mode in ["job_test_options","test_options"] and not is_instance_valid(g.view.guard_lab),"close disposable shift without campaign changes")
 print("DIGGER_CAPTURE_END ",Engine.get_process_frames())
 print("DIGGER_RUNTIME ",checks-failures,"/",checks," stats=",frame_stats)
 quit(0 if failures==0 else 1)
